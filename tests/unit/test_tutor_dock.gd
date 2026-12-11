extends GutTest

const TEXT_ONLY := "Evidenziazione non disponibile per questo passo: segui il testo."
const VERSION_WARNING := "Plugin provato con Godot 4.5: alcune evidenziazioni potrebbero mancare."
const SOLUTION_CONFIRM := "Vuoi davvero vedere la soluzione? Provare ancora o chiedere un suggerimento ti insegna di più."
const CONSENT := "Per generare i tutorial, il contenuto di questo progetto (scene, script, impostazioni) viene inviato ad Anthropic tramite la tua API key. Vuoi continuare?\n\nLa scelta vale per tutti i progetti aperti con questo editor; puoi revocarla in Impostazioni."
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
	assert_signal_emitted_with_parameters(dock, "create_requested", ["un personaggio 2D che muovo con le frecce"])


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
	assert_signal_emitted_with_parameters(dock, "create_requested", ["altro"])


func test_create_after_finished_needs_no_confirmation() -> void:
	dock.show_outline(_state(["done", "done"], 2))
	dock.show_finished()
	dock.request_field.text = "altro"
	_press("create")
	assert_signal_emitted_with_parameters(dock, "create_requested", ["altro"])


# --- Outline ---


func test_outline_shows_every_status_mark() -> void:
	dock.show_outline(_state(["done", "done_differently", "skipped", "seen", "pending", "pending"], 4))
	var text: String = dock.outline_label.text
	assert_string_contains(text, "Personaggio 2D")
	assert_string_contains(text, "✓ Passo 0")
	assert_string_contains(text, "≠ Passo 1")
	assert_string_contains(text, "↷ Passo 2")
	assert_string_contains(text, "👁 Passo 3")
	assert_string_contains(text, "• Passo 4")
	assert_false(text.contains("• Passo 5"))
	assert_string_contains(text, "Passo 5")


func test_outline_null_returns_to_empty_state() -> void:
	dock.show_outline(_state(["pending", "pending"], 0))
	dock.show_step(_step("action"))
	dock.show_outline(null)
	assert_eq(dock.outline_label.text, "")
	assert_false(dock.outline_label.is_visible_in_tree())
	assert_eq(_visible_step_buttons(), [])
	assert_false(dock.explanation.is_visible_in_tree())
	dock.request_field.text = "nuovo"
	_press("create")
	assert_signal_emitted_with_parameters(dock, "create_requested", ["nuovo"])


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
	assert_true(dock.busy_label.is_visible_in_tree())
	for id in ["verify", "different", "skip", "hint", "solution", "create", "retry", "detail_retry"]:
		assert_true(dock.get_button(id).disabled, id + " disabled while busy")
	dock.set_busy(false)
	assert_false(dock.busy_label.is_visible_in_tree())
	for id in ["verify", "different", "skip", "hint", "solution", "create"]:
		assert_false(dock.get_button(id).disabled, id + " enabled when idle")


# --- Text only ---


func test_text_only_line_for_step_without_highlights() -> void:
	dock.show_step(_step("action", []))
	assert_true(dock.text_only_label.is_visible_in_tree())
	assert_string_contains(dock.text_only_label.text, TEXT_ONLY)


func test_text_only_line_appears_on_signal() -> void:
	dock.show_step(_step("action"))
	assert_false(dock.text_only_label.is_visible_in_tree())
	dock.show_text_only()
	assert_true(dock.text_only_label.is_visible_in_tree())
	assert_string_contains(dock.text_only_label.text, TEXT_ONLY)
	dock.show_step(_step("action"))
	assert_false(dock.text_only_label.is_visible_in_tree())


func test_text_only_keeps_highlight_text() -> void:
	dock.show_step(_step("action"))
	dock.show_text_only("Clicca + per aggiungere un nodo.")
	assert_string_contains(dock.text_only_label.text, "Clicca + per aggiungere un nodo.")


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
	assert_false(view.bbcode_enabled)
	assert_false(view.selection_enabled)
	assert_false(view.context_menu_enabled)
	for s in ["res://player.gd", "muove il personaggio", "res://main.tscn", "collega lo script", "Salva la scena."]:
		assert_string_contains(view.text, s)


func test_new_step_hides_previous_hint_and_solution() -> void:
	dock.show_step(_step("code"))
	dock.show_hint(1, "indizio")
	dock.show_solution({"files": [], "notes": "n"})
	dock.show_step(_step("action"))
	assert_false(dock.hint_label.is_visible_in_tree())
	assert_false(dock.solution_view.is_visible_in_tree())


# --- Messages and errors ---


func test_feedback_and_notice_are_shown() -> void:
	dock.show_feedback("Manca il nodo Player.")
	assert_true(dock.message_label.is_visible_in_tree())
	assert_string_contains(dock.message_label.text, "Manca il nodo Player.")
	dock.show_notice("Avviso.")
	assert_string_contains(dock.message_label.text, "Avviso.")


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
	_press("hide_highlight")
	assert_signal_emitted(dock, "settings_requested")
	assert_signal_emitted(dock, "hide_highlight_requested")
	assert_eq(dock.explore_switch.text, "Cos'è questo?")
	dock.explore_switch.button_pressed = true
	assert_signal_emitted_with_parameters(dock, "explore_toggled", [true])


func test_set_explore_moves_switch_without_emitting() -> void:
	dock.explore_switch.button_pressed = true
	assert_signal_emit_count(dock, "explore_toggled", 1)
	dock.set_explore(false)
	assert_false(dock.explore_switch.button_pressed)
	assert_signal_emit_count(dock, "explore_toggled", 1)


# --- Settings dialog ---


func test_settings_dialog_masks_key_and_saves_values() -> void:
	var d := TutorSettingsDialog.new()
	add_child_autofree(d)
	watch_signals(d)
	d.open_with({"api_key": "sk-test", "model": TutorSettings.MODELS[1], "level": "programmer", "consent": true})
	assert_true(d.key_field.secret)
	assert_eq(d.key_field.text, "sk-test")
	assert_eq(d.model_option.get_item_text(d.model_option.selected), TutorSettings.MODELS[1])
	assert_eq(d.level_option.get_item_text(d.level_option.selected), "So già programmare")
	d.key_field.text = " sk-new "
	d.level_option.select(0)
	d.confirmed.emit()
	assert_signal_emitted_with_parameters(d, "saved",
		[{"api_key": "sk-new", "model": TutorSettings.MODELS[1], "level": "beginner", "consent": true}])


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


# --- Round 1 review ---


func test_enter_in_request_field_while_busy_does_nothing() -> void:
	dock.request_field.text = "personaggio"
	dock.set_busy(true)
	dock.request_field.text_submitted.emit("personaggio")
	_press("create")
	assert_signal_not_emitted(dock, "create_requested")
	dock.set_busy(false)
	dock.request_field.text_submitted.emit("personaggio")
	assert_signal_emitted_with_parameters(dock, "create_requested", ["personaggio"])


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
	assert_true(dock.text_only_label.is_visible_in_tree())
	assert_string_contains(dock.text_only_label.text, "Hai nascosto l'evidenziazione")
	assert_false(dock.text_only_label.text.contains(TEXT_ONLY))
	assert_true(dock.get_button("show_highlight").is_visible_in_tree())
	_press("show_highlight")
	assert_signal_emitted(dock, "show_highlight_requested")
	assert_false(dock.get_button("show_highlight").is_visible_in_tree())
	assert_false(dock.text_only_label.is_visible_in_tree())


func test_hidden_highlight_without_highlights_offers_no_show_button() -> void:
	dock.show_step(_step("action", []))
	dock.show_highlight_hidden()
	assert_false(dock.get_button("show_highlight").is_visible_in_tree())


func test_new_step_hides_show_highlight_button() -> void:
	dock.show_step(_step("action"))
	dock.show_highlight_hidden()
	dock.show_step(_step("action"))
	assert_false(dock.get_button("show_highlight").is_visible_in_tree())


func test_hidden_by_escape_keeps_the_highlight_text_and_offers_show_again() -> void:
	dock.show_step(_step("action"))
	dock.show_highlight_hidden("Clicca +")
	assert_string_contains(dock.text_only_label.text, "Hai nascosto l'evidenziazione")
	assert_string_contains(dock.text_only_label.text, "Clicca +")
	assert_false(dock.text_only_label.text.contains(TEXT_ONLY), "not 'non disponibile'")
	assert_true(dock.get_button("show_highlight").is_visible_in_tree())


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
	d.show_error("Non riesco a contattare Claude. Controlla la connessione e riprova.")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_lt(d.get_combined_minimum_size().y, 250.0)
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
	assert_eq(get_signal_parameters(d, "saved")[0].consent, false)
	d.open_with({"api_key": "k", "model": TutorSettings.MODELS[0], "level": "beginner", "consent": false})
	assert_false(d.consent_check.button_pressed)
