class_name TutorFlow
extends RefCounted
## Decide se e quando un'intenzione della persona arriva al motore.
##
## Ogni chiamata che può raggiungere il modello passa da qui: senza API key si
## apre Impostazioni, senza consenso si apre la finestra del consenso, e
## l'intenzione resta in attesa finché la persona non risponde. Rifiutare non
## invia nulla e lascia il tutorial com'è. *Riprova* ripete l'ultima
## intenzione accettata dal motore (o chiede il dettaglio del passo corrente).

## Sta per partire un nuovo tutorial (il plugin toglie le evidenziazioni).
signal starting()
## La richiesta di un nuovo tutorial non ha prodotto la scaletta: il tutorial
## di prima (se c'era) è rimasto (il plugin ne rimostra le evidenziazioni).
signal start_failed()

const MSG_NO_KEY := "Inserisci la tua API key in Impostazioni: l'azione riparte appena la salvi."
const MSG_KEY_CANCELED := "Non è stato inviato nulla: senza API key il tutor non può chiamare il modello."
const MSG_NO_CONSENT := "Non è stato inviato nulla: senza il tuo consenso il tutor non può chiamare il modello."
const MSG_RESUME_WAITING := "Tutorial ripreso. Per preparare il passo serve il modello: premi Riprova."
const MSG_BUSY := "Attendi: il tutor sta ancora rispondendo alla richiesta precedente."

var _engine
var _dock
var _read_settings: Callable
var _write_consent: Callable
var _open_consent: Callable
var _open_settings: Callable
var _load_saved: Callable
var _last_intent := Callable()
var _last_was_start := false
var _state_before_start = null
var _pending := Callable()
var _pending_is_start := false
# Valido se l'intenzione in attesa viene da `ask`: riceve il motivo del rifiuto.
var _pending_refused := Callable()


## engine: TutorialEngine o simile (busy, state, start, resume, verify, tick).
## dock: oggetto con show_notice(text), show_outline(state) e show_effort(effort).
## read_settings() -> {"api_key", "consent"}; write_consent(bool);
## open_consent() e open_settings() aprono le finestre, che rispondono con
## consent_answered / settings_saved / settings_canceled;
## load_saved() -> TutorialState salvato o null (sola lettura).
func setup(engine, dock, read_settings: Callable, write_consent: Callable, open_consent: Callable,
		open_settings: Callable, load_saved: Callable) -> void:
	_engine = engine
	_dock = dock
	_read_settings = read_settings
	_write_consent = write_consent
	_open_consent = open_consent
	_open_settings = open_settings
	_load_saved = load_saved


func create(text: String, effort := "medium") -> void:
	await _gate(_engine.start.bind(text, effort), true)


func request(intent: Callable) -> void:
	_gate(intent, false)


## Come `request`, per le chiamate che non passano dal motore (le spiegazioni
## di "Cos'è questo?"): stessi controlli di API key e consenso, ma non dipende
## dal motore occupato e non diventa l'azione di *Riprova*. Se la persona
## rifiuta, `on_refused(messaggio)` riceve lo stesso testo mostrato nel pannello.
func ask(intent: Callable, on_refused: Callable) -> void:
	match _missing():
		"key":
			_hold(intent, false, on_refused)
			_dock.show_notice(TutorLang.t(MSG_NO_KEY))
			_open_settings.call()
		"consent":
			_hold(intent, false, on_refused)
			_open_consent.call()
		_:
			intent.call()


func retry() -> void:
	if _engine.busy:
		_dock.show_notice(TutorLang.t(MSG_BUSY))
		return
	var state = _engine.state
	var start_failed: bool = _last_was_start and state == _state_before_start
	if not start_failed and state != null and not state.is_finished() and not _has_detail(state.current_step()):
		_gate(_engine.verify, false)
	elif _last_intent.is_valid():
		_gate(_last_intent, _last_was_start)


## Senza il modello il passo da dettagliare non si può preparare: si mostra la
## scaletta salvata e si aspetta *Riprova*, senza aprire finestre all'avvio.
func resume() -> void:
	var saved = _load_saved.call()
	if saved == null or saved.is_finished() or _has_detail(saved.current_step()) or _missing() == "":
		_engine.resume()
		return
	_last_intent = _engine.resume
	_last_was_start = false
	_dock.show_outline(saved)
	_dock.show_effort(saved.effort)
	_dock.show_notice(TutorLang.t(MSG_RESUME_WAITING))


## Ogni secondo: il controllo può chiudere il passo e chiedere il successivo.
func tick() -> void:
	if _missing() == "":
		_engine.tick()


func consent_answered(accepted: bool) -> void:
	var intent := _pending
	var is_start := _pending_is_start
	var refused := _pending_refused
	_hold(Callable(), false, Callable())
	if not accepted:
		_dock.show_notice(TutorLang.t(MSG_NO_CONSENT))
		if refused.is_valid():
			refused.call(TutorLang.t(MSG_NO_CONSENT))
		return
	_write_consent.call(true)
	_resume_pending(intent, is_start, refused)


func settings_saved() -> void:
	var intent := _pending
	var is_start := _pending_is_start
	var refused := _pending_refused
	_hold(Callable(), false, Callable())
	if _missing() != "key":
		_resume_pending(intent, is_start, refused)
	elif intent.is_valid():
		# Salvato con la chiave vuota: l'intenzione in attesa cade, e lo si dice.
		_dock.show_notice(TutorLang.t(MSG_KEY_CANCELED))
		if refused.is_valid():
			refused.call(TutorLang.t(MSG_KEY_CANCELED))


func settings_canceled() -> void:
	var refused := _pending_refused
	if _pending.is_valid():
		_hold(Callable(), false, Callable())
		_dock.show_notice(TutorLang.t(MSG_KEY_CANCELED))
		if refused.is_valid():
			refused.call(TutorLang.t(MSG_KEY_CANCELED))


# --- Internals ---


## Coroutine solo per i nuovi tutorial (aspetta la scaletta per `start_failed`);
## chi chiama non ha bisogno di aspettarla.
func _gate(intent: Callable, is_start: bool) -> void:
	if _engine.busy:
		_dock.show_notice(TutorLang.t(MSG_BUSY))
		return
	match _missing():
		"key":
			_hold(intent, is_start)
			_dock.show_notice(TutorLang.t(MSG_NO_KEY))
			_open_settings.call()
		"consent":
			_hold(intent, is_start)
			_open_consent.call()
		_:
			_last_intent = intent
			_last_was_start = is_start
			if not is_start:
				intent.call()
				return
			_state_before_start = _engine.state
			starting.emit()
			await intent.call()
			if _engine.state == _state_before_start:
				start_failed.emit()


func _hold(intent: Callable, is_start: bool, refused := Callable()) -> void:
	_pending = intent
	_pending_is_start = is_start
	_pending_refused = refused


func _resume_pending(intent: Callable, is_start: bool, refused: Callable) -> void:
	if not intent.is_valid():
		return
	if refused.is_valid():
		ask(intent, refused)
	else:
		_gate(intent, is_start)


## "key", "consent" o "" se si può chiamare il modello.
func _missing() -> String:
	var s: Dictionary = _read_settings.call()
	if str(s.get("api_key", "")).strip_edges() == "":
		return "key"
	if not bool(s.get("consent", false)):
		return "consent"
	return ""


## Stessa nozione del motore (`_kind() != ""`): dettagliato quando il dettaglio ha un `kind`.
static func _has_detail(step: Dictionary) -> bool:
	var detail: Variant = step.get("detail", {})
	return detail is Dictionary and str(detail.get("kind", "")) != ""
