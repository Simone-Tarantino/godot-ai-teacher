extends GutTest

const TEXT_ONLY := "Evidenziazione non disponibile per questo passo."
const HIDDEN := "Hai nascosto l'evidenziazione."
const VERSION_WARNING := "Plugin provato con Godot dalla 4.5 alla 4.8: con questa versione alcune evidenziazioni potrebbero mancare."
const SOLUTION_CONFIRM := "Vuoi davvero vedere la soluzione? Provare ancora o chiedere un suggerimento ti insegna di più."
const CONSENT := "Per generare i tutorial e rispondere alle tue domande, il contenuto di questo progetto (scene, script, impostazioni) e le conversazioni con il tutor (le tue domande e le sue risposte) vengono inviati ad Anthropic tramite la tua API key. Quando crei un tutorial vengono inviati anche i concetti che hai imparato nei tutorial precedenti, compresi quelli di altri progetti. Se a una domanda alleghi screenshot o video dello schermo dell'editor o del gioco, o immagini dal disco, vengono inviate anche quelle immagini. Vuoi continuare?\n\nLa scelta vale per tutti i progetti aperti con questo editor; puoi revocarla in Impostazioni."
const STEP_BUTTONS := ["verify", "different", "skip", "hint", "solution", "observed"]
const HL := [{"target": "scene_dock.add_node_button", "arg": "", "text": "Clicca +"}]

var dock: TutorDock


func before_each() -> void:
	dock = TutorDock.new()
	add_child_autofree(dock)
	watch_signals(dock)


func _state(statuses: Array, current: int) -> TutorialState:
	var steps: Array = []
	for i in statuses.size():
		steps.append({"id": "s%d" % i, "title": "Passo %d" % i, "learn": "cosa %d" % i})
	var st := TutorialState.from_outline("richiesta", {"title": "Personaggio 2D", "steps": steps})
	for i in statuses.size():
		st.steps[i]["status"] = statuses[i]
		if i < current:
			st.steps[i]["detail"] = {"kind": "action"}
	st.current = current
	return st


func _step(kind: String, highlights := HL) -> Dictionary:
	var check_type: String = {"action": "node_exists", "code": "ai_code", "observe": "manual_seen"}[kind]
	return {"id": "s0", "title": "Aggiungi il personaggio", "learn": "nodi", "status": "pending",
		"detail": {"explanation": "Crea un nodo CharacterBody2D.", "kind": kind, "highlights": highlights,
			"instructions": ["Clicca + nel pannello Scene.", "Cerca CharacterBody2D.", "Premi Create."],
			"check": {"type": check_type},
			"code": {"script_path": "res://player.gd" if kind == "code" else "", "goal": "muovere il personaggio",
				"concepts": ["Input.get_vector", "move_and_slide"]}}}


func _visible_step_buttons() -> Array:
	var out: Array = []
	for id in STEP_BUTTONS:
		if dock.get_button(id).is_visible_in_tree():
			out.append(id)
	return out


func _press(id: String) -> void:
	dock.get_button(id).pressed.emit()


# --- Empty state and warnings ---


func test_empty_state_has_no_step_buttons() -> void:
	assert_eq(_visible_step_buttons(), [])
	assert_true(dock.get_button("create").is_visible_in_tree())
	assert_true(dock.request_field.is_visible_in_tree())


func test_warnings_shown_only_when_needed() -> void:
	dock.show_warnings(true, true)
	assert_false(dock.version_warning.is_visible_in_tree())
	assert_false(dock.language_warning.is_visible_in_tree())
	dock.show_warnings(false, false)
	assert_true(dock.version_warning.is_visible_in_tree())
	assert_eq(dock.version_warning.text, VERSION_WARNING)
	assert_true(dock.language_warning.is_visible_in_tree())


# --- Create ---


func test_create_emits_request_text() -> void:
	dock.request_field.text = "  un personaggio 2D che muovo con le frecce "
	_press("create")
	assert_signal_emitted_with_parameters(dock, "create_requested", ["un personaggio 2D che muovo con le frecce", "medium"])


func test_create_with_empty_text_does_nothing() -> void:
	dock.request_field.text = "   "
	_press("create")
	assert_signal_not_emitted(dock, "create_requested")


func test_create_with_tutorial_in_progress_asks_confirmation() -> void:
	dock.show_outline(_state(["done", "pending"], 1))
	dock.request_field.text = "altro"
	_press("create")
	assert_signal_not_emitted(dock, "create_requested")
	assert_true(dock.replace_dialog.visible)
	dock.replace_dialog.canceled.emit()
	assert_signal_not_emitted(dock, "create_requested")
	_press("create")
	dock.replace_dialog.confirmed.emit()
	assert_signal_emitted_with_parameters(dock, "create_requested", ["altro", "medium"])


func test_create_after_finished_needs_no_confirmation() -> void:
	dock.show_outline(_state(["done", "done"], 2))
	dock.show_finished()
	dock.request_field.text = "altro"
	_press("create")
	assert_signal_emitted_with_parameters(dock, "create_requested", ["altro", "medium"])


# --- Outline ---


func _rows() -> Array:
	return dock.outline_list.get_children().filter(func(r: Node) -> bool: return r.has_meta("tutor_row"))


func _row_text(row: Node) -> String:
	return (row.find_child("Mark", true, false) as Label).text + " " + (row.find_child("Title", true, false) as Label).text


func test_outline_rows_mark_every_status() -> void:
	dock.show_outline(_state(["done", "done_differently", "skipped", "seen", "pending", "pending"], 4))
	assert_eq(dock.outline_title.text, "Personaggio 2D")
	var rows := _rows()
	assert_eq(rows.map(func(r: Node) -> String: return r.get_meta("tutor_row")),
		["done", "done_differently", "skipped", "seen", "current", "future"])
	assert_string_contains(_row_text(rows[0]), "✓ Passo 0")
	assert_string_contains(_row_text(rows[1]), "Passo 1")
	assert_string_contains(_row_text(rows[1]), "diversamente")
	assert_string_contains(_row_text(rows[2]), "saltato")
	assert_string_contains(_row_text(rows[3]), "visto")
	assert_string_contains(_row_text(rows[5]), "6. Passo 5")
	for r in rows:
		for c in r.find_children("*", "Label", true, false):
			assert_false((c as Label).text.contains("👁"), "no emoji that needs a fallback font")


func test_only_the_current_row_is_marked_current_and_stands_out() -> void:
	dock.show_outline(_state(["done", "pending", "pending"], 1))
	var current := _rows().filter(func(r: Node) -> bool: return r.get_meta("tutor_row") == "current")
	assert_eq(current.size(), 1)
	var title: Label = current[0].find_child("Title", true, false)
	assert_eq(title.text, "Passo 1")
	assert_true(title.has_theme_font_override("font"), "bold")
	assert_eq(title.get_theme_color("font_color"), dock.palette.accent)
	assert_true(current[0].get_theme_stylebox("panel") is StyleBoxFlat, "row background")
	var done_title: Label = _rows()[0].find_child("Title", true, false)
	assert_ne(done_title.get_theme_color("font_color"), dock.palette.text, "done text is dimmed")
	var done_mark: Label = _rows()[0].find_child("Mark", true, false)
	assert_eq(done_mark.get_theme_color("font_color"), dock.palette.success, "green check")


func test_outline_progress_and_folded_list_with_an_active_step() -> void:
	dock.show_outline(_state(["done", "skipped", "pending", "pending"], 2))
	assert_eq(dock.progress_label.text, "Passo 3 di 4")
	assert_eq(dock.progress_bar.max_value, 4.0)
	assert_eq(dock.progress_bar.value, 2.0, "done and skipped steps")
	var toggle := dock.get_button("outline_toggle")
	assert_true(toggle.is_visible_in_tree())
	assert_eq(toggle.text, "Mostra tutti i passi")
	assert_false(dock.outline_list.is_visible_in_tree(), "folded by default")
	_press("outline_toggle")
	assert_true(dock.outline_list.is_visible_in_tree())
	assert_eq(toggle.text, "Nascondi i passi")
	dock.show_outline(_state(["done", "skipped", "done", "pending"], 3))
	assert_true(dock.outline_list.is_visible_in_tree(), "the choice stays while the tutorial goes on")
	_press("outline_toggle")
	assert_false(dock.outline_list.is_visible_in_tree())
	assert_eq(toggle.text, "Mostra tutti i passi")


func _statuses(closed: int, total: int) -> Array:
	var out := []
	for i in total:
		out.append("done" if i < closed else "pending")
	return out


func _settle() -> void:
	for i in 4:
		await get_tree().process_frame


func test_long_steps_list_scrolls_inside_a_limited_area() -> void:
	dock.show_outline(_state(_statuses(24, 30), 24))
	_press("outline_toggle")
	await _settle()
	var area: ScrollContainer = dock.outline_box.steps_scroll
	var limit := TutorStyle.px(TutorStyle.palette(), TutorOutlineView.STEPS_MAX_HEIGHT)
	assert_almost_eq(area.size.y, float(limit), 1.0)
	assert_gt(dock.outline_list.size.y, area.size.y, "the rest scrolls inside")
	var current: Control = _rows()[24]
	assert_true(area.get_global_rect().grow(1).encloses(current.get_global_rect()), "opens on the current step")
	area.scroll_vertical = 0
	dock.show_outline(_state(_statuses(24, 30), 24))
	await _settle()
	assert_eq(area.scroll_vertical, 0, "a refresh of the same step keeps the position")
	dock.show_outline(_state(_statuses(25, 30), 25))
	await _settle()
	assert_true(area.get_global_rect().grow(1).encloses(_rows()[25].get_global_rect()), "follows the new step")


func test_short_steps_list_takes_only_its_height() -> void:
	dock.show_outline(_state(["done", "pending"], 1))
	_press("outline_toggle")
	await _settle()
	var area: ScrollContainer = dock.outline_box.steps_scroll
	assert_gt(area.size.y, 0.0)
	assert_almost_eq(area.size.y, dock.outline_list.get_combined_minimum_size().y, 1.0)
	assert_false(area.get_v_scroll_bar().visible)


func test_steps_list_has_a_border_that_folds_with_it() -> void:
	dock.show_outline(_state(_statuses(24, 30), 24))
	var frame: PanelContainer = dock.outline_box.steps_frame
	assert_false(frame.is_visible_in_tree(), "no empty frame while folded")
	_press("outline_toggle")
	await _settle()
	assert_true(frame.is_visible_in_tree())
	var style: StyleBoxFlat = frame.get_theme_stylebox("panel")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		assert_gt(style.get_border_width(side), 0)
	assert_gt(style.border_color.a, 0.0)
	var area: ScrollContainer = dock.outline_box.steps_scroll
	assert_true(frame.get_global_rect().grow(-1).encloses(area.get_global_rect()), "rows never cover the border")


func test_outline_toggle_works_while_busy() -> void:
	dock.show_outline(_state(["pending", "pending"], 0))
	dock.set_busy(true)
	assert_false(dock.get_button("outline_toggle").disabled)


func test_outline_null_returns_to_empty_state() -> void:
	dock.show_outline(_state(["pending", "pending"], 0))
	dock.show_step(_step("action"))
	dock.show_outline(null)
	assert_false(dock.outline_box.is_visible_in_tree())
	assert_eq(_rows(), [])
	assert_eq(_visible_step_buttons(), [])
	assert_false(dock.explanation.is_visible_in_tree())
	dock.request_field.text = "nuovo"
	_press("create")
	assert_signal_emitted_with_parameters(dock, "create_requested", ["nuovo", "medium"])


# --- Step buttons per kind ---


func test_action_step_buttons() -> void:
	dock.show_step(_step("action"))
	assert_eq(_visible_step_buttons(), ["verify", "different", "skip"])
	assert_eq(dock.get_button("verify").text, "Verifica")
	assert_eq(dock.get_button("different").text, "L'ho fatto diversamente")
	assert_eq(dock.get_button("skip").text, "Salta passo")


func test_code_step_buttons_and_info() -> void:
	dock.show_step(_step("code"))
	assert_eq(_visible_step_buttons(), ["verify", "different", "skip", "hint", "solution"])
	assert_eq(dock.get_button("hint").text, "Suggerimento")
	assert_eq(dock.get_button("solution").text, "Mostra soluzione")
	assert_true(dock.code_info.is_visible_in_tree())
	assert_string_contains(dock.code_info.text, "res://player.gd")
	assert_string_contains(dock.code_info.text, "muovere il personaggio")
	assert_string_contains(dock.code_info.text, "move_and_slide")


func test_observe_step_buttons() -> void:
	dock.show_step(_step("observe"))
	assert_eq(_visible_step_buttons(), ["skip", "observed"])
	assert_eq(dock.get_button("observed").text, "Ho visto")
	assert_false(dock.code_info.is_visible_in_tree())


func test_step_shows_title_and_explanation() -> void:
	dock.show_step(_step("action"))
	assert_string_contains(dock.step_title.text, "Aggiungi il personaggio")
	assert_eq(dock.explanation.text, "Crea un nodo CharacterBody2D.")
	assert_true(dock.explanation.bbcode_enabled, "safe: the text comes through TutorText")


func test_card_caption_learn_and_bold_title() -> void:
	dock.show_outline(_state(["done", "pending", "pending"], 1))
	var step: Dictionary = _step("action")
	step.id = "s1"
	dock.show_step(step)
	var card: TutorStepCard = dock.card
	assert_eq(card.caption.text, "PASSO 2 DI 3")
	assert_true(card.title.has_theme_font_override("font"), "bold title")
	assert_gt(card.title.get_theme_font_size("font_size"), card.learn.get_theme_font_size("font_size"))
	assert_true(card.learn.is_visible_in_tree())
	assert_eq(card.learn.text, "Cosa impari: nodi")
	assert_ne(card.learn.get_theme_color("font_color"), dock.palette.text, "dimmed")
	var panel := card.get_theme_stylebox("panel") as StyleBoxFlat
	assert_not_null(panel, "card has its own background")
	assert_gt(panel.border_width_left, 0)
	assert_eq(panel.border_color, dock.palette.accent)


func test_why_and_numbered_instructions() -> void:
	dock.show_step(_step("action"))
	var card: TutorStepCard = dock.card
	assert_eq(card.why_heading.text, "Perché")
	assert_true(card.why_heading.is_visible_in_tree())
	assert_eq(card.todo_heading.text, "Cosa fare")
	assert_true(card.todo_heading.is_visible_in_tree())
	assert_eq(_lines(), ["1. Clicca + nel pannello Scene.", "2. Cerca CharacterBody2D.", "3. Premi Create."])
	dock.show_step(_step("observe"))
	assert_eq(card.instructions.get_child_count(), 3, "rebuilt, not appended")


func test_old_detail_without_instructions_shows_one_section() -> void:
	var step := _step("action")
	step.detail.erase("instructions")
	step.detail.explanation = "Apri il menu Scene, scegli Save Scene e premi Save."
	dock.show_step(step)
	var card: TutorStepCard = dock.card
	assert_eq(dock.explanation.text, "Apri il menu Scene, scegli Save Scene e premi Save.")
	assert_true(card.why_heading.is_visible_in_tree())
	assert_eq(card.why_heading.text, "Spiegazione")
	assert_false(card.todo_heading.is_visible_in_tree())
	assert_false(card.instructions.is_visible_in_tree())
	assert_eq(_visible_step_buttons(), ["verify", "different", "skip"])


func test_code_section_has_its_own_heading() -> void:
	dock.show_step(_step("code"))
	assert_true(dock.card.code_heading.is_visible_in_tree())
	dock.show_step(_step("action"))
	assert_false(dock.card.code_heading.is_visible_in_tree())


func test_primary_button_per_kind() -> void:
	for kind in ["action", "code"]:
		dock.show_step(_step(kind))
		assert_eq(dock.get_button("verify").get_meta("tutor_role"), "primary", kind)
	dock.show_step(_step("observe"))
	assert_eq(dock.get_button("observed").get_meta("tutor_role"), "primary")
	assert_true(dock.get_button("observed").has_theme_stylebox_override("normal"), "accent background")
	for id in ["different", "hint", "solution"]:
		assert_eq(dock.get_button(id).get_meta("tutor_role"), "secondary", id)
	assert_eq(dock.get_button("skip").get_meta("tutor_role"), "least")
	assert_true(dock.get_button("skip").flat)
	var flow := dock.get_button("verify").get_parent()
	assert_eq(flow.get_child(0), dock.get_button("verify"), "primary first")


func test_step_buttons_emit_intents() -> void:
	dock.show_step(_step("code"))
	_press("verify")
	_press("skip")
	_press("hint")
	assert_signal_emitted(dock, "verify_requested")
	assert_signal_emitted(dock, "skip_requested")
	assert_signal_emitted(dock, "hint_requested")
	dock.show_step(_step("observe"))
	_press("observed")
	assert_signal_emitted(dock, "observed_requested")


func test_show_step_does_not_mutate_step() -> void:
	var step := _step("code")
	var copy := step.duplicate(true)
	dock.show_step(step)
	assert_eq(step, copy)


func test_step_without_detail_shows_retry_not_buttons() -> void:
	var step := _step("action")
	step["detail"] = {}
	dock.show_step(step)
	assert_eq(_visible_step_buttons(), ["skip"], "only Salta passo, so nobody stays stuck")
	assert_true(dock.get_button("detail_retry").is_visible_in_tree())
	_press("detail_retry")
	assert_signal_emitted(dock, "retry_requested")


func test_outline_with_undetailed_current_step_shows_retry() -> void:
	dock.show_step(_step("action"))
	dock.show_outline(_state(["done", "pending"], 1))
	assert_eq(_visible_step_buttons(), ["skip"])
	assert_true(dock.get_button("detail_retry").is_visible_in_tree())
	assert_string_contains(dock.step_title.text, "Passo 1")


# --- Busy ---


func test_buttons_disabled_while_busy() -> void:
	dock.show_step(_step("code"))
	dock.set_busy(true)
	assert_true(dock.wait_row.is_visible_in_tree())
	for id in ["verify", "different", "skip", "hint", "solution", "create", "retry", "detail_retry"]:
		assert_true(dock.get_button(id).disabled, id + " disabled while busy")
	dock.set_busy(false)
	assert_false(dock.wait_row.is_visible_in_tree())
	for id in ["verify", "different", "skip", "hint", "solution", "create"]:
		assert_false(dock.get_button(id).disabled, id + " enabled when idle")


# --- Text only ---


func _where_items() -> Array:
	return dock.card.where_list.get_children().map(func(l: Label) -> String: return l.text)


func test_text_only_section_for_step_without_highlights() -> void:
	dock.show_step(_step("action", []))
	assert_true(dock.card.where_box.is_visible_in_tree())
	assert_eq(dock.card.where_heading.text, "Dove guardare")
	assert_eq(dock.card.where_reason.text, TEXT_ONLY)
	assert_eq(_where_items(), [])


func test_text_only_section_appears_on_signal() -> void:
	dock.show_step(_step("action"))
	assert_false(dock.card.where_box.is_visible_in_tree())
	dock.show_text_only()
	assert_true(dock.card.where_box.is_visible_in_tree())
	assert_eq(dock.card.where_reason.text, TEXT_ONLY)
	dock.show_step(_step("action"))
	assert_false(dock.card.where_box.is_visible_in_tree())


func test_where_section_lists_highlight_texts_as_bullets() -> void:
	var hl := [{"target": "scene_dock.add_node_button", "arg": "", "text": "Clicca +"},
		{"target": "create_dialog.search", "arg": "", "text": "Scrivi CharacterBody2D"}]
	dock.show_step(_step("action", hl))
	dock.show_text_only("Clicca + per aggiungere un nodo.")
	assert_eq(_where_items(), ["• Clicca +", "• Scrivi CharacterBody2D", "• Clicca + per aggiungere un nodo."])
	var item: Label = dock.card.where_list.get_child(0)
	assert_eq(item.get_theme_color("font_color"), dock.palette.text, "normal text colour")
	assert_ne(dock.card.where_reason.get_theme_color("font_color"), dock.palette.warning, "not a yellow line")
	assert_ne(dock.card.where_reason.get_theme_color("font_color"), dock.palette.text, "small dimmed reason")
	assert_false(dock.card.buttons.has("show_highlight"), "no show button inside the step")


# --- Different ---


func test_different_asks_optional_description() -> void:
	dock.show_step(_step("action"))
	_press("different")
	assert_signal_not_emitted(dock, "different_requested")
	assert_true(dock.different_dialog.visible)
	dock.different_field.text = "Ho usato Area2D "
	dock.different_dialog.confirmed.emit()
	assert_signal_emitted_with_parameters(dock, "different_requested", ["Ho usato Area2D"])


func test_different_canceled_emits_nothing() -> void:
	dock.show_step(_step("action"))
	_press("different")
	dock.different_dialog.canceled.emit()
	assert_signal_not_emitted(dock, "different_requested")


# --- Hint and solution ---


func test_hint_shows_level() -> void:
	dock.show_step(_step("code"))
	dock.show_hint(2, "Leggi l'input, poi muovi.")
	assert_true(dock.hint_label.is_visible_in_tree())
	assert_string_contains(dock.hint_label.text, "2")
	assert_string_contains(dock.hint_label.text, "Leggi l'input, poi muovi.")


func test_solution_requested_only_after_confirmation() -> void:
	dock.show_step(_step("code"))
	_press("solution")
	assert_signal_not_emitted(dock, "solution_requested")
	assert_true(dock.solution_dialog.visible)
	assert_eq(dock.solution_dialog.dialog_text, SOLUTION_CONFIRM)
	dock.solution_dialog.canceled.emit()
	assert_signal_not_emitted(dock, "solution_requested")
	_press("solution")
	dock.solution_dialog.confirmed.emit()
	assert_signal_emitted(dock, "solution_requested")


func test_solution_view_is_read_only_and_lists_files() -> void:
	dock.show_step(_step("code"))
	assert_false(dock.solution_view.is_visible_in_tree())
	dock.show_solution({"files": [
		{"path": "res://player.gd", "action": "create", "content": "extends CharacterBody2D", "why": "muove il personaggio"},
		{"path": "res://main.tscn", "action": "modify", "content": "[node]", "why": "collega lo script"}],
		"notes": "Salva la scena."})
	var view: RichTextLabel = dock.solution_view
	assert_true(view.is_visible_in_tree())
	assert_true(view.bbcode_enabled, "BBCode only from TutorText and our own tags")
	assert_false(view.selection_enabled)
	assert_false(view.context_menu_enabled)
	for s in ["res://player.gd", "muove il personaggio", "res://main.tscn", "collega lo script", "Salva la scena.",
			"extends CharacterBody2D", "[node]"]:
		assert_string_contains(view.get_parsed_text(), s)
	assert_string_contains(view.text, "[code]extends CharacterBody2D[/code]", "the code stays monospace")
	assert_false(view.text.contains("[node]"), "brackets in the code are escaped")


func test_new_step_hides_previous_hint_and_solution() -> void:
	dock.show_step(_step("code"))
	dock.show_hint(1, "indizio")
	dock.show_solution({"files": [], "notes": "n"})
	dock.show_step(_step("action"))
	assert_false(dock.hint_label.is_visible_in_tree())
	assert_false(dock.solution_view.is_visible_in_tree())


# --- Messages and errors ---


func test_feedback_and_notice_are_shown() -> void:
	dock.show_step(_step("action"))
	dock.show_feedback("Manca il nodo Player.")
	assert_true(dock.card.feedback_box.is_visible_in_tree())
	assert_eq(dock.card.feedback_label.get_parsed_text(), "Non ancora: Manca il nodo Player.")
	assert_false(dock.message_label.is_visible_in_tree(), "feedback lives in the step card")
	dock.show_notice("Avviso.")
	assert_true(dock.message_label.is_visible_in_tree())
	assert_string_contains(dock.message_label.text, "Avviso.")


func test_feedback_success_and_not_yet_differ_by_word_and_colour() -> void:
	dock.show_step(_step("code"))
	dock.show_feedback("Lo script muove il personaggio.", true)
	assert_eq(dock.card.feedback_label.get_parsed_text(), "Fatto: Lo script muove il personaggio.")
	var ok_border: Color = (dock.card.feedback_box.get_theme_stylebox("panel") as StyleBoxFlat).border_color
	dock.show_feedback("Manca move_and_slide.")
	assert_eq(dock.card.feedback_label.get_parsed_text(), "Non ancora: Manca move_and_slide.")
	var no_border: Color = (dock.card.feedback_box.get_theme_stylebox("panel") as StyleBoxFlat).border_color
	assert_ne(ok_border, no_border)
	dock.set_busy(true)
	assert_false(dock.card.feedback_box.is_visible_in_tree(), "a new request clears it")
	dock.set_busy(false)
	dock.show_feedback("x")
	dock.show_step(_step("action"))
	assert_false(dock.card.feedback_box.is_visible_in_tree(), "a new step clears it")


func test_hint_has_its_own_box() -> void:
	dock.show_step(_step("code"))
	dock.show_hint(1, "Pensa al nodo Timer.")
	assert_true(dock.card.hint_box.is_visible_in_tree())
	assert_true(dock.card.hint_box.get_theme_stylebox("panel") is StyleBoxFlat)


func test_error_is_red_with_retry() -> void:
	dock.show_error("La API key non è valida o non ha i permessi.")
	assert_true(dock.error_label.is_visible_in_tree())
	assert_eq(dock.error_label.text, "La API key non è valida o non ha i permessi.")
	assert_true(dock.error_label.has_theme_color_override("font_color"))
	var red: Color = dock.error_label.get_theme_color("font_color")
	assert_true(red.r > 0.8 and red.g < 0.5 and red.b < 0.5, "error text is red")
	assert_true(dock.get_button("retry").is_visible_in_tree())
	_press("retry")
	assert_signal_emitted(dock, "retry_requested")


func test_new_busy_period_clears_error() -> void:
	dock.show_error("errore")
	dock.set_busy(true)
	assert_false(dock.error_label.is_visible_in_tree())
	assert_false(dock.get_button("retry").is_visible_in_tree())


func test_finished_hides_step_and_says_so() -> void:
	dock.show_outline(_state(["done", "pending"], 1))
	dock.show_step(_step("action"))
	dock.show_finished()
	assert_eq(_visible_step_buttons(), [])
	assert_true(dock.message_label.is_visible_in_tree())
	assert_string_contains(dock.message_label.text, "completato")


# --- Toolbar ---


func test_toolbar_intents() -> void:
	_press("settings")
	assert_signal_emitted(dock, "settings_requested")
	assert_eq(dock.explore_switch.text, "Cos'è questo?")
	dock.explore_switch.button_pressed = true
	assert_signal_emitted_with_parameters(dock, "explore_toggled", [true])


func test_toolbar_order_with_separators() -> void:
	var bar: Container = dock.toolbar
	var kids := bar.get_children().filter(func(c: Node) -> bool: return c != dock.record_stop_button)
	assert_eq(kids.size(), 6)
	assert_eq(kids[0], dock.explore_switch)
	assert_eq(kids[1], dock.ask_button)
	assert_true(kids[2] is VSeparator)
	assert_eq(kids[3], dock.highlight_switch)
	assert_true(kids[4] is VSeparator)
	assert_eq(kids[5], dock.get_button("settings"))


func test_ask_button_asks_for_the_window() -> void:
	assert_eq(dock.ask_button.tooltip_text, TutorDock.ASK_TOOLTIP)
	dock.ask_button.pressed.emit()
	assert_signal_emitted(dock, "ask_window_requested")
	dock.set_busy(true)
	assert_false(dock.ask_button.disabled, "always available, like the question")


func test_the_dock_no_longer_holds_the_ask_box() -> void:
	var found := []
	var stack: Array[Node] = [dock]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is TutorAskBox:
			found.append(n)
		stack.append_array(n.get_children(true))
	assert_eq(found, [], "«Chiedi al tutor» lives in its own window")
	assert_false("ask_box" in dock)


func test_ask_news_marks_the_button_until_cleared() -> void:
	var tip := dock.ask_button.tooltip_text
	dock.set_ask_news(true)
	assert_true(dock.has_ask_news())
	assert_eq(dock.ask_button.tooltip_text, TutorDock.ASK_NEWS_TOOLTIP)
	assert_true(dock.ask_button.has_theme_color_override("icon_normal_color"))
	assert_eq(dock.ask_button.get_theme_color("icon_normal_color"), dock.palette.accent)
	dock.set_ask_news(false)
	assert_eq(dock.ask_button.tooltip_text, tip)
	assert_false(dock.ask_button.has_theme_color_override("icon_normal_color"))


func test_stop_button_only_while_recording_the_editor() -> void:
	assert_false(dock.record_stop_button.visible)
	dock.set_recording("editor", 1.5)
	assert_true(dock.record_stop_button.visible)
	assert_string_contains(dock.record_stop_button.tooltip_text, "1,5")
	dock.set_busy(true)
	assert_false(dock.record_stop_button.disabled)
	dock.record_stop_button.pressed.emit()
	assert_signal_emitted(dock, "stop_recording_requested")
	dock.set_recording("game", 1.0)
	assert_false(dock.record_stop_button.visible, "the game video: the window stays, its stop too")
	dock.set_recording("", 0.0)
	assert_false(dock.record_stop_button.visible)


func test_set_explore_moves_switch_without_emitting() -> void:
	dock.explore_switch.button_pressed = true
	assert_signal_emit_count(dock, "explore_toggled", 1)
	dock.set_explore(false)
	assert_false(dock.explore_switch.button_pressed)
	assert_signal_emit_count(dock, "explore_toggled", 1)


# --- Settings dialog ---


func _saved_providers(d: TutorSettingsDialog) -> Dictionary:
	return get_signal_parameters(d, "saved")[0].providers


func test_settings_dialog_masks_key_and_saves_values() -> void:
	var d := TutorSettingsDialog.new()
	add_child_autofree(d)
	watch_signals(d)
	d.open_with({"api_key": "sk-test", "model": TutorSettings.MODELS[1], "level": "programmer", "consent": true})
	assert_true(d.key_field.secret)
	assert_eq(d.key_field.text, "sk-test")
	assert_eq(d.model_field.text, TutorSettings.MODELS[1])
	assert_eq(d.level_option.get_item_text(d.level_option.selected), "So già programmare")
	d.key_field.text = " sk-new "
	d.level_option.select(0)
	d.confirmed.emit()
	var v: Dictionary = get_signal_parameters(d, "saved")[0]
	assert_eq(v.provider, "anthropic"); assert_eq(v.level, "beginner")
	assert_eq(v.providers.anthropic, {"api_key": "sk-new", "model": TutorSettings.MODELS[1], "consent": true})
	assert_eq(v.providers.keys(), TutorProviders.ids())


func test_settings_dialog_values_per_provider() -> void:
	var d := TutorSettingsDialog.new()
	add_child_autofree(d)
	watch_signals(d)
	d.open_with({"provider": "anthropic", "level": "beginner", "providers": {
		"anthropic": {"api_key": "sk-ant", "model": "claude-sonnet-5-5", "consent": true},
		"openai": {"api_key": "sk-oa", "model": "", "consent": false}}})
	var ids := TutorProviders.ids()
	assert_eq(d.provider_option.item_count, ids.size())
	assert_eq(d.provider_option.get_item_text(ids.find("gemini")), TutorProviders.entry("gemini").label)
	assert_eq(d.provider_option.selected, 0)
	assert_eq(d.consent_check.text, "Consento l'invio del progetto, delle conversazioni con il tutor, dei concetti imparati anche in altri progetti e delle immagini dello schermo e del gioco che allego, ad Anthropic")
	# Cambiando fornitore i campi mostrano i suoi valori; quelli di prima restano in memoria.
	d.key_field.text = "sk-ant-2"
	d.provider_option.select(ids.find("openai")); d.provider_option.item_selected.emit(ids.find("openai"))
	assert_eq(d.key_field.text, "sk-oa")
	assert_eq(d.model_field.text, TutorProviders.default_model("openai"), "empty model: first suggestion")
	assert_false(d.consent_check.button_pressed)
	assert_eq(d.consent_check.text, "Consento l'invio del progetto, delle conversazioni con il tutor, dei concetti imparati anche in altri progetti e delle immagini dello schermo e del gioco che allego, a OpenAI")
	assert_eq(d.key_field.placeholder_text, TutorProviders.entry("openai").key_placeholder)
	d.consent_check.button_pressed = true
	d.model_field.text = " gpt-libero "
	d.provider_option.select(ids.find("zai")); d.provider_option.item_selected.emit(ids.find("zai"))
	assert_eq(d.key_field.text, "")
	assert_eq(d.consent_check.text, "Consento l'invio del progetto, delle conversazioni con il tutor, dei concetti imparati anche in altri progetti e delle immagini dello schermo e del gioco che allego, a Z.ai")
	d.provider_option.select(0); d.provider_option.item_selected.emit(0)
	assert_eq(d.key_field.text, "sk-ant-2")
	assert_true(d.consent_check.button_pressed)
	d.provider_option.select(ids.find("openai")); d.provider_option.item_selected.emit(ids.find("openai"))
	d.confirmed.emit()
	var v: Dictionary = get_signal_parameters(d, "saved")[0]
	assert_eq(v.provider, "openai")
	var ps := _saved_providers(d)
	assert_eq(ps.anthropic, {"api_key": "sk-ant-2", "model": "claude-sonnet-5-5", "consent": true})
	assert_eq(ps.openai, {"api_key": "sk-oa", "model": "gpt-libero", "consent": true})
	assert_eq(ps.zai, {"api_key": "", "model": TutorProviders.default_model("zai"), "consent": false})


func test_settings_dialog_model_suggestions_fill_the_free_field() -> void:
	var d := TutorSettingsDialog.new()
	add_child_autofree(d)
	d.open_with({"provider": "deepseek", "providers": {}})
	var popup := d.model_suggest.get_popup()
	var models: Array = TutorProviders.entry("deepseek").models
	assert_eq(popup.item_count, models.size())
	assert_eq(popup.get_item_text(1), models[1])
	popup.id_pressed.emit(popup.get_item_id(1))
	assert_eq(d.model_field.text, models[1])
	var gem := TutorProviders.ids().find("gemini")
	d.provider_option.select(gem); d.provider_option.item_selected.emit(gem)
	assert_eq(popup.get_item_text(0), TutorProviders.entry("gemini").models[0])


func test_settings_dialog_unknown_provider_opens_on_anthropic() -> void:
	var d := TutorSettingsDialog.new()
	add_child_autofree(d)
	d.open_with({"provider": "boh", "providers": {}})
	assert_eq(d.provider_option.selected, 0)
	assert_eq(d.model_field.text, TutorSettings.MODELS[0])


func test_settings_dialog_level_labels() -> void:
	var d := TutorSettingsDialog.new()
	add_child_autofree(d)
	assert_eq(d.level_option.get_item_text(0), "Parto da zero")
	assert_eq(d.level_option.get_item_text(1), "So già programmare")


# --- Consent dialog ---


func test_consent_dialog_text_and_answers() -> void:
	var d := TutorConsentDialog.new()
	add_child_autofree(d)
	watch_signals(d)
	assert_eq(d.dialog_text, CONSENT)
	d.confirmed.emit()
	assert_signal_emitted_with_parameters(d, "answered", [true])
	d.canceled.emit()
	assert_signal_emitted_with_parameters(d, "answered", [false])


func test_consent_dialog_names_the_provider() -> void:
	var d := TutorConsentDialog.new()
	add_child_autofree(d)
	assert_eq(d.title, "Invio del progetto ad Anthropic")
	d.set_provider("deepseek")
	assert_eq(d.title, "Invio del progetto a DeepSeek")
	assert_eq(d.dialog_text, CONSENT.replace("ad Anthropic", "a DeepSeek"))
	d.set_provider("anthropic")
	assert_eq(d.dialog_text, CONSENT)


# --- Round 1 review ---


func test_enter_in_request_field_while_busy_does_nothing() -> void:
	dock.request_field.text = "personaggio"
	dock.set_busy(true)
	dock.request_field.text_submitted.emit("personaggio")
	_press("create")
	assert_signal_not_emitted(dock, "create_requested")
	dock.set_busy(false)
	dock.request_field.text_submitted.emit("personaggio")
	assert_signal_emitted_with_parameters(dock, "create_requested", ["personaggio", "medium"])


func test_step_change_closes_stale_different_dialog() -> void:
	dock.show_step(_step("action"))
	_press("different")
	dock.show_step(_step("code"))
	assert_false(dock.different_dialog.visible)
	dock.different_dialog.confirmed.emit()
	assert_signal_not_emitted(dock, "different_requested")


func test_outline_change_closes_stale_solution_confirmation() -> void:
	dock.show_step(_step("code"))
	_press("solution")
	dock.show_outline(_state(["done", "pending"], 1))
	assert_false(dock.solution_dialog.visible)
	dock.solution_dialog.confirmed.emit()
	assert_signal_not_emitted(dock, "solution_requested")


func test_undetailed_step_while_busy_says_preparing_without_retry() -> void:
	dock.set_busy(true)
	dock.show_outline(_state(["done", "pending"], 1))
	assert_eq(dock.explanation.text, "Preparo il passo…")
	assert_false(dock.get_button("detail_retry").is_visible_in_tree())
	dock.set_busy(false)
	assert_eq(dock.explanation.text, "Questo passo non è ancora pronto.")
	assert_true(dock.get_button("detail_retry").is_visible_in_tree())


func test_hidden_highlight_line_and_show_again() -> void:
	dock.show_step(_step("action"))
	dock.show_highlight_hidden()
	assert_true(dock.card.where_box.is_visible_in_tree())
	assert_eq(dock.card.where_reason.text, HIDDEN)
	assert_eq(_where_items(), ["• Clicca +"])
	assert_false(dock.highlight_switch.button_pressed)
	dock.highlight_switch.button_pressed = true
	assert_signal_emitted(dock, "show_highlight_requested")
	assert_false(dock.card.where_box.is_visible_in_tree())


func test_highlight_switch_starts_on_and_turns_off_with_signal() -> void:
	assert_true(dock.highlight_switch.toggle_mode)
	assert_true(dock.highlight_switch.disabled, "nothing to highlight yet")
	dock.show_step(_step("action"))
	assert_false(dock.highlight_switch.disabled)
	assert_true(dock.highlight_switch.button_pressed, "a new step starts highlighted")
	assert_eq(dock.highlight_switch.tooltip_text, "Nascondi evidenziazione")
	dock.highlight_switch.button_pressed = false
	assert_signal_emitted(dock, "hide_highlight_requested")
	assert_signal_not_emitted(dock, "show_highlight_requested")
	assert_eq(dock.highlight_switch.tooltip_text, "Mostra evidenziazione")


func test_highlight_switch_follows_reality_without_emitting() -> void:
	dock.show_step(_step("action"))
	dock.show_highlight_hidden("Clicca +")
	assert_false(dock.highlight_switch.button_pressed, "Esc turns it off")
	assert_false(dock.highlight_switch.disabled)
	assert_eq(dock.highlight_switch.tooltip_text, "Mostra evidenziazione")
	assert_signal_not_emitted(dock, "hide_highlight_requested")
	assert_signal_not_emitted(dock, "show_highlight_requested")
	dock.show_step(_step("action"))
	assert_true(dock.highlight_switch.button_pressed, "new step: on again")
	assert_signal_not_emitted(dock, "show_highlight_requested")


func test_highlight_switch_disabled_without_highlights_or_when_finished() -> void:
	dock.show_step(_step("action", []))
	assert_true(dock.highlight_switch.disabled)
	assert_false(dock.highlight_switch.button_pressed)
	dock.show_highlight_hidden()
	assert_true(dock.highlight_switch.disabled)
	dock.show_step(_step("action"))
	assert_false(dock.highlight_switch.disabled)
	dock.show_finished()
	assert_true(dock.highlight_switch.disabled)
	assert_false(dock.highlight_switch.button_pressed)


func test_create_section_is_formatted_like_ask_box() -> void:
	var create_row: Node = dock.request_field.get_parent()
	var ask_box := TutorAskBox.new(dock.palette)
	add_child_autofree(ask_box)
	assert_true(create_row is HBoxContainer, "field and button side by side (the chat has its own frame)")
	assert_true(create_row.is_ancestor_of(dock.get_button("create")))
	assert_ne(dock.request_field.size_flags_horizontal & Control.SIZE_EXPAND, 0)
	assert_eq(dock.create_heading.get_theme_font_size("font_size"), ask_box.heading.get_theme_font_size("font_size"))
	assert_eq(dock.create_heading.get_theme_color("font_color"), ask_box.heading.get_theme_color("font_color"))
	assert_eq(dock.create_heading.get_parent().get_child(0), dock.create_heading)


func test_hidden_by_escape_keeps_the_highlight_text_and_offers_show_again() -> void:
	dock.show_step(_step("action"))
	dock.show_highlight_hidden("Clicca +")
	assert_eq(dock.card.where_reason.text, HIDDEN, "not 'non disponibile'")
	assert_eq(_where_items(), ["• Clicca +"], "the text is not listed twice")
	assert_false(dock.highlight_switch.button_pressed)


# --- I1: il pannello non impone la sua altezza all'editor ---

func _holder_dock() -> TutorDock:
	var holder := PanelContainer.new()
	holder.size = Vector2(300, 400)
	add_child_autofree(holder)
	var d := TutorDock.new()
	holder.add_child(d)
	return d


func _long_state(n: int) -> TutorialState:
	var steps := []
	for i in n:
		steps.append({"id": "s%d" % i, "title": "Aggiungi un nodo CharacterBody2D come radice della scena del giocatore", "learn": "x"})
	return TutorialState.from_outline("req", {"title": "Un personaggio 2D che si muove con le frecce", "steps": steps})


func test_minimum_height_stays_small_with_a_long_outline() -> void:
	var d := _holder_dock()
	d.show_outline(_long_state(10))
	await get_tree().process_frame
	await get_tree().process_frame
	assert_lt(d.get_combined_minimum_size().y, 250.0)


func test_minimum_height_stays_small_with_code_step_hint_and_solution() -> void:
	var d := _holder_dock()
	var st := _long_state(10)
	d.show_outline(st)
	var step := _step("code")
	step.detail.explanation = "In questo passo scrivi il codice che muove il personaggio. ".repeat(8)
	d.show_step(step)
	d.show_hint(2, "Pensa a tre momenti diversi. ".repeat(6))
	d.show_solution({"files": [{"path": "res://player.gd", "action": "modify", "content": "extends CharacterBody2D\n", "why": "w"}], "notes": "n"})
	d.show_error("Non riesco a contattare il modello. Controlla la connessione e riprova.")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_lt(d.get_combined_minimum_size().y, 250.0)
	d.get_button("outline_toggle").pressed.emit()
	d.show_feedback("Non va ancora.")
	d.show_highlight_hidden("Clicca +")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_lt(d.get_combined_minimum_size().y, 250.0, "unfolded outline and every section still scroll")
	assert_true(d.solution_view.is_visible_in_tree())
	assert_true(d.get_button("verify").is_visible_in_tree())


# --- I7: Salta passo anche quando il dettaglio non è arrivato ---

func test_undetailed_step_offers_skip_when_idle() -> void:
	var step := _step("action")
	step["detail"] = {}
	dock.show_step(step)
	assert_true(dock.get_button("skip").is_visible_in_tree())
	_press("skip")
	assert_signal_emitted(dock, "skip_requested")
	dock.set_busy(true)
	assert_false(dock.get_button("skip").is_visible_in_tree(), "not while the detail is being prepared")
	dock.set_busy(false)
	assert_true(dock.get_button("skip").is_visible_in_tree())


func test_detail_without_kind_counts_as_undetailed() -> void:
	var step := _step("action")
	step["detail"] = {"explanation": "rovinato"}
	dock.show_step(step)
	assert_true(dock.get_button("detail_retry").is_visible_in_tree())


# --- I8: il consenso si vede e si revoca dalle Impostazioni ---

func test_settings_dialog_shows_and_revokes_consent() -> void:
	var d := TutorSettingsDialog.new()
	add_child_autofree(d)
	watch_signals(d)
	d.open_with({"api_key": "k", "model": TutorSettings.MODELS[0], "level": "beginner", "consent": true})
	assert_true(d.consent_check.button_pressed)
	d.consent_check.button_pressed = false
	d.confirmed.emit()
	assert_eq(_saved_providers(d).anthropic.consent, false)
	d.open_with({"api_key": "k", "model": TutorSettings.MODELS[0], "level": "beginner", "consent": false})
	assert_false(d.consent_check.button_pressed)


# --- Cache delle risposte nelle Impostazioni ---

func test_settings_dialog_shows_cache_count_and_asks_to_clear_it() -> void:
	var d := TutorSettingsDialog.new()
	add_child_autofree(d)
	watch_signals(d)
	d.open_with({"api_key": "k", "model": TutorSettings.MODELS[0], "level": "beginner", "consent": true, "cache_size": 12})
	assert_eq(d.cache_label.text, "Risposte salvate in cache: 12")
	assert_eq(d.clear_cache_button.text, "Svuota la cache")
	assert_false(d.clear_cache_button.disabled)
	d.clear_cache_button.pressed.emit()
	assert_signal_emit_count(d, "clear_cache_requested", 1)
	assert_signal_emit_count(d, "saved", 0)
	d.set_cache_count(0)
	assert_eq(d.cache_label.text, "Risposte salvate in cache: 0")
	assert_true(d.clear_cache_button.disabled)
	d.open_with({"api_key": "k"})
	assert_eq(d.cache_label.text, "Risposte salvate in cache: 0")


# --- Rigenera con un commento (scheda del passo) ---


func _lines() -> Array:
	return dock.card.instructions.get_children().map(func(l: RichTextLabel) -> String: return l.get_parsed_text())


func test_regenerate_icon_sits_beside_the_why_heading() -> void:
	dock.show_step(_step("action"))
	var icon := dock.get_button("reword")
	assert_true(icon.is_visible_in_tree())
	assert_eq(icon.get_parent(), dock.card.why_heading.get_parent(), "same row as Perché")
	assert_eq(icon.tooltip_text, "Rigenera con un commento")
	assert_true(icon.icon != null or icon.text == "Rigenera", "icon in the editor, short text outside")
	assert_false(dock.card.reword_field.is_visible_in_tree(), "the field is hidden until asked")


func test_no_regenerate_icon_without_a_detailed_step() -> void:
	assert_false(dock.get_button("reword").is_visible_in_tree())
	var step := _step("action")
	step["detail"] = {}
	dock.show_step(step)
	assert_false(dock.get_button("reword").is_visible_in_tree())


func test_icon_reveals_and_hides_the_comment_field() -> void:
	dock.show_step(_step("action"))
	_press("reword")
	assert_true(dock.card.reword_field.is_visible_in_tree())
	assert_eq(dock.card.reword_field.placeholder_text, "Cosa non ti è chiaro? (facoltativo)")
	assert_eq(dock.card.reword_field.max_length, 300)
	assert_true(dock.get_button("reword_send").is_visible_in_tree())
	assert_eq(dock.get_button("reword_send").text, "Rigenera")
	_press("reword")
	assert_false(dock.card.reword_field.is_visible_in_tree())


func test_regenerate_and_enter_emit_the_trimmed_comment() -> void:
	dock.show_step(_step("code"))
	_press("reword")
	dock.card.reword_field.text = "  non capisco il Timer  "
	_press("reword_send")
	assert_signal_emitted_with_parameters(dock, "rephrase_requested", ["non capisco il Timer"])
	dock.card.reword_field.text = ""
	dock.card.reword_field.text_submitted.emit("")
	assert_signal_emit_count(dock, "rephrase_requested", 2)
	assert_eq(get_signal_parameters(dock, "rephrase_requested", 1), [""])


func test_regenerate_buttons_disabled_while_busy_and_enter_ignored() -> void:
	dock.show_step(_step("action"))
	_press("reword")
	dock.set_busy(true)
	assert_true(dock.get_button("reword").disabled)
	assert_true(dock.get_button("reword_send").disabled)
	dock.card.reword_field.text_submitted.emit("x")
	assert_signal_not_emitted(dock, "rephrase_requested")


func test_reworded_step_updates_only_the_wording() -> void:
	var step := _step("code")
	dock.show_step(step)
	dock.show_feedback("manca il movimento", false)
	dock.show_hint(2, "struttura")
	dock.show_highlight_hidden()
	_press("reword")
	dock.card.reword_field.text = "più semplice"
	_press("reword_send")
	dock.set_busy(true)
	assert_true(dock.card.feedback_box.is_visible_in_tree(), "the feedback stays while rewording")
	var reworded := step.duplicate(true)
	reworded.detail.explanation = "Detto meglio."
	reworded.detail.instructions = ["Una sola azione."]
	dock.show_wording(reworded)
	dock.set_busy(false)
	assert_eq(dock.explanation.text, "Detto meglio.")
	assert_eq(_lines(), ["1. Una sola azione."])
	assert_true(dock.card.feedback_box.is_visible_in_tree())
	assert_string_contains(dock.card.feedback_label.text, "manca il movimento")
	assert_eq(dock.hint_label.get_parsed_text(), "Suggerimento 2 di 3: struttura")
	assert_eq(dock.card.where_reason.text, HIDDEN)
	assert_false(dock.highlight_switch.button_pressed)
	assert_true(dock.card.code_info.is_visible_in_tree())
	assert_eq(_visible_step_buttons(), ["verify", "different", "skip", "hint", "solution"])
	assert_false(dock.card.reword_field.is_visible_in_tree(), "done: the field closes")
	assert_eq(dock.card.reword_field.text, "")


func test_failed_rewording_keeps_text_and_field_and_offers_retry() -> void:
	dock.show_step(_step("action"))
	_press("reword")
	dock.card.reword_field.text = "più semplice"
	_press("reword_send")
	dock.set_busy(true)
	dock.show_error("Il modello è momentaneamente sovraccarico. Riprova tra poco.")
	dock.set_busy(false)
	assert_eq(dock.explanation.text, "Crea un nodo CharacterBody2D.")
	assert_true(dock.card.reword_field.is_visible_in_tree())
	assert_eq(dock.card.reword_field.text, "più semplice")
	assert_true(dock.get_button("retry").is_visible_in_tree())


func test_other_requests_still_clear_the_feedback_when_busy() -> void:
	dock.show_step(_step("code"))
	dock.show_feedback("manca X", false)
	_press("reword")
	_press("reword_send")
	dock.set_busy(true)
	dock.set_busy(false)
	dock.set_busy(true)
	assert_false(dock.card.feedback_box.is_visible_in_tree(), "only the rephrase keeps it")


func test_new_step_closes_the_comment_field() -> void:
	dock.show_step(_step("action"))
	_press("reword")
	dock.card.reword_field.text = "x"
	dock.show_step(_step("observe"))
	assert_false(dock.card.reword_field.is_visible_in_tree())
	assert_eq(dock.card.reword_field.text, "")


# --- Testi da scorrere (ADHD) ---


func test_explanation_lines_bold_and_no_injected_tags() -> void:
	var step := _step("action")
	step.detail.explanation = "Un **nodo** è un pezzo del gioco.\nLa scena [url=x]li tiene[/url] insieme."
	dock.show_step(step)
	assert_true(dock.explanation.bbcode_enabled)
	assert_eq(dock.explanation.text, "Un [b]nodo[/b] è un pezzo del gioco.\nLa scena [lb]url=x]li tiene[lb]/url] insieme.")
	assert_eq(dock.explanation.get_parsed_text(), "Un nodo è un pezzo del gioco.\nLa scena [url=x]li tiene[/url] insieme.")
	assert_true(dock.explanation.has_theme_font_override("bold_font"))
	assert_true(dock.explanation.has_theme_constant_override("line_separation"))


func test_numbered_actions_have_a_bold_accent_number_and_a_gap() -> void:
	var step := _step("action")
	step.detail.instructions = ["Clicca **+**.", "Premi [b]Create[/b]."]
	dock.show_step(step)
	var rows := dock.card.instructions.get_children()
	assert_eq((rows[0] as RichTextLabel).text, TutorText.numbered(1, "Clicca **+**.", dock.palette.accent))
	assert_eq(_lines(), ["1. Clicca +.", "2. Premi [b]Create[/b]."])
	assert_gt(dock.card.instructions.get_theme_constant("separation"), 0)


func test_section_headings_stand_out_without_relying_on_colour() -> void:
	dock.show_step(_step("code"))
	for h in [dock.card.why_heading, dock.card.todo_heading, dock.card.code_heading, dock.card.where_heading]:
		assert_true(h.has_theme_font_override("font"), h.text + " bold")
		assert_gt(h.get_theme_font_size("font_size"), dock.explanation.get_theme_font_size("normal_font_size"), h.text + " larger")


func test_feedback_and_hint_lead_word_bold_then_bullets() -> void:
	dock.show_step(_step("code"))
	dock.show_feedback("Manca il movimento.\n- Leggi **Input**.\n- Usa [color=red]velocity[/color].", false)
	var t := dock.card.feedback_label.text
	assert_true(t.begins_with("[b]Non ancora:[/b] Manca il movimento.\n[ul]"), t)
	assert_false(t.contains("[color"))
	dock.show_hint(3, "Struttura:\n- a\n- b")
	assert_true(dock.hint_label.bbcode_enabled)
	assert_true(dock.hint_label.text.begins_with("[b]Suggerimento 3 di 3:[/b] Struttura:\n[ul]a\nb[/ul]"))


func test_solution_explanation_is_formatted_but_code_is_not() -> void:
	dock.show_step(_step("code"))
	dock.show_solution({"files": [{"path": "res://p.gd", "action": "create", "content": "var a = [1, 2] # **non bold**",
		"why": "Muove il **personaggio**."}], "notes": "Prima salva.\n- poi avvia"})
	var t := dock.solution_view.text
	assert_string_contains(t, "Muove il [b]personaggio[/b].")
	assert_string_contains(t, "[code]var a = [lb]1, 2] # **non bold**[/code]")
	assert_string_contains(t, "[ul]poi avvia[/ul]")


func test_old_saved_step_with_a_long_paragraph_still_renders() -> void:
	var step := _step("action")
	step.detail.erase("instructions")
	step.detail.explanation = "Apri il menu Scene, scegli Save Scene e premi Save. Poi controlla che il file compaia nel FileSystem [res://]."
	dock.show_step(step)
	assert_eq(dock.explanation.get_parsed_text(), step.detail.explanation)
	assert_eq(dock.card.why_heading.text, "Spiegazione")


# --- Evidenziazione di un riferimento di «Chiedi al tutor» ---


func test_link_highlight_turns_the_switch_on_even_without_a_tutorial() -> void:
	dock.show_link_highlight()
	assert_true(dock.highlight_switch.button_pressed)
	assert_false(dock.highlight_switch.disabled, "the switch can take it away")
	assert_signal_not_emitted(dock, "show_highlight_requested")
	dock.highlight_switch.button_pressed = false
	assert_signal_emitted(dock, "hide_highlight_requested")
	dock.end_link_highlight(false)
	assert_true(dock.highlight_switch.disabled, "no step to highlight: off again")
	assert_false(dock.highlight_switch.button_pressed)


func test_link_over_a_running_step_and_back() -> void:
	dock.show_step(_step("action"))
	dock.show_link_highlight()
	assert_true(dock.highlight_switch.button_pressed)
	dock.end_link_highlight(true)
	assert_true(dock.highlight_switch.button_pressed)
	assert_false(dock.card.where_box.visible)
	assert_signal_not_emitted(dock, "show_highlight_requested")
	assert_signal_not_emitted(dock, "hide_highlight_requested")


func test_link_ending_puts_the_hidden_line_and_the_switch_back() -> void:
	dock.show_step(_step("action"))
	dock.show_highlight_hidden("Clicca +")
	dock.show_link_highlight()
	assert_true(dock.highlight_switch.button_pressed)
	assert_false(dock.card.where_box.visible, "the hidden line no longer holds")
	dock.end_link_highlight(false)
	assert_false(dock.highlight_switch.button_pressed)
	assert_false(dock.highlight_switch.disabled)
	assert_true(dock.card.where_box.visible)
	assert_eq(dock.card.where_reason.text, HIDDEN)


func test_link_ending_on_a_step_without_highlights_puts_the_text_only_line_back() -> void:
	dock.show_step(_step("action", []))
	var reason := dock.card.where_reason.text
	dock.show_link_highlight()
	dock.show_link_highlight()
	dock.end_link_highlight(false)
	assert_true(dock.card.where_box.visible)
	assert_eq(dock.card.where_reason.text, reason)
	assert_ne(reason, HIDDEN)
	assert_false(dock.highlight_switch.button_pressed)
	assert_true(dock.highlight_switch.disabled)


func test_link_ending_after_the_step_highlights_were_all_clicked_keeps_the_switch_as_it_was() -> void:
	dock.show_step(_step("action"))
	dock.show_link_highlight()
	dock.end_link_highlight(false)
	assert_true(dock.highlight_switch.button_pressed, "as before the link")
	assert_false(dock.card.where_box.visible)


# --- Finestre figlie sopra la finestra di «Chiedi al tutor» ---


func test_settings_and_consent_open_above_the_focused_window() -> void:
	for d in [TutorSettingsDialog.new(), TutorConsentDialog.new()]:
		assert_true(d.transient, d.get_class())
		assert_true(d.transient_to_focused, "opened from the ask window, it goes above it")
		d.free()


# --- Effort, attesa e annullamento ---


func after_each() -> void:
	TutorEffortPicker._last = "medium"


func test_create_carries_the_chosen_effort() -> void:
	dock.effort_picker.select(0)
	dock.effort_picker.item_selected.emit(0)
	dock.request_field.text = "un tutorial"
	_press("create")
	assert_signal_emitted_with_parameters(dock, "create_requested", ["un tutorial", "low"])


func test_waiting_row_shows_seconds_and_cancel() -> void:
	dock.set_busy(true)
	assert_true(dock.wait_row.cancel_button.is_visible_in_tree())
	dock.wait_row._tick()
	assert_eq(dock.busy_label.text, "Attendi la risposta… 1 s")
	dock.wait_row.cancel_button.pressed.emit()
	assert_signal_emitted(dock, "cancel_requested")


func test_show_cancelled_with_retry_shows_a_plain_message_and_retry() -> void:
	dock.show_cancelled(true)
	assert_eq(dock.message_label.text, "Richiesta annullata.")
	assert_true(dock.message_label.is_visible_in_tree())
	assert_false(dock.error_label.visible)
	assert_true(dock.get_button("retry").is_visible_in_tree())


func test_show_cancelled_without_retry_shows_nothing_and_keeps_an_error() -> void:
	dock.show_error("Qualcosa è andato storto")
	dock.show_cancelled(false)
	assert_false(dock.message_label.visible)
	assert_eq(dock.error_label.text, "Qualcosa è andato storto")
	assert_true(dock.error_label.is_visible_in_tree())


func test_a_cancelled_creation_keeps_the_request_text() -> void:
	dock.request_field.text = "un tutorial"
	_press("create")
	dock.set_busy(true)
	dock.set_busy(false)
	dock.show_cancelled(false)
	assert_eq(dock.request_field.text, "un tutorial")


func test_effort_header_follows_the_tutorial() -> void:
	assert_false(dock.effort_label.visible)
	dock.show_outline(_state(["pending"], 0))
	dock.show_effort("high")
	assert_eq(dock.effort_label.text, "Effort: Alto")
	assert_true(dock.effort_label.visible)
	dock.show_outline(null)
	assert_false(dock.effort_label.visible)
