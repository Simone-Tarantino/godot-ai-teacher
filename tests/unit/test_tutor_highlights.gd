extends GutTest
## TutorHighlights: quando le evidenziazioni del passo partono, si fermano e
## riprendono (pulsanti del pannello, Esc, "Cos'è questo?", nuovo tutorial fallito).

const HL := [{"target": "a", "arg": "", "text": "A"}]


class FakeRunner:
	var runs: Array = []
	var stops := 0
	var polling := false

	func run(h: Array) -> void:
		runs.append(h)
		polling = true

	func stop() -> void:
		stops += 1
		polling = false

	func is_polling() -> bool:
		return polling


class FakeDock:
	var hidden: Array = []

	func show_highlight_hidden(text := "") -> void:
		hidden.append(text)


var runner: FakeRunner
var dock: FakeDock
var hl: TutorHighlights
var explore := false
var ensured := 0


func before_each() -> void:
	runner = FakeRunner.new()
	dock = FakeDock.new()
	explore = false
	ensured = 0
	hl = TutorHighlights.new()
	hl.setup(runner, dock, func() -> bool: return explore, func() -> void: ensured += 1)


func _step() -> Dictionary:
	return {"id": "s0", "detail": {"kind": "action", "highlights": HL.duplicate(true)}}


func test_new_step_runs_its_highlights_as_a_copy() -> void:
	var step := _step()
	hl.set_step(step)
	assert_eq(runner.runs, [HL])
	assert_eq(ensured, 1, "the overlay is recreated if needed before showing")
	step.detail.highlights[0].text = "changed"
	hl.show()
	assert_eq(runner.runs[1][0].text, "A")


func test_step_without_highlights_runs_an_empty_list() -> void:
	hl.set_step({"id": "s0", "detail": {"kind": "action"}})
	assert_eq(runner.runs, [[]])


func test_explore_on_delays_the_highlights_until_resume() -> void:
	explore = true
	hl.set_step(_step())
	assert_eq(runner.runs, [])
	explore = false
	hl.resume()
	assert_eq(runner.runs, [HL])


func test_pause_and_resume_only_when_they_were_running() -> void:
	hl.set_step(_step())
	hl.pause()
	assert_eq(runner.stops, 1)
	hl.resume()
	assert_eq(runner.runs.size(), 2)
	runner.stop()
	hl.pause()
	hl.resume()
	assert_eq(runner.runs.size(), 2, "not running when paused: nothing to resume")


func test_hidden_by_the_learner_stays_hidden_after_explore() -> void:
	hl.set_step(_step())
	hl.pause()
	hl.hide()
	assert_eq(dock.hidden, [""])
	hl.resume()
	assert_eq(runner.runs.size(), 1)


func test_dismissed_with_escape_reports_the_text_and_cancels_resume() -> void:
	hl.set_step(_step())
	hl.pause()
	hl.dismissed("A")
	assert_eq(dock.hidden, ["A"])
	hl.resume()
	assert_eq(runner.runs.size(), 1)


func test_failed_start_shows_the_old_highlights_again() -> void:
	hl.set_step(_step())
	runner.stop()
	hl.start_failed()
	assert_eq(runner.runs.size(), 2)
	hl.start_failed()
	assert_eq(runner.runs.size(), 2, "already running")
	hl.clear()
	hl.start_failed()
	assert_eq(runner.runs.size(), 2, "no highlights left")


func test_clear_stops_and_forgets() -> void:
	hl.set_step(_step())
	hl.clear()
	assert_false(runner.polling)
	hl.show()
	assert_eq(runner.runs[-1], [])


# --- Riferimenti cliccabili di «Chiedi al tutor» ---
# Regola: il link sostituisce per un momento l'evidenziazione del passo; cliccato
# l'elemento, quella del passo riprende (se stava girando). L'interruttore o Esc lo
# tolgono (e con lui quella del passo, che si riaccende con l'interruttore).


class LinkDock:
	var hidden: Array = []
	var link_on := 0
	var link_off: Array = []
	var text_only: Array = []

	func show_highlight_hidden(text := "") -> void:
		hidden.append(text)

	func show_link_highlight() -> void:
		link_on += 1

	func end_link_highlight(on: bool) -> void:
		link_off.append(on)

	func show_text_only(text := "") -> void:
		text_only.append(text)


class FakeCatalog:
	var found := {}

	func resolve(id: String, _arg: String) -> Dictionary:
		return {"control": null} if found.has(id) else {}


func _link_setup() -> Array:
	var d := LinkDock.new()
	var c := FakeCatalog.new()
	c.found = {"scene_dock": true, "inspector": true}
	hl = TutorHighlights.new()
	hl.setup(runner, d, func() -> bool: return explore, func() -> void: ensured += 1)
	hl.catalog = c
	return [d, c]


func _link_hl(id: String) -> Array:
	return [{"target": id, "arg": "", "text": TutorIds.TARGETS[id].desc}]


func test_link_replaces_the_step_highlight_and_turns_the_switch_on() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	assert_eq(hl.show_link("scene_dock"), "")
	assert_eq(runner.runs[-1], _link_hl("scene_dock"))
	assert_eq(d.link_on, 1)
	assert_true(hl.link_active())


func test_link_clicked_through_gives_the_step_highlight_back() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	hl.show_link("scene_dock")
	hl.finished()
	assert_false(hl.link_active())
	assert_eq(runner.runs[-1], HL, "the step's highlights start again")
	assert_eq(d.link_off, [true])
	hl.finished()
	assert_eq(runner.runs.size(), 3, "the step's own end does nothing")


func test_link_without_a_running_step_highlight_does_not_bring_it_back() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	hl.hide()
	hl.show_link("scene_dock")
	runner.polling = false
	hl.finished()
	assert_eq(runner.runs.size(), 2, "hidden by the learner: stays hidden")
	assert_eq(d.link_off, [false])


func test_switch_off_removes_the_link_and_switch_on_shows_the_step() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	hl.show_link("inspector")
	hl.hide()
	assert_false(hl.link_active())
	assert_false(runner.polling)
	assert_eq(d.hidden, [""])
	hl.show()
	assert_eq(runner.runs[-1], HL)


func test_escape_on_a_link_hides_without_the_link_text_in_the_step_card() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	hl.show_link("inspector")
	hl.dismissed(TutorIds.TARGETS["inspector"].desc)
	assert_false(hl.link_active())
	assert_eq(d.hidden, [""])
	hl.finished()
	assert_eq(d.link_off, [], "nothing to give back after Esc")


func test_link_text_only_does_not_touch_the_step_card() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	hl.text_only("passo")
	assert_eq(d.text_only, ["passo"])
	hl.show_link("scene_dock")
	hl.text_only(TutorIds.TARGETS["scene_dock"].desc)
	assert_eq(d.text_only, ["passo"])


func test_link_without_a_tutorial() -> void:
	var d: LinkDock = _link_setup()[0]
	assert_eq(hl.show_link("scene_dock"), "")
	assert_eq(runner.runs, [_link_hl("scene_dock")])
	hl.finished()
	assert_eq(d.link_off, [false])
	assert_eq(runner.runs.size(), 1)


func test_new_step_or_clear_forgets_the_link() -> void:
	_link_setup()
	hl.show_link("scene_dock")
	hl.set_step(_step())
	assert_false(hl.link_active())
	assert_eq(runner.runs[-1], HL)
	hl.show_link("scene_dock")
	hl.clear()
	assert_false(hl.link_active())


func test_link_that_cannot_be_shown_says_why_and_changes_nothing() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	assert_eq(hl.show_link("bottom.output"), TutorHighlights.LINK_NOT_VISIBLE)
	assert_eq(hl.show_link("inventato"), TutorHighlights.LINK_UNKNOWN)
	assert_eq(hl.show_link("scene_tree.node"), TutorHighlights.LINK_UNKNOWN, "needs an argument")
	hl.native_menu = true
	assert_eq(hl.show_link("menu.project"), TutorHighlights.LINK_SYSTEM_MENU)
	assert_eq(runner.runs.size(), 1)
	assert_eq(d.link_on, 0)
	for m in [TutorHighlights.LINK_NOT_VISIBLE, TutorHighlights.LINK_UNKNOWN, TutorHighlights.LINK_SYSTEM_MENU]:
		assert_ne(m, "")


func test_link_while_explore_is_on_waits_for_resume() -> void:
	_link_setup()
	explore = true
	hl.show_link("scene_dock")
	assert_eq(runner.runs, [])
	explore = false
	hl.resume()
	assert_eq(runner.runs, [_link_hl("scene_dock")])
