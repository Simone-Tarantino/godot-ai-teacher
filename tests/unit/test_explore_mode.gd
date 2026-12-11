extends GutTest

const MSG_ASKING := "Sto chiedendo a Claude…"
const KNOWN_ID := "scene_dock.add_node_button"


class FakeCatalog:
	var exact := {}
	var panels := {}

	func identify_exact(c: Control) -> String:
		return exact.get(c, "")

	func identify(c: Control) -> String:
		return panels.get(c, "")


## Come TutorAI.explain: risponde dopo un frame, come il client HTTP.
class FakeExplainAI:
	var calls: Array = []
	var responses: Array = []

	func explain(info: Dictionary, deep: bool):
		calls.append({"info": info, "deep": deep})
		await Engine.get_main_loop().process_frame
		if responses.is_empty():
			return {"ok": false, "data": {}, "error": "no response"}
		return responses.pop_front()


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
	await _frames()
	assert_eq(mode.get_bubble_text(), "Un pulsante di prova.")


func test_ai_error_is_shown_in_the_bubble() -> void:
	ai.responses = [{"ok": false, "data": {}, "error": "Non riesco a contattare Claude. Controlla la connessione e riprova."}]
	mode.active = true
	_click(unknown)
	await _frames()
	assert_eq(mode.get_bubble_text(), "Non riesco a contattare Claude. Controlla la connessione e riprova.")


func test_deeper_asks_ai_deep_with_id_when_known() -> void:
	ai.responses = [{"ok": true, "data": {"text": "Più a fondo."}, "error": ""}]
	mode.active = true
	_click(known)
	mode.get_deep_button().pressed.emit()
	assert_eq(ai.calls.size(), 1)
	assert_true(ai.calls[0].deep)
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
	gate.held[0][1].call("Non è stato inviato nulla: senza il tuo consenso il tutor non può chiamare Claude.")
	assert_eq(mode.get_bubble_text(), "Non è stato inviato nulla: senza il tuo consenso il tutor non può chiamare Claude.")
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
	ai.responses = [{"ok": false, "data": {}, "error": "Claude è momentaneamente sovraccarico. Riprova tra poco."}]
	mode.active = true
	_click(known)
	mode.get_deep_button().pressed.emit()
	await _frames()
	assert_eq(mode.get_bubble_text(), "Claude è momentaneamente sovraccarico. Riprova tra poco.")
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
