extends GutTest

const MSG_ASKING := "Sto chiedendo al modello…"
const KNOWN_ID := "scene_dock.add_node_button"


class FakeCatalog:
	var exact := {}
	var panels := {}

	func identify_exact(c: Control) -> String:
		return exact.get(c, "")

	func identify(c: Control) -> String:
		return panels.get(c, "")


## Come TutorAI.explain e regenerate_explanation: risponde dopo un frame, come
## il client HTTP. `overrides` fa da descrizioni rigenerate del catalogo.
class FakeExplainAI:
	var calls: Array = []
	var responses: Array = []
	var regen_calls: Array = []
	var regen_responses: Array = []
	var overrides := {}

	func explain(info: Dictionary, deep: bool, effort := "medium"):
		calls.append({"info": info, "deep": deep, "effort": effort})
		await Engine.get_main_loop().process_frame
		if responses.is_empty():
			return {"ok": false, "data": {}, "error": "no response"}
		return responses.pop_front()

	func regenerate_explanation(info: Dictionary, deep: bool, previous: String, comment: String, effort := "medium"):
		regen_calls.append({"info": info, "deep": deep, "previous": previous, "comment": comment, "effort": effort})
		await Engine.get_main_loop().process_frame
		if regen_responses.is_empty():
			return {"ok": false, "data": {}, "error": "no response"}
		return regen_responses.pop_front()

	func explanation_override(id: String) -> Dictionary:
		return overrides.get(id, {})


## Come TutorFlow.ask: lascia passare o trattiene l'intenzione.
class FakeGate:
	var allow := true
	var held: Array = []

	func ask(intent: Callable, on_refused: Callable) -> void:
		if allow:
			intent.call()
		else:
			held.append([intent, on_refused])


var root: Control
var known: Button
var unknown: Button
var dock: Control
var catalog: FakeCatalog
var ai: FakeExplainAI
var gate: FakeGate
var mode: ExploreMode
var paused := 0
var resumed := 0
var _root_size: Vector2i


func before_all() -> void:
	# In GUT headless la finestra principale è 64x64: serve spazio per i controlli.
	_root_size = get_tree().root.size
	get_tree().root.size = Vector2i(800, 600)


func after_all() -> void:
	get_tree().root.size = _root_size


func before_each() -> void:
	paused = 0
	resumed = 0
	root = Control.new()
	root.size = Vector2(400, 300)
	add_child_autofree(root)
	known = _button(Vector2(10, 10), "+")
	unknown = _button(Vector2(100, 10), "Ciao")
	unknown.tooltip_text = "Un pulsante"
	dock = Control.new()
	dock.position = Vector2(300, 0)
	dock.size = Vector2(100, 300)
	root.add_child(dock)
	catalog = FakeCatalog.new()
	catalog.exact[known] = KNOWN_ID
	catalog.panels[known] = KNOWN_ID
	ai = FakeExplainAI.new()
	gate = FakeGate.new()
	mode = ExploreMode.new()
	mode.search_root = root
	add_child_autofree(mode)
	watch_signals(mode)
	var keep: Array[Control] = [dock]
	mode.setup(catalog, ai, null, keep, gate.ask, func() -> void: paused += 1, func() -> void: resumed += 1)


func _button(pos: Vector2, text: String) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(40, 20)
	b.text = text
	root.add_child(b)
	return b


func _click(c: Control) -> void:
	mode.click_at(c.get_global_rect().get_center())


func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


# --- Brief ---


func test_find_control_at_returns_deepest_visible():
	var root := Control.new(); root.size = Vector2(200, 200); add_child_autofree(root)
	var panel := Control.new(); panel.position = Vector2(10, 10); panel.size = Vector2(100, 100); root.add_child(panel)
	var btn := Button.new(); btn.position = Vector2(5, 5); btn.size = Vector2(20, 20); panel.add_child(btn)
	var hidden := Button.new(); hidden.size = Vector2(200, 200); hidden.visible = false; root.add_child(hidden)
	assert_eq(ExploreMode.find_control_at(root, Vector2(20, 20)), btn)
	assert_eq(ExploreMode.find_control_at(root, Vector2(90, 90)), panel)
	assert_eq(ExploreMode.find_control_at(root, Vector2(150, 150)), root)
	assert_null(ExploreMode.find_control_at(root, Vector2(500, 500)))


func test_the_ask_window_is_never_a_target():
	var root := Control.new(); root.size = Vector2(400, 400); add_child_autofree(root)
	var win := TutorAskWindow.new()
	root.add_child(win)
	win.position = Vector2i(0, 0)
	win.open()
	assert_true(win.visible)
	assert_eq(ExploreMode.find_control_at(root, Vector2(win.ask_box.field.get_global_rect().get_center())), root,
		"a click over the window is not a click on one of its controls")


func test_describe_control_collects_class_text_tooltip_ancestors():
	var box := VBoxContainer.new(); add_child_autofree(box)
	var b := Button.new(); b.text = "Play"; b.tooltip_text = "Run the project"; box.add_child(b)
	var d := ExploreMode.describe_control(b)
	assert_eq(d["class"], "Button"); assert_eq(d.text, "Play"); assert_eq(d.tooltip, "Run the project")
	assert_eq(d.ancestors[0], "VBoxContainer")


# --- find_control_at / describe_control ---


func test_find_control_at_skips_excluded_subtrees() -> void:
	var cover := Control.new()
	cover.size = Vector2(400, 300)
	root.add_child(cover)
	var p := known.get_global_rect().get_center()
	assert_eq(ExploreMode.find_control_at(root, p, [cover]), known)


func test_find_control_at_skips_mouse_ignore_and_clipped_children() -> void:
	var label := Label.new()  # MOUSE_FILTER_IGNORE di default
	label.size = Vector2(40, 20)
	known.add_child(label)
	var p := known.get_global_rect().get_center()
	assert_eq(ExploreMode.find_control_at(root, p), known)
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = Vector2(0, 200)
	clip.size = Vector2(50, 50)
	root.add_child(clip)
	var outside := Button.new()
	outside.position = Vector2(200, 0)  # fuori dal ritaglio
	outside.size = Vector2(40, 40)
	clip.add_child(outside)
	assert_eq(ExploreMode.find_control_at(root, outside.get_global_rect().get_center()), root)


func test_describe_control_never_sends_text_field_content() -> void:
	var line := LineEdit.new()
	line.text = "sk-segreto"
	var text := TextEdit.new()
	text.text = "password"
	var code := CodeEdit.new()
	code.text = "func _ready(): pass"
	for c in [line, text, code]:
		root.add_child(c)
		assert_eq(ExploreMode.describe_control(c).text, "", c.get_class())


func test_describe_control_truncates_text_and_handles_controls_without_text() -> void:
	known.text = "x".repeat(500)
	assert_eq(ExploreMode.describe_control(known).text.length(), 200)
	var plain := Control.new()
	root.add_child(plain)
	var d := ExploreMode.describe_control(plain)
	assert_eq(d.text, "")
	assert_lt(d.ancestors.size(), 7)


# --- Attivazione ---


func test_activation_pauses_highlights_and_adds_help_interceptor() -> void:
	mode.active = true
	assert_eq(paused, 1)
	var i := mode.get_interceptor()
	assert_not_null(i)
	assert_eq(i.mouse_default_cursor_shape, Control.CURSOR_HELP)
	assert_eq(i.get_parent(), root.get_window())


func test_deactivation_frees_interceptor_hides_bubble_and_resumes() -> void:
	mode.active = true
	_click(known)
	var i := mode.get_interceptor()
	mode.active = false
	assert_false(is_instance_valid(i))
	assert_false(mode.is_bubble_visible())
	assert_eq(resumed, 1)
	assert_signal_emitted(mode, "deactivated")


func test_exit_tree_frees_interceptor_without_resuming() -> void:
	mode.active = true
	var i := mode.get_interceptor()
	remove_child(mode)
	assert_false(is_instance_valid(i))
	assert_eq(resumed, 0)
	assert_signal_not_emitted(mode, "deactivated")
	add_child(mode)


func test_escape_deactivates() -> void:
	mode.active = true
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	mode.get_interceptor()._input(ev)
	await _frames(1)
	assert_false(mode.active)
	assert_signal_emitted(mode, "deactivated")


func test_interceptor_lets_keep_controls_and_wheel_through() -> void:
	mode.active = true
	var i := mode.get_interceptor()
	var to_local := i.get_global_transform().affine_inverse()
	assert_true(i._has_point(to_local * known.get_global_rect().get_center()))
	assert_false(i._has_point(to_local * dock.get_global_rect().get_center()))
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	i._input(wheel)
	assert_false(i._has_point(to_local * known.get_global_rect().get_center()))
	i._input(InputEventMouseMotion.new())
	assert_true(i._has_point(to_local * known.get_global_rect().get_center()))


func test_left_click_on_interceptor_explains_right_click_is_ignored() -> void:
	mode.active = true
	var i := mode.get_interceptor()
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	right.position = i.get_global_transform().affine_inverse() * known.get_global_rect().get_center()
	i._gui_input(right)
	assert_false(mode.is_bubble_visible())
	var left := right.duplicate() as InputEventMouseButton
	left.button_index = MOUSE_BUTTON_LEFT
	i._gui_input(left)
	assert_true(mode.is_bubble_visible())
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc)


# --- Spiegazioni ---


func test_known_control_shows_catalog_description_without_ai() -> void:
	mode.active = true
	_click(known)
	assert_true(mode.is_bubble_visible())
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc)
	await _frames()
	assert_eq(ai.calls.size(), 0)


func test_unknown_control_asks_ai_with_description() -> void:
	ai.responses = [{"ok": true, "data": {"text": "Un pulsante di prova."}, "error": ""}]
	mode.active = true
	_click(unknown)
	assert_eq(mode.get_bubble_text(), MSG_ASKING)
	assert_eq(ai.calls.size(), 1)
	assert_eq(ai.calls[0].info, ExploreMode.describe_control(unknown))
	assert_false(ai.calls[0].deep)
	assert_eq(ai.calls[0].effort, "low")
	await _frames()
	assert_eq(mode.get_bubble_text(), "Un pulsante di prova.")


func test_ai_error_is_shown_in_the_bubble() -> void:
	ai.responses = [{"ok": false, "data": {}, "error": "Non riesco a contattare il modello. Controlla la connessione e riprova."}]
	mode.active = true
	_click(unknown)
	await _frames()
	assert_eq(mode.get_bubble_text(), "Non riesco a contattare il modello. Controlla la connessione e riprova.")


func test_deeper_asks_ai_deep_with_id_when_known() -> void:
	ai.responses = [{"ok": true, "data": {"text": "Più a fondo."}, "error": ""}]
	mode.active = true
	_click(known)
	mode.get_deep_button().pressed.emit()
	assert_eq(ai.calls.size(), 1)
	assert_true(ai.calls[0].deep)
	assert_eq(ai.calls[0].effort, "high")
	assert_eq(ai.calls[0].info.get("id"), KNOWN_ID)
	assert_eq(ai.calls[0].info["class"], "Button")
	await _frames()
	assert_eq(mode.get_bubble_text(), "Più a fondo.")
	assert_false(mode.get_deep_button().visible)


func test_stale_answer_is_ignored_after_new_click() -> void:
	ai.responses = [{"ok": true, "data": {"text": "Vecchia risposta."}, "error": ""}]
	mode.active = true
	_click(unknown)
	_click(known)
	await _frames()
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc)


func test_stale_answer_is_ignored_after_close() -> void:
	ai.responses = [{"ok": true, "data": {"text": "Vecchia risposta."}, "error": ""}]
	mode.active = true
	_click(unknown)
	mode.close_bubble()
	await _frames()
	assert_false(mode.is_bubble_visible())
	assert_ne(mode.get_bubble_text(), "Vecchia risposta.")


func test_refused_gate_sends_nothing_and_says_so() -> void:
	gate.allow = false
	mode.active = true
	_click(unknown)
	assert_eq(gate.held.size(), 1)
	gate.held[0][1].call("Non è stato inviato nulla: senza il tuo consenso il tutor non può chiamare il modello.")
	assert_eq(mode.get_bubble_text(), "Non è stato inviato nulla: senza il tuo consenso il tutor non può chiamare il modello.")
	assert_eq(ai.calls.size(), 0)


func test_intent_released_after_mode_off_sends_nothing() -> void:
	gate.allow = false
	mode.active = true
	_click(unknown)
	mode.active = false
	gate.held[0][0].call()
	await _frames()
	assert_eq(ai.calls.size(), 0)


func test_control_inside_catalogued_panel_asks_ai_with_panel() -> void:
	ai.responses = [{"ok": true, "data": {"text": "Il campo filtro."}, "error": ""}]
	catalog.panels[unknown] = "scene_dock"
	mode.active = true
	_click(unknown)
	assert_eq(ai.calls.size(), 1)
	var expected := ExploreMode.describe_control(unknown)
	expected["panel"] = {"id": "scene_dock", "desc": TutorIds.TARGETS["scene_dock"].desc}
	assert_eq(ai.calls[0].info, expected)
	await _frames()
	assert_eq(mode.get_bubble_text(), "Il campo filtro.")


func test_find_control_at_picks_topmost_not_deepest() -> void:
	var top := Control.new()
	top.size = Vector2(200, 200)
	add_child_autofree(top)
	var under := Control.new()
	under.size = Vector2(100, 100)
	top.add_child(under)
	var deep := Button.new()
	deep.size = Vector2(50, 50)
	under.add_child(deep)
	var cover := Button.new()
	cover.size = Vector2(100, 100)
	top.add_child(cover)
	assert_eq(ExploreMode.find_control_at(top, Vector2(10, 10)), cover)


func test_bubble_width_is_a_maximum_not_fixed() -> void:
	ai.responses = [{"ok": true, "data": {"text": "Ok."}, "error": ""},
		{"ok": true, "data": {"text": "parola ".repeat(80)}, "error": ""}]
	mode.active = true
	_click(unknown)
	await _frames()
	var short_width := mode.get_bubble().size.x
	_click(unknown)
	await _frames()
	var long_width := mode.get_bubble().size.x
	assert_lt(short_width, long_width)
	assert_lt(long_width, ExploreMode.BUBBLE_MAX_WIDTH + 40.0)


func test_deep_error_keeps_button_to_retry() -> void:
	ai.responses = [{"ok": false, "data": {}, "error": "Il modello è momentaneamente sovraccarico. Riprova tra poco."}]
	mode.active = true
	_click(known)
	mode.get_deep_button().pressed.emit()
	await _frames()
	assert_eq(mode.get_bubble_text(), "Il modello è momentaneamente sovraccarico. Riprova tra poco.")
	assert_true(mode.get_deep_button().visible)
	assert_false(mode.get_deep_button().disabled)


func test_malformed_answer_shows_readable_message() -> void:
	ai.responses = ["boh", {"ok": true, "data": {}, "error": ""}]
	mode.active = true
	_click(unknown)
	await _frames()
	assert_eq(mode.get_bubble_text(), ClaudeClient.ERR_UNREADABLE)
	_click(unknown)
	await _frames()
	assert_eq(mode.get_bubble_text(), ClaudeClient.ERR_UNREADABLE)


# --- Percorso vero dell'input (viewport) ---


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _real_click(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = true
	_send(e)
	var up: InputEventMouseButton = e.duplicate()
	up.pressed = false
	_send(up)


func test_real_click_does_not_press_button_while_on_and_does_after() -> void:
	# Lontano dall'angolo in alto a sinistra, dove sta l'interfaccia di GUT.
	var b := Button.new()
	b.position = Vector2(500, 400)
	b.size = Vector2(60, 30)
	root.size = Vector2(800, 600)
	root.add_child(b)
	catalog.exact[b] = KNOWN_ID
	var presses := [0]
	b.pressed.connect(func() -> void: presses[0] += 1)
	var at := b.get_global_rect().get_center()
	mode.active = true
	await _frames(1)
	_real_click(at)
	await _frames(1)
	assert_eq(presses[0], 0, "the click must not reach the button")
	assert_true(mode.is_bubble_visible())
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc)
	mode.active = false
	await _frames(1)
	_real_click(at)
	await _frames(1)
	assert_eq(presses[0], 1, "with the mode off the click presses the button")


func test_set_overlay_replaces_the_tutorial_overlay() -> void:
	var em := ExploreMode.new()
	add_child_autofree(em)
	var first := TutorOverlay.new()
	var second := TutorOverlay.new()
	em.setup(null, null, first, [])
	em.set_overlay(second)
	assert_eq(em._overlay, second)
	first.free()
	second.free()


# --- Rigenera con un commento (fumetto) ---

const MSG_FAIL := "Il modello è momentaneamente sovraccarico. Riprova tra poco."


func _bubble() -> ExploreBubble:
	return mode.get_bubble()


func _ok_text(t: String) -> Dictionary:
	return {"ok": true, "data": {"text": t}, "error": ""}


func test_bubble_shows_the_regenerate_icon_button() -> void:
	mode.active = true
	_click(known)
	var b := _bubble()
	assert_true(b.regen_button.is_visible_in_tree())
	assert_eq(b.regen_button.get_parent(), mode.get_deep_button().get_parent(), "in the button row")
	assert_eq(b.regen_button.tooltip_text, "Rigenera con un commento")
	assert_true(b.regen_button.icon != null or b.regen_button.text == "Rigenera")
	assert_false(b.comment_field.is_visible_in_tree())


func test_no_regenerate_icon_while_nothing_has_been_explained() -> void:
	mode.active = true
	_click(unknown)
	assert_false(_bubble().regen_button.visible, "only the 'asking' line so far")
	await _frames()
	assert_false(_bubble().regen_button.visible, "the explanation failed: nothing to regenerate")


func test_icon_reveals_the_field_and_toggles_it() -> void:
	mode.active = true
	_click(known)
	var b := _bubble()
	b.regen_button.pressed.emit()
	assert_true(b.comment_field.is_visible_in_tree())
	assert_true(b.send_button.is_visible_in_tree())
	assert_eq(b.send_button.text, "Rigenera")
	assert_eq(b.comment_field.placeholder_text, "Cosa non ti è chiaro? (facoltativo)")
	assert_eq(b.comment_field.max_length, 300)
	assert_true(b.comment_field.has_focus())
	b.regen_button.pressed.emit()
	assert_false(b.comment_field.is_visible_in_tree())


func test_regenerate_catalog_control_sends_id_description_and_trimmed_comment() -> void:
	ai.regen_responses = [_ok_text("Il + detto meglio.")]
	mode.active = true
	_click(known)
	var b := _bubble()
	b.regen_button.pressed.emit()
	b.comment_field.text = "   cos'è un nodo?   "
	b.send_button.pressed.emit()
	assert_eq(ai.regen_calls.size(), 1)
	var call: Dictionary = ai.regen_calls[0]
	assert_eq(call.comment, "cos'è un nodo?")
	assert_eq(call.previous, TutorIds.TARGETS[KNOWN_ID].desc)
	assert_eq(call.info.get("id"), KNOWN_ID)
	assert_eq(call.info["class"], "Button")
	assert_false(call.deep)
	assert_eq(call.effort, "low")
	assert_eq(mode.get_bubble_text(), MSG_ASKING)
	await _frames()
	assert_eq(mode.get_bubble_text(), "Il + detto meglio.")
	assert_false(b.comment_row.visible, "done: the field closes")
	assert_eq(ai.calls.size(), 0)


func test_regenerating_a_deep_explanation_uses_high_effort() -> void:
	ai.responses = [_ok_text("Più a fondo.")]
	ai.regen_responses = [_ok_text("Più a fondo, meglio.")]
	mode.active = true
	_click(known)
	mode.get_deep_button().pressed.emit()
	await _frames()
	var b := _bubble()
	b.regen_button.pressed.emit()
	b.comment_field.text = "non capisco"
	b.send_button.pressed.emit()
	assert_eq(ai.regen_calls.size(), 1)
	assert_true(ai.regen_calls[0].deep)
	assert_eq(ai.regen_calls[0].effort, "high")


func test_enter_in_the_field_regenerates_a_claude_explanation() -> void:
	ai.responses = [_ok_text("Prima spiegazione.")]
	ai.regen_responses = [_ok_text("Seconda spiegazione.")]
	mode.active = true
	_click(unknown)
	await _frames()
	var b := _bubble()
	assert_true(b.regen_button.visible)
	b.regen_button.pressed.emit()
	b.comment_field.text = "x".repeat(400)
	b.comment_field.text_submitted.emit(b.comment_field.text)
	assert_eq(ai.regen_calls.size(), 1)
	assert_eq(ai.regen_calls[0].previous, "Prima spiegazione.")
	assert_eq(ai.regen_calls[0].comment.length(), 300)
	assert_false(ai.regen_calls[0].info.has("id"))
	assert_eq(ai.regen_calls[0].info, ExploreMode.describe_control(unknown))
	await _frames()
	assert_eq(mode.get_bubble_text(), "Seconda spiegazione.")


func test_regenerating_a_deep_explanation_says_so() -> void:
	ai.responses = [_ok_text("Ampia.")]
	ai.regen_responses = [_ok_text("Ampia, meglio.")]
	mode.active = true
	_click(known)
	mode.get_deep_button().pressed.emit()
	await _frames()
	_bubble().regen_button.pressed.emit()
	_bubble().send_button.pressed.emit()
	assert_true(ai.regen_calls[0].deep)
	assert_eq(ai.regen_calls[0].previous, "Ampia.")
	assert_eq(ai.regen_calls[0].info.get("id"), KNOWN_ID)
	assert_eq(ai.regen_calls[0].comment, "")


func test_failed_regeneration_keeps_the_previous_text_and_says_why() -> void:
	ai.regen_responses = [{"ok": false, "data": {}, "error": MSG_FAIL}]
	mode.active = true
	_click(known)
	var b := _bubble()
	b.regen_button.pressed.emit()
	b.comment_field.text = "più semplice"
	b.send_button.pressed.emit()
	await _frames()
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc, "the old explanation is back")
	assert_true(b.status.is_visible_in_tree())
	assert_eq(b.status.text, MSG_FAIL)
	assert_true(b.comment_row.visible, "the comment stays, to try again")
	assert_eq(b.comment_field.text, "più semplice")
	assert_false(b.send_button.disabled)


func test_malformed_regeneration_is_a_readable_error() -> void:
	ai.regen_responses = [_ok_text("   ")]
	mode.active = true
	_click(known)
	_bubble().regen_button.pressed.emit()
	_bubble().send_button.pressed.emit()
	await _frames()
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc)
	assert_eq(_bubble().status.text, ClaudeClient.ERR_UNREADABLE)


func test_stale_regeneration_is_ignored_after_a_new_click() -> void:
	ai.regen_responses = [_ok_text("Vecchia rigenerazione.")]
	mode.active = true
	_click(known)
	_bubble().regen_button.pressed.emit()
	_bubble().send_button.pressed.emit()
	_click(unknown)
	await _frames()
	assert_ne(mode.get_bubble_text(), "Vecchia rigenerazione.")
	assert_false(_bubble().comment_row.visible, "a new control closes the field")
	assert_false(_bubble().status.visible)


func test_regeneration_refused_by_the_gate_keeps_the_text() -> void:
	gate.allow = false
	mode.active = true
	_click(known)
	_bubble().regen_button.pressed.emit()
	_bubble().send_button.pressed.emit()
	assert_eq(gate.held.size(), 1)
	gate.held[0][1].call("Non è stato inviato nulla: senza il tuo consenso il tutor non può chiamare il modello.")
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc)
	assert_eq(_bubble().status.text, "Non è stato inviato nulla: senza il tuo consenso il tutor non può chiamare il modello.")
	assert_eq(ai.regen_calls.size(), 0)


func test_catalog_override_is_shown_instead_of_the_built_in_description() -> void:
	ai.overrides[KNOWN_ID] = {"title": "Pulsante +", "summary": "Descrizione rigenerata.", "points": ["a", "b"], "try_it": ""}
	mode.active = true
	_click(known)
	assert_string_contains(mode.get_bubble_text(), "Descrizione rigenerata.")
	assert_string_contains(mode.get_bubble().label.text, "[b]Pulsante +[/b]")
	await _frames()
	assert_eq(ai.calls.size(), 0)
	ai.overrides.clear()
	_click(known)
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc)


func test_escape_in_the_field_hides_it_and_keeps_the_mode_on() -> void:
	mode.active = true
	_click(known)
	_bubble().regen_button.pressed.emit()
	assert_true(_bubble().comment_field.has_focus())
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	mode.get_interceptor()._input(ev)
	await _frames(1)
	assert_true(mode.active)
	assert_true(mode.is_bubble_visible())
	assert_false(_bubble().comment_row.visible)
	mode.get_interceptor()._input(ev)
	await _frames(1)
	assert_false(mode.active, "a second Esc switches the mode off")


func _key(keycode: Key, unicode := 0) -> void:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.physical_keycode = keycode
	e.unicode = unicode
	e.pressed = true
	_send(e)
	var up: InputEventKey = e.duplicate()
	up.pressed = false
	_send(up)


func test_real_input_field_in_the_bubble_can_be_clicked_and_typed_into() -> void:
	ai.regen_responses = [_ok_text("Nuova.")]
	var b := Button.new()
	b.position = Vector2(500, 400)
	b.size = Vector2(60, 30)
	root.size = Vector2(800, 600)
	root.add_child(b)
	catalog.exact[b] = KNOWN_ID
	var presses := [0]
	b.pressed.connect(func() -> void: presses[0] += 1)
	mode.active = true
	await _frames(1)
	_real_click(b.get_global_rect().get_center())
	await _frames(2)
	var bubble := _bubble()
	assert_true(mode.is_bubble_visible())
	_real_click(bubble.regen_button.get_global_rect().get_center())
	await _frames(2)
	assert_true(bubble.comment_field.is_visible_in_tree(), "the icon is clickable through the interceptor")
	bubble.comment_field.release_focus()
	_real_click(bubble.comment_field.get_global_rect().get_center())
	await _frames(1)
	assert_true(bubble.comment_field.has_focus(), "a click focuses the field")
	_key(KEY_O, "o".unicode_at(0))
	_key(KEY_K, "k".unicode_at(0))
	await _frames(1)
	assert_eq(bubble.comment_field.text, "ok")
	_key(KEY_ESCAPE)
	await _frames(1)
	assert_true(mode.active, "Esc in the field does not switch the mode off")
	assert_false(bubble.comment_row.visible)
	_real_click(bubble.regen_button.get_global_rect().get_center())
	await _frames(2)
	_real_click(bubble.comment_field.get_global_rect().get_center())
	_key(KEY_A, "a".unicode_at(0))
	_key(KEY_ENTER)
	await _frames(1)
	assert_eq(ai.regen_calls.size(), 1)
	assert_eq(ai.regen_calls[0].comment, "a")
	await _frames(2)
	assert_eq(mode.get_bubble_text(), "Nuova.")
	assert_eq(presses[0], 0, "no click reached the editor control")
	assert_true(mode.active)


# --- Testi da scorrere nel fumetto ---


func test_structured_answer_renders_title_points_and_try_it_safely() -> void:
	ai.responses = [{"ok": true, "data": {"title": "Campo filtro", "summary": "Filtra i nodi [url=x]per nome[/url].",
		"points": ["Scrivi parte del **nome**.", "Svuotalo per vederli tutti."], "try_it": "Scrivi Player."}, "error": ""}]
	mode.active = true
	_click(unknown)
	await _frames()
	var label: RichTextLabel = mode.get_bubble().label
	assert_true(label.bbcode_enabled)
	assert_string_contains(label.text, "[b]Campo filtro[/b]")
	assert_string_contains(label.text, "[ul]")
	assert_string_contains(label.text, "[b]nome[/b]")
	assert_string_contains(label.text, "[b]Prova:[/b] Scrivi Player.")
	assert_false(label.text.contains("[url"), "model text cannot add tags")
	assert_string_contains(mode.get_bubble_text(), "[url=x]per nome[/url]")
	assert_false(mode.get_bubble_text().contains("**"))


func test_catalog_description_is_one_sentence_block() -> void:
	mode.active = true
	_click(known)
	assert_eq(mode.get_bubble().label.text, TutorText.to_bbcode(TutorIds.TARGETS[KNOWN_ID].desc))
