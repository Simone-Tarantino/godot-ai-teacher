extends GutTest
## Rivedere i passi chiusi: elenco cliccabile, frecce, scheda in sola lettura al
## posto di quella corrente (che resta viva), evidenziazione ferma e poi ripresa.

const HL := [{"target": "scene_dock.add_node_button", "arg": "", "text": "Clicca +"},
	{"target": "create_dialog.search", "arg": "", "text": "Scrivi il tipo"}]
const ENGINE_SIGNALS := ["verify_requested", "observed_requested", "different_requested", "rephrase_requested",
	"skip_requested", "hint_requested", "solution_requested", "retry_requested", "create_requested"]


class FakeRunner:
	var runs: Array = []
	var starts: Array = []
	var polling := false
	var at := 0

	func run(h: Array, start := 0) -> void:
		runs.append(h)
		starts.append(start)
		at = start
		polling = not h.is_empty()

	func position() -> int:
		return at

	func stop() -> void:
		polling = false

	func is_polling() -> bool:
		return polling


var dock: TutorDock
var runner: FakeRunner
var hl: TutorHighlights
var explore := false


func before_each() -> void:
	dock = TutorDock.new()
	add_child_autofree(dock)
	runner = FakeRunner.new()
	explore = false
	hl = TutorHighlights.new()
	hl.setup(runner, dock, func() -> bool: return explore)
	# Come in plugin.gd.
	dock.review_changed.connect(hl.set_reviewing)
	dock.hide_highlight_requested.connect(hl.hide)
	dock.show_highlight_requested.connect(hl.show)
	watch_signals(dock)


func _detail(kind := "action") -> Dictionary:
	return {"explanation": "Un **nodo** nuovo.", "kind": kind, "highlights": HL.duplicate(true),
		"instructions": ["Clicca +.", "Premi Create."],
		"code": {"script_path": "res://p.gd", "goal": "muovere", "concepts": ["velocity"]}}


## Quattro passi chiusi (uno per stato, il terzo senza dettaglio), il quinto corrente, un sesto futuro.
func _state(title := "Personaggio 2D") -> TutorialState:
	var steps: Array = []
	for i in 6:
		steps.append({"id": "s%d" % i, "title": "Passo %d" % i, "learn": "cosa %d" % i})
	var st := TutorialState.from_outline("richiesta", {"title": title, "steps": steps})
	var statuses := ["done", "done_differently", "skipped", "seen"]
	for i in 4:
		st.steps[i].status = statuses[i]
		if i != 2:
			st.steps[i].detail = _detail("code" if i == 1 else "action")
	st.current = 4
	st.steps[4].detail = _detail()
	return st


func _open(st: TutorialState) -> void:
	dock.show_outline(st)
	dock.show_step(st.current_step())
	hl.set_step(st.current_step())


func _row_button(i: int) -> Button:
	return dock.outline_list.get_child(i).find_child("Open", true, false)


## Il motore chiude il passo corrente: gli stessi richiami di plugin.gd.
func _close_current(st: TutorialState) -> void:
	st.close_current("done")
	hl.clear()
	dock.show_outline(st)


func test_only_closed_rows_open_and_they_are_real_buttons() -> void:
	_open(_state())
	for i in 4:
		assert_not_null(_row_button(i), "row %d" % i)
		assert_eq(_row_button(i).focus_mode, Control.FOCUS_ALL, "keyboard")
		assert_string_contains(_row_button(i).accessibility_name, "Passo %d" % i)
	assert_null(_row_button(4), "current")
	assert_null(_row_button(5), "future")


func test_row_opens_the_step_read_only_in_place_of_the_current_card() -> void:
	var st := _state()
	var before := st.to_dict()
	_open(st)
	_row_button(1).pressed.emit()
	assert_true(dock.review_card.is_visible_in_tree())
	assert_false(dock.card.is_visible_in_tree())
	assert_eq(dock.review_card.title.text, "Passo 1")
	assert_eq(dock.review_card.caption.text, "PASSO 2 DI 6")
	assert_string_contains(dock.review_card.review_label.text, "fatto diversamente")
	assert_eq(dock.review_card.explanation.get_parsed_text(), "Un nodo nuovo.")
	assert_eq(dock.review_card.instructions.get_child_count(), 2)
	assert_string_contains(dock.review_card.code_info.text, "res://p.gd")
	assert_true(dock.review_card.where_list.is_visible_in_tree())
	for id in dock.review_card.buttons:
		assert_false(dock.review_card.buttons[id].visible, id + " acts on the engine")
	for s in ENGINE_SIGNALS:
		assert_signal_not_emitted(dock, s)
	assert_eq(st.to_dict(), before, "nothing changes in the tutorial")


func test_every_status_is_named() -> void:
	_open(_state())
	var words := ["fatto.", "fatto diversamente.", "saltato.", "visto."]
	for i in 4:
		dock.open_review(i)
		assert_string_ends_with(dock.review_card.review_label.text, words[i])


func test_closed_step_without_detail_shows_title_and_learn_only() -> void:
	_open(_state())
	dock.open_review(2)
	var c := dock.review_card
	assert_eq(c.title.text, "Passo 2")
	assert_true(c.learn.is_visible_in_tree())
	for w in [c.why_row, c.explanation, c.todo_heading, c.instructions, c.code_info, c.where_box]:
		assert_false(w.is_visible_in_tree())


func test_old_step_without_instructions() -> void:
	var st := _state()
	st.steps[0].detail.erase("instructions")
	_open(st)
	dock.open_review(0)
	assert_eq(dock.review_card.why_heading.text, "Spiegazione")
	assert_false(dock.review_card.todo_heading.is_visible_in_tree())


func test_current_and_future_steps_do_not_open() -> void:
	_open(_state())
	for i in [-1, 4, 5, 99]:
		dock.open_review(i)
		assert_false(dock.is_reviewing(), str(i))


func test_arrows_walk_the_closed_steps_and_come_back() -> void:
	_open(_state())
	assert_false(dock.card.prev_button.disabled)
	assert_true(dock.card.next_button.disabled, "future steps stay closed")
	dock.card.prev_button.pressed.emit()
	assert_eq(dock.review_card.title.text, "Passo 3")
	assert_true(dock.review_card.prev_button.has_focus(), "keyboard goes on from the same arrow")
	for i in 3:
		dock.review_card.prev_button.pressed.emit()
	assert_eq(dock.review_card.title.text, "Passo 0")
	assert_true(dock.review_card.prev_button.disabled)
	assert_true(dock.review_card.back_button.has_focus(), "the arrow is off: focus is not lost")
	for i in 3:
		dock.review_card.next_button.pressed.emit()
	assert_eq(dock.review_card.title.text, "Passo 3")
	dock.review_card.next_button.pressed.emit()
	assert_false(dock.is_reviewing())
	assert_true(dock.card.is_visible_in_tree())
	assert_signal_emit_count(dock, "review_changed", 2, "once open, once closed")


func test_first_step_has_nothing_before() -> void:
	var st := TutorialState.from_outline("r", {"title": "T", "steps": [{"id": "a", "title": "A", "learn": ""}]})
	st.steps[0].detail = _detail()
	_open(st)
	assert_true(dock.card.prev_button.disabled)


func test_navigation_works_while_busy() -> void:
	_open(_state())
	dock.set_busy(true)
	assert_false(dock.card.prev_button.disabled)
	dock.open_review(0)
	assert_false(dock.review_card.back_button.disabled)


func test_hidden_current_card_keeps_receiving_updates() -> void:
	var st := _state()
	_open(st)
	dock.open_review(0)
	dock.show_feedback("Manca il nodo.")
	dock.show_hint(1, "indizio")
	assert_false(dock.card.is_visible_in_tree())
	dock.review_card.back_button.pressed.emit()
	assert_true(dock.card.feedback_box.is_visible_in_tree())
	assert_true(dock.card.hint_box.is_visible_in_tree())


func test_current_step_closing_meanwhile_keeps_the_review_and_says_so() -> void:
	var st := _state()
	_open(st)
	dock.open_review(0)
	assert_false(dock.review_card.review_note.visible)
	_close_current(st)
	assert_eq(dock.review_card.title.text, "Passo 0")
	assert_true(dock.review_card.is_visible_in_tree())
	assert_false(dock.card.is_visible_in_tree())
	assert_string_contains(dock.review_card.review_note.text, "«Passo 4»")
	st.steps[5].detail = _detail()
	dock.show_step(st.current_step())
	hl.set_step(st.current_step())
	assert_false(dock.card.is_visible_in_tree(), "the new step waits")
	assert_false(runner.polling, "and so does its highlight")
	dock.review_card.back_button.pressed.emit()
	assert_eq(dock.card.title.text, "Passo 5")
	assert_true(runner.polling)
	assert_true(dock.highlight_switch.button_pressed)
	dock.open_review(0)
	assert_false(dock.review_card.review_note.visible, "old news")


func test_finished_meanwhile_and_steps_stay_available() -> void:
	var st := _state()
	st.steps.resize(5)
	_open(st)
	dock.open_review(0)
	_close_current(st)
	dock.show_finished()
	assert_true(dock.is_reviewing())
	assert_string_contains(dock.review_card.review_note.text, "completato")
	assert_eq(dock.review_card.back_button.text, TutorStepCard.BACK_FINISHED)
	dock.review_card.back_button.pressed.emit()
	assert_false(dock.review_card.is_visible_in_tree())
	assert_false(dock.card.is_visible_in_tree())
	_row_button(4).pressed.emit()
	assert_eq(dock.review_card.title.text, "Passo 4")
	assert_true(dock.review_card.next_button.disabled, "nothing after the last one")


func test_replaced_or_removed_tutorial_closes_the_review() -> void:
	_open(_state())
	dock.open_review(0)
	var fresh := _state()
	fresh.current = 0
	for s in fresh.steps:
		s.status = "pending"
	hl.stop()
	runner.runs.clear()
	dock.show_outline(fresh)
	assert_false(dock.is_reviewing(), "same titles, but nothing closed yet")
	assert_eq(runner.runs, [], "the old step's highlight does not come back")
	_open(_state())
	dock.open_review(0)
	dock.show_outline(_state("Altro"))
	assert_false(dock.is_reviewing())
	dock.open_review(0)
	dock.show_outline(null)
	assert_false(dock.is_reviewing())
	assert_false(dock.review_card.is_visible_in_tree())


func test_same_tutorial_read_again_or_revised_keeps_the_review() -> void:
	var st := _state()
	_open(st)
	dock.open_review(1)
	dock.show_outline(TutorialState.from_dict(st.to_dict()))
	assert_true(dock.is_reviewing())
	st.replace_remaining([{"id": "n", "title": "Nuovo", "learn": ""}])
	dock.show_outline(st)
	assert_eq(dock.review_card.caption.text, "PASSO 2 DI 5")


func test_highlight_stops_and_resumes_where_it_was() -> void:
	_open(_state())
	runner.at = 1
	dock.open_review(0)
	assert_false(runner.polling)
	assert_true(dock.highlight_switch.disabled)
	assert_false(dock.highlight_switch.button_pressed)
	dock.open_review(1)
	dock.close_review()
	assert_eq(runner.starts, [0, 1])
	assert_true(dock.highlight_switch.button_pressed)


func test_highlight_hidden_by_the_person_stays_hidden() -> void:
	_open(_state())
	dock.highlight_switch.button_pressed = false
	dock.open_review(0)
	dock.close_review()
	assert_false(runner.polling)
	assert_false(dock.highlight_switch.button_pressed)
	assert_false(dock.highlight_switch.disabled)


func test_explore_and_review_pauses_do_not_disturb_each_other() -> void:
	_open(_state())
	# Esplora acceso e spento durante la revisione.
	dock.open_review(0)
	explore = true
	hl.pause()
	explore = false
	hl.resume()
	assert_false(runner.polling, "still reviewing")
	dock.close_review()
	assert_true(runner.polling)
	# Esplora acceso prima, spento durante.
	explore = true
	hl.pause()
	dock.open_review(0)
	explore = false
	hl.resume()
	assert_false(runner.polling)
	dock.close_review()
	assert_true(runner.polling)
	# Esplora acceso prima della fine della revisione, spento dopo.
	dock.open_review(0)
	explore = true
	hl.pause()
	dock.close_review()
	assert_false(runner.polling, "explore is on")
	explore = false
	hl.resume()
	assert_true(runner.polling)


func test_chat_link_during_the_review_does_not_wake_the_step() -> void:
	_open(_state())
	dock.open_review(0)
	assert_eq(hl.show_link("scene_dock.add_node_button"), "")
	assert_true(dock.highlight_switch.button_pressed)
	assert_false(dock.highlight_switch.disabled)
	hl.escape_link()
	assert_false(runner.polling)
	assert_true(dock.highlight_switch.disabled)
	# Anche tolto mentre "Cos'è questo?" lo teneva fermo.
	hl.show_link("scene_dock.add_node_button")
	explore = true
	hl.pause()
	hl.cancel_link()
	explore = false
	hl.resume()
	assert_false(runner.polling)
	dock.close_review()
	assert_true(runner.polling)
	assert_true(dock.highlight_switch.button_pressed)


func test_chat_link_open_across_the_review() -> void:
	_open(_state())
	runner.at = 1
	hl.show_link("scene_dock.add_node_button")
	dock.open_review(0)
	assert_true(hl.link_shown(), "the link is not the step's highlight")
	dock.close_review()
	assert_true(hl.link_shown())
	hl.escape_link()
	assert_true(runner.polling)
	assert_eq(runner.starts.back(), 1)
	hl.show_link("scene_dock.add_node_button")
	dock.open_review(0)
	hl.escape_link()
	assert_false(runner.polling)
	dock.close_review()
	assert_true(runner.polling)


func test_failed_new_tutorial_keeps_review_and_highlight_waiting() -> void:
	_open(_state())
	dock.open_review(0)
	hl.stop()
	hl.start_failed()
	assert_false(runner.polling)
	assert_true(dock.is_reviewing())
	dock.close_review()
	assert_true(runner.polling)


func test_explore_keeps_the_position() -> void:
	_open(_state())
	runner.at = 1
	explore = true
	hl.pause()
	explore = false
	hl.resume()
	assert_eq(runner.starts.back(), 1, "without a review")
	# "Cos'è questo?" acceso durante la revisione e spento dopo.
	dock.open_review(0)
	explore = true
	hl.pause()
	dock.close_review()
	explore = false
	hl.resume()
	assert_eq(runner.starts.back(), 1, "across the end of the review")
	# Acceso prima della revisione e spento durante.
	explore = true
	hl.pause()
	dock.open_review(0)
	explore = false
	hl.resume()
	dock.close_review()
	assert_eq(runner.starts.back(), 1, "across its start")
	hl.set_step(_state().current_step())
	assert_eq(runner.starts.back(), 0, "a new step starts from the beginning")


func test_link_clicked_during_the_review_counts_as_progress() -> void:
	_open(_state())
	dock.open_review(0)
	hl.show_link("create_dialog.search")
	runner.polling = false
	hl.finished()
	dock.close_review()
	assert_eq(runner.starts.back(), 0, "another element: no progress")
	dock.open_review(0)
	hl.show_link("scene_dock.add_node_button")
	hl.escape_link()
	dock.close_review()
	assert_eq(runner.starts.back(), 0, "not clicked")
	dock.open_review(0)
	hl.show_link("scene_dock.add_node_button")
	runner.polling = false
	hl.finished()
	dock.close_review()
	assert_eq(runner.starts.back(), 1)
	dock.open_review(0)
	hl.show_link("create_dialog.search")
	runner.polling = false
	hl.finished()
	var runs := runner.runs.size()
	dock.close_review()
	assert_eq(runner.runs.size(), runs, "that was the last one")
