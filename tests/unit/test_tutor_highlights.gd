extends GutTest
## TutorHighlights: quando le evidenziazioni del passo partono, si fermano e
## riprendono (pulsanti del pannello, Esc, "Cos'è questo?", nuovo tutorial fallito).

const HL := [{"target": "a", "arg": "", "text": "A"}]


class FakeRunner:
	var runs: Array = []
	var starts: Array = []
	var stops := 0
	var polling := false
	var at := 0

	func run(h: Array, start := 0) -> void:
		runs.append(h)
		starts.append(start)
		at = start
		polling = true

	func position() -> int:
		return at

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
# Regola: il link sostituisce per un momento l'evidenziazione del passo; finito
# (elemento cliccato, sparito, risposta chiusa o nuova) quella del passo riprende
# da dove era, se stava girando. Lo stesso con Esc. L'interruttore lo toglie: se il passo
# aveva un'evidenziazione in corso, nasconde anche quella; altrimenti il pannello torna
# com'era prima del link.

const HL3 := [{"target": "scene_dock", "arg": "", "text": "A"}, {"target": "inspector", "arg": "", "text": "B"},
	{"target": "bottom.output", "arg": "", "text": "C"}]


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


var notes: Array = []


func _link_setup() -> Array:
	var d := LinkDock.new()
	var c := FakeCatalog.new()
	c.found = {"scene_dock": true, "inspector": true}
	hl = TutorHighlights.new()
	hl.setup(runner, d, func() -> bool: return explore, func() -> void: ensured += 1)
	hl.catalog = c
	notes = []
	hl.link_note.connect(func(t: String) -> void: notes.append(t))
	return [d, c]


func _link_hl(id: String) -> Array:
	return [{"target": id, "arg": "", "text": TutorIds.TARGETS[id].desc}]


func _step3() -> Dictionary:
	return {"id": "s0", "detail": {"kind": "action", "highlights": HL3.duplicate(true)}}


func test_link_replaces_the_step_highlight_and_turns_the_switch_on() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	assert_eq(hl.show_link("scene_dock"), "")
	assert_eq(runner.runs[-1], _link_hl("scene_dock"))
	assert_eq(d.link_on, 1)
	assert_true(hl.link_active())


func test_after_the_link_the_step_resumes_where_it_was() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step3())
	runner.at = 1  # la persona era alla seconda evidenziazione
	hl.show_link("scene_dock")
	hl.finished()
	assert_false(hl.link_active())
	assert_eq(runner.runs[-1], HL3)
	assert_eq(runner.starts[-1], 1, "not from the first one")
	assert_eq(d.link_off, [true])
	hl.finished()
	assert_eq(runner.runs.size(), 3, "the step's own end does nothing")


func test_clicking_the_link_on_the_steps_current_target_counts_as_progress() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step3())
	runner.at = 1
	hl.show_link("inspector")  # lo stesso controllo della seconda evidenziazione del passo
	hl.finished()
	assert_eq(runner.starts[-1], 2)
	runner.at = 2
	hl.set_step(_step3())
	runner.at = 2
	hl.show_link("scene_dock")
	hl.finished()
	assert_eq(runner.starts[-1], 2, "a different element is not progress")
	d.link_off.clear()
	var last := runner.runs.size()
	runner.at = 2
	var single := {"id": "s1", "detail": {"kind": "action", "highlights": [HL3[1]]}}
	hl.set_step(single)
	runner.at = 0
	hl.show_link("inspector")
	hl.finished()
	assert_eq(runner.runs.size(), last + 2, "the step's last highlight was the link's: nothing left to run")
	assert_eq(d.link_off, [false])


func test_link_without_a_running_step_highlight_does_not_bring_it_back() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	hl.hide()
	hl.show_link("scene_dock")
	runner.polling = false
	hl.finished()
	assert_eq(runner.runs.size(), 2, "hidden by the learner: stays hidden")
	assert_eq(d.link_off, [false])


func test_switch_off_over_a_running_step_hides_both_and_switch_on_shows_the_step() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	hl.show_link("inspector")
	hl.hide()
	assert_false(hl.link_active())
	assert_false(runner.polling)
	assert_eq(d.hidden, [""])
	hl.show()
	assert_eq(runner.runs[-1], HL)


func test_switch_off_or_escape_without_a_running_step_puts_the_panel_back() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step({"id": "s0", "detail": {"kind": "action"}})
	hl.show_link("inspector")
	hl.dismissed(TutorIds.TARGETS["inspector"].desc)
	assert_false(hl.link_active())
	assert_eq(d.hidden, [], "nothing of the step was hidden")
	assert_eq(d.link_off, [false])
	hl.show_link("inspector")
	hl.hide()
	assert_eq(d.hidden, [])
	assert_eq(d.link_off, [false, false])
	assert_false(runner.polling)


func test_escape_on_a_link_closes_only_the_link_and_the_step_goes_on() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step3())
	runner.at = 1
	hl.show_link("inspector")
	runner.stop()  # il runner si ferma prima di dire `dismissed`
	hl.dismissed(TutorIds.TARGETS["inspector"].desc)
	assert_false(hl.link_active())
	assert_eq(d.hidden, [], "the step was not hidden")
	assert_eq(d.link_off, [true])
	assert_eq(runner.runs[-1], HL3)
	assert_eq(runner.starts[-1], 1, "where it was, even on the same element")
	hl.dismissed("B")
	assert_eq(d.hidden, ["B"], "the next Esc hides the step, as always")


func test_escape_from_another_window_does_the_same_and_nothing_without_a_link() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step3())
	hl.escape_link()
	assert_eq(runner.runs.size(), 1)
	assert_eq(d.hidden, [])
	runner.at = 2
	assert_false(hl.link_shown())
	hl.show_link("scene_dock")
	assert_true(hl.link_shown())
	hl.escape_link()
	assert_false(hl.link_shown())
	assert_eq(runner.starts[-1], 2)
	assert_eq(d.link_off, [true])


func test_a_link_whose_element_disappears_ends_and_says_so() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step3())
	runner.at = 2
	hl.text_only("C")
	assert_eq(d.text_only, ["C"], "the step's own text only goes to the step card")
	hl.show_link("scene_dock")
	hl.text_only(TutorIds.TARGETS["scene_dock"].desc)
	assert_false(hl.link_active())
	assert_eq(d.text_only, ["C"])
	assert_eq(notes, [TutorHighlights.LINK_LOST])
	assert_eq(runner.runs[-1], HL3, "back to the step")
	assert_eq(runner.starts[-1], 2)
	assert_eq(d.link_off, [true])


func test_cancel_link_gives_the_step_back_and_does_nothing_without_a_link() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	hl.cancel_link()
	assert_eq(runner.runs.size(), 1)
	assert_eq(d.link_off, [])
	hl.show_link("scene_dock")
	hl.cancel_link()
	assert_false(hl.link_active())
	assert_eq(runner.runs[-1], HL)
	assert_eq(d.link_off, [true])
	assert_eq(notes, [])


func test_cancel_link_without_a_tutorial_stops_the_runner() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.show_link("scene_dock")
	hl.cancel_link()
	assert_false(runner.polling)
	assert_eq(d.link_off, [false])


func test_a_new_tutorial_starting_drops_the_link() -> void:
	var d: LinkDock = _link_setup()[0]
	hl.set_step(_step())
	hl.show_link("scene_dock")
	hl.stop()
	assert_false(hl.link_active())
	assert_false(runner.polling)
	assert_eq(d.link_off, [false])
	hl.start_failed()
	assert_eq(runner.runs[-1], HL, "a failed start shows the step again")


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
	for m in [TutorHighlights.LINK_NOT_VISIBLE, TutorHighlights.LINK_UNKNOWN, TutorHighlights.LINK_SYSTEM_MENU,
			TutorHighlights.LINK_LOST]:
		assert_ne(m, "")


func test_link_while_explore_is_on_waits_for_resume() -> void:
	_link_setup()
	explore = true
	hl.show_link("scene_dock")
	assert_eq(runner.runs, [])
	explore = false
	hl.resume()
	assert_eq(runner.runs, [_link_hl("scene_dock")])
