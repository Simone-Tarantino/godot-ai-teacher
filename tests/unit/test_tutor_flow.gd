extends GutTest

const MSG_NO_KEY := "Inserisci la tua API key in Impostazioni: l'azione riparte appena la salvi."
const MSG_KEY_CANCELED := "Non è stato inviato nulla: senza API key il tutor non può chiamare il modello."
const MSG_NO_CONSENT := "Non è stato inviato nulla: senza il tuo consenso il tutor non può chiamare il modello."


class FakeEngine:
	var busy := false
	var state: TutorialState = null
	var calls: Array = []
	## Se valorizzato, start() crea questo stato (scaletta arrivata).
	var next_state: TutorialState = null

	var efforts: Array = []

	func start(text: String, effort := "medium") -> void:
		calls.append("start:" + text)
		efforts.append(effort)
		if next_state != null:
			state = next_state

	func resume() -> bool:
		calls.append("resume")
		return true

	func verify() -> void:
		calls.append("verify")

	func skip() -> void:
		calls.append("skip")

	func hint() -> void:
		calls.append("hint")

	func did_differently(description: String) -> void:
		calls.append("different:" + description)

	func rephrase(comment: String) -> void:
		calls.append("rephrase:" + comment)

	func tick() -> void:
		calls.append("tick")


class FakeDock:
	var notices: Array = []
	var outlines: Array = []
	var efforts: Array = []

	func show_notice(text: String) -> void:
		notices.append(text)

	func show_outline(state) -> void:
		outlines.append(state)

	func show_effort(effort: String) -> void:
		efforts.append(effort)


var engine: FakeEngine
var dock: FakeDock
var flow: TutorFlow
var settings := {}
var consent_written: Array = []
var consent_opened := 0
var settings_opened := 0
var saved_state: TutorialState = null
var starting := 0


func before_each() -> void:
	engine = FakeEngine.new()
	dock = FakeDock.new()
	settings = {"api_key": "sk-test", "consent": true}
	consent_written = []
	consent_opened = 0
	settings_opened = 0
	saved_state = null
	starting = 0
	flow = TutorFlow.new()
	flow.setup(engine, dock, func() -> Dictionary: return settings,
		func(v: bool) -> void:
			consent_written.append(v)
			settings.consent = v,
		func() -> void: consent_opened += 1,
		func() -> void: settings_opened += 1,
		func() -> TutorialState: return saved_state)
	flow.starting.connect(func() -> void: starting += 1)


func _state(detailed: bool) -> TutorialState:
	var st := TutorialState.from_outline("vecchia", {"title": "T", "steps": [
		{"id": "a", "title": "A", "learn": ""}, {"id": "b", "title": "B", "learn": ""}]})
	if detailed:
		st.steps[0]["detail"] = {"kind": "action"}
	return st


# --- Create ---


func test_create_with_key_and_consent_starts() -> void:
	flow.create("personaggio")
	assert_eq(engine.calls, ["start:personaggio"])
	assert_eq(starting, 1)


func test_create_without_key_opens_settings_and_sends_nothing() -> void:
	settings.api_key = "  "
	flow.create("personaggio")
	assert_eq(engine.calls, [])
	assert_eq(settings_opened, 1)
	assert_eq(dock.notices, [MSG_NO_KEY])


func test_saving_a_key_runs_the_pending_intent() -> void:
	settings.api_key = ""
	flow.create("personaggio")
	settings.api_key = "sk-new"
	flow.settings_saved()
	assert_eq(engine.calls, ["start:personaggio"])


func test_saving_without_key_keeps_nothing_sent_and_says_so() -> void:
	settings.api_key = ""
	flow.create("personaggio")
	flow.settings_saved()
	assert_eq(engine.calls, [])
	assert_eq(dock.notices[-1], MSG_KEY_CANCELED, "the held intent is dropped with a notice")


func test_ask_saved_without_key_reports_refusal() -> void:
	settings.api_key = ""
	var ran: Array = []
	flow.ask(func() -> void: ran.append("x"), func(m: String) -> void: ran.append(m))
	flow.settings_saved()
	assert_eq(ran, [MSG_KEY_CANCELED])


func test_canceling_settings_sends_nothing_and_says_so() -> void:
	engine.state = _state(true)
	settings.api_key = ""
	flow.request(engine.verify)
	flow.settings_canceled()
	settings.api_key = "sk-new"
	flow.settings_saved()
	assert_eq(engine.calls, [])
	assert_eq(dock.notices[-1], MSG_KEY_CANCELED)
	assert_eq(engine.state.current_step().detail, {"kind": "action"}, "tutorial intact")


func test_settings_canceled_without_pending_says_nothing() -> void:
	flow.settings_canceled()
	assert_eq(dock.notices, [])


func test_create_without_consent_opens_consent() -> void:
	settings.consent = false
	flow.create("personaggio")
	assert_eq(engine.calls, [])
	assert_eq(consent_opened, 1)


func test_accepting_consent_saves_it_and_runs_intent() -> void:
	settings.consent = false
	flow.create("personaggio")
	flow.consent_answered(true)
	assert_eq(consent_written, [true])
	assert_eq(engine.calls, ["start:personaggio"])


func test_refusing_consent_sends_nothing_keeps_tutorial_and_says_so() -> void:
	engine.state = _state(true)
	settings.consent = false
	flow.request(engine.skip)
	flow.consent_answered(false)
	assert_eq(engine.calls, [])
	assert_eq(consent_written, [])
	assert_eq(dock.notices, [MSG_NO_CONSENT])
	assert_eq(engine.state.current_step().status, "pending")


func test_missing_key_checked_before_consent() -> void:
	settings.api_key = ""
	settings.consent = false
	flow.create("personaggio")
	assert_eq(settings_opened, 1)
	assert_eq(consent_opened, 0)
	settings.api_key = "sk-new"
	flow.settings_saved()
	assert_eq(consent_opened, 1)
	flow.consent_answered(true)
	assert_eq(engine.calls, ["start:personaggio"])


# --- Intents and busy ---


func test_request_runs_intent() -> void:
	flow.request(engine.verify)
	assert_eq(engine.calls, ["verify"])


func test_request_while_busy_is_ignored_and_not_remembered() -> void:
	engine.state = _state(true)
	flow.request(engine.hint)
	engine.busy = true
	flow.request(engine.skip)
	engine.busy = false
	flow.retry()
	assert_eq(engine.calls, ["hint", "hint"])


func test_request_without_consent_on_restored_tutorial_opens_consent() -> void:
	engine.state = _state(true)
	settings.consent = false
	flow.request(engine.verify)
	assert_eq(engine.calls, [])
	assert_eq(consent_opened, 1)
	flow.consent_answered(true)
	assert_eq(engine.calls, ["verify"])


# --- Retry ---


func test_retry_repeats_last_accepted_intent() -> void:
	engine.state = _state(true)
	flow.request(engine.did_differently.bind("Area2D"))
	flow.retry()
	assert_eq(engine.calls, ["different:Area2D", "different:Area2D"])


func test_retry_with_missing_detail_asks_detail_via_verify() -> void:
	engine.state = _state(true)
	flow.request(engine.skip)
	engine.state.close_current("skipped")
	flow.retry()
	assert_eq(engine.calls, ["skip", "verify"])


func test_retry_after_failed_replacement_start_repeats_start() -> void:
	engine.state = _state(false)  # vecchio tutorial, passo non dettagliato
	flow.create("nuovo")  # la scaletta non arriva: lo stato resta quello vecchio
	flow.retry()
	assert_eq(engine.calls, ["start:nuovo", "start:nuovo"])


func test_retry_after_start_whose_detail_failed_asks_detail() -> void:
	engine.next_state = _state(false)
	flow.create("nuovo")
	flow.retry()
	assert_eq(engine.calls, ["start:nuovo", "verify"])


func test_retry_without_consent_opens_consent_then_continues() -> void:
	engine.state = _state(true)
	flow.request(engine.hint)
	settings.consent = false
	flow.retry()
	assert_eq(engine.calls, ["hint"])
	assert_eq(consent_opened, 1)
	flow.consent_answered(true)
	assert_eq(engine.calls, ["hint", "hint"])


func test_retry_while_busy_does_nothing() -> void:
	flow.request(engine.hint)
	engine.busy = true
	flow.retry()
	assert_eq(engine.calls, ["hint"])


func test_retry_with_nothing_to_repeat_does_nothing() -> void:
	flow.retry()
	assert_eq(engine.calls, [])
	assert_eq(consent_opened, 0)


# --- Resume and tick ---


func test_resume_with_consent_resumes() -> void:
	saved_state = _state(false)
	flow.resume()
	assert_eq(engine.calls, ["resume"])


func test_resume_of_detailed_step_needs_no_consent() -> void:
	settings.consent = false
	saved_state = _state(true)
	flow.resume()
	assert_eq(engine.calls, ["resume"])
	assert_eq(consent_opened, 0)


func test_resume_without_saved_tutorial_resumes() -> void:
	settings.consent = false
	flow.resume()
	assert_eq(engine.calls, ["resume"])


func test_resume_needing_detail_without_consent_waits_and_shows_outline() -> void:
	settings.consent = false
	saved_state = _state(false)
	flow.resume()
	assert_eq(engine.calls, [])
	assert_eq(consent_opened, 0, "no dialog at editor startup")
	assert_eq(dock.outlines, [saved_state])
	assert_eq(dock.efforts, [saved_state.effort], "the effort header shows on the resume-waiting path too")
	flow.retry()
	assert_eq(consent_opened, 1)
	flow.consent_answered(true)
	assert_eq(engine.calls, ["resume"])


func test_resume_needing_detail_without_key_waits() -> void:
	settings.api_key = ""
	saved_state = _state(false)
	flow.resume()
	assert_eq(engine.calls, [])
	flow.retry()
	assert_eq(settings_opened, 1)
	settings.api_key = "sk-new"
	flow.settings_saved()
	assert_eq(engine.calls, ["resume"])


func test_tick_runs_only_when_calls_are_allowed() -> void:
	flow.tick()
	settings.consent = false
	flow.tick()
	settings.consent = true
	settings.api_key = ""
	flow.tick()
	assert_eq(engine.calls, ["tick"])


# --- Ask (spiegazioni di "Cos'è questo?") ---


func test_ask_runs_at_once_with_key_and_consent_even_if_engine_busy() -> void:
	engine.busy = true
	var ran: Array = []
	flow.ask(func() -> void: ran.append("x"), func(_m: String) -> void: ran.append("refused"))
	assert_eq(ran, ["x"])


func test_ask_without_consent_waits_and_runs_after_consent() -> void:
	settings.consent = false
	var ran: Array = []
	flow.ask(func() -> void: ran.append("x"), func(_m: String) -> void: ran.append("refused"))
	assert_eq(consent_opened, 1)
	assert_eq(ran, [])
	flow.consent_answered(true)
	assert_eq(ran, ["x"])
	assert_eq(consent_written, [true])


func test_ask_refused_consent_sends_nothing_and_reports_message() -> void:
	settings.consent = false
	var ran: Array = []
	flow.ask(func() -> void: ran.append("x"), func(m: String) -> void: ran.append(m))
	flow.consent_answered(false)
	assert_eq(ran, [MSG_NO_CONSENT])
	assert_eq(dock.notices, [MSG_NO_CONSENT])


func test_ask_without_key_opens_settings_and_resumes_after_save() -> void:
	settings.api_key = ""
	var ran: Array = []
	flow.ask(func() -> void: ran.append("x"), func(m: String) -> void: ran.append(m))
	assert_eq(settings_opened, 1)
	assert_eq(dock.notices, [MSG_NO_KEY])
	settings.api_key = "sk-new"
	flow.settings_saved()
	assert_eq(ran, ["x"])


func test_ask_settings_canceled_reports_message() -> void:
	settings.api_key = ""
	var ran: Array = []
	flow.ask(func() -> void: ran.append("x"), func(m: String) -> void: ran.append(m))
	flow.settings_canceled()
	assert_eq(ran, [MSG_KEY_CANCELED])


func test_ask_does_not_become_retry_intent() -> void:
	flow.request(engine.verify)
	flow.ask(func() -> void: pass, func(_m: String) -> void: pass)
	engine.calls.clear()
	flow.retry()
	assert_eq(engine.calls, ["verify"])



# --- Final review: busy notice, failed start, same notion of "detailed" ---

const MSG_BUSY := "Attendi: il tutor sta ancora rispondendo alla richiesta precedente."


func test_intent_dropped_while_busy_shows_a_notice() -> void:
	engine.state = _state(true)
	engine.busy = true
	flow.request(engine.skip)
	flow.create("nuovo")
	flow.retry()
	assert_eq(engine.calls, [])
	assert_eq(dock.notices, [MSG_BUSY, MSG_BUSY, MSG_BUSY])


func test_failed_start_over_a_tutorial_is_reported() -> void:
	var failed: Array = []
	flow.start_failed.connect(func() -> void: failed.append(true))
	engine.state = _state(true)
	await flow.create("nuovo")
	assert_eq(failed, [true], "outline did not arrive: old tutorial still there")
	engine.next_state = _state(false)
	await flow.create("altro")
	assert_eq(failed, [true], "a new outline arrived: not a failure")


func test_detail_without_kind_counts_as_undetailed_like_the_engine() -> void:
	engine.state = _state(true)
	engine.state.steps[0]["detail"] = {"explanation": "rovinato"}
	flow.request(engine.hint)
	flow.retry()
	assert_eq(engine.calls, ["hint", "verify"], "retry asks the detail again")


# --- Riformulare il passo: stesso cancello e stessa memoria di *Riprova* ---


func test_rephrase_goes_through_the_gate_and_retry_repeats_it() -> void:
	engine.state = _state(true)
	flow.request(engine.rephrase.bind("più semplice"))
	flow.retry()
	assert_eq(engine.calls, ["rephrase:più semplice", "rephrase:più semplice"])


func test_rephrase_without_consent_or_key_sends_nothing() -> void:
	engine.state = _state(true)
	settings.consent = false
	flow.request(engine.rephrase.bind("x"))
	assert_eq(consent_opened, 1)
	flow.consent_answered(false)
	settings.consent = true
	settings.api_key = ""
	flow.request(engine.rephrase.bind("y"))
	assert_eq(settings_opened, 1)
	flow.settings_canceled()
	assert_eq(engine.calls, [])
	assert_eq(dock.notices, [MSG_NO_CONSENT, MSG_NO_KEY, MSG_KEY_CANCELED])


func test_create_passes_the_effort_to_the_engine() -> void:
	settings = {"api_key": "k", "consent": true}
	await flow.create("x", "high")
	assert_eq(engine.calls, ["start:x"])
	assert_eq(engine.efforts, ["high"])
