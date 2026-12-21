extends GutTest
## La riga d'attesa (tempo trascorso e Annulla) e il menu dell'effort.

var row: TutorWaitRow


func before_each() -> void:
	row = TutorWaitRow.new()
	add_child_autofree(row)
	watch_signals(row)


func after_each() -> void:
	TutorEffortPicker._last = "medium"


func test_counts_seconds() -> void:
	row.start("Attendi la risposta…")
	for i in 3:
		row._tick()
	assert_eq(row.elapsed_text(), "Attendi la risposta… 3 s")
	assert_true(row.visible)


func test_second_attempt_adds_a_suffix_and_first_removes_it() -> void:
	row.start("Attendi la risposta…")
	row.set_attempt(2)
	assert_eq(row.elapsed_text(), "Attendi la risposta… 0 s · secondo tentativo")
	row.set_attempt(1)
	assert_eq(row.elapsed_text(), "Attendi la risposta… 0 s")


func test_start_again_resets() -> void:
	row.start("Attendi la risposta…")
	row._tick()
	row.set_attempt(2)
	row.start("Attendi la risposta…")
	assert_eq(row.elapsed_text(), "Attendi la risposta… 0 s")


func test_stop_hides_the_row() -> void:
	row.start("x")
	row.stop()
	assert_false(row.visible)


func test_cancel_button_emits() -> void:
	row.start("x")
	row.cancel_button.pressed.emit()
	assert_signal_emitted(row, "cancel_pressed")


func test_picker_defaults_to_medium() -> void:
	var picker: TutorEffortPicker = autofree(TutorEffortPicker.new())
	assert_eq(picker.effort(), "medium")
	assert_eq(picker.get_item_text(picker.selected), "Medio")


func test_picker_choice_carries_to_a_new_picker() -> void:
	var first: TutorEffortPicker = autofree(TutorEffortPicker.new())
	first.select(2)
	first.item_selected.emit(2)
	assert_eq(first.effort(), "high")
	var second: TutorEffortPicker = autofree(TutorEffortPicker.new())
	assert_eq(second.effort(), "high")
	assert_eq(second.get_item_text(second.selected), "Alto")


func test_picker_unsupported_is_disabled_with_a_tooltip() -> void:
	var picker: TutorEffortPicker = autofree(TutorEffortPicker.new())
	picker.set_supported(false)
	assert_true(picker.disabled)
	assert_eq(picker.tooltip_text, "Questo fornitore non permette di scegliere l'effort.")
	picker.set_supported(true)
	assert_false(picker.disabled)
	assert_eq(picker.tooltip_text, "")


func test_explore_bubble_counts_while_waiting_without_cancel() -> void:
	var bubble: ExploreBubble = ExploreBubble.new()
	add_child_autofree(bubble)
	bubble.set_waiting(true)
	bubble._tick()
	bubble._tick()
	assert_eq(bubble.wait_label.text, "Attendi la risposta… 2 s")
	assert_true(bubble.wait_label.visible)
	bubble.set_waiting(false)
	assert_false(bubble.wait_label.visible)
