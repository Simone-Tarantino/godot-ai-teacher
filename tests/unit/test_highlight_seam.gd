extends GutTest
## HighlightRunner + TutorOverlay veri, con click veri (Input.parse_input_event):
## il click sul controllo evidenziato deve arrivare al controllo anche quando
## l'evidenziazione successiva si può già mostrare (difetto C1).


class FakeCatalog:
	var map := {}

	func resolve(id: String, _arg: String) -> Dictionary:
		return map.get(id, {})


var _root_size: Vector2i
var base: Control
var a: Button
var b: Button
var hits := {}
var catalog: FakeCatalog
var overlay: TutorOverlay
var runner: HighlightRunner


func before_all() -> void:
	# In GUT headless la finestra principale è 64x64: serve spazio per i bersagli.
	_root_size = get_tree().root.size
	get_tree().root.size = Vector2i(800, 600)


func after_all() -> void:
	get_tree().root.size = _root_size


func before_each() -> void:
	base = Control.new()
	base.size = Vector2(800, 600)
	add_child_autofree(base)
	a = Button.new()
	a.position = Vector2(50, 50)
	a.size = Vector2(100, 40)
	base.add_child(a)
	b = Button.new()
	b.position = Vector2(400, 300)
	b.size = Vector2(100, 40)
	base.add_child(b)
	hits = {"a": 0, "b": 0}
	a.pressed.connect(func() -> void: hits.a += 1)
	b.pressed.connect(func() -> void: hits.b += 1)
	catalog = FakeCatalog.new()
	catalog.map = {"a": {"control": a, "rect": Rect2()}, "b": {"control": b, "rect": Rect2()}}
	overlay = TutorOverlay.new()
	runner = HighlightRunner.new()
	add_child_autofree(runner)
	var keep: Array[Control] = []
	runner.setup(catalog, overlay, keep)
	runner.click_debounce_msec = 0


func after_each() -> void:
	runner.stop()
	if is_instance_valid(overlay):
		overlay.clear()
		overlay.free()


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _mouse(at: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = pressed
	_send(e)


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _shown_text() -> String:
	return overlay.get_bubble_text().split("\n")[0] if overlay.is_active() else ""


func _two() -> Array:
	return [{"target": "a", "arg": "", "text": "A"}, {"target": "b", "arg": "", "text": "B"}]


func test_click_reaches_control_when_next_highlight_is_resolvable() -> void:
	runner.run(_two())
	await _settle()
	assert_eq(_shown_text(), "A")
	_mouse(Vector2(100, 70), true)
	_mouse(Vector2(100, 70), false)
	await _settle()
	assert_eq(hits.a, 1, "the highlighted button is pressed exactly once")
	assert_eq(_shown_text(), "B", "then the next highlight is shown")
	_mouse(Vector2(450, 320), true)
	_mouse(Vector2(450, 320), false)
	await _settle()
	assert_eq(hits.b, 1, "the second highlight is clickable too")
	assert_false(overlay.is_active(), "last highlight done: mask off")
	assert_eq(hits.a, 1)


func test_press_and_release_in_different_frames_still_press_the_control() -> void:
	runner.run(_two())
	await _settle()
	_mouse(Vector2(100, 70), true)
	await _settle()
	# Il ritaglio è già passato a B; il rilascio va comunque al pulsante premuto.
	assert_eq(_shown_text(), "B")
	_mouse(Vector2(100, 70), false)
	await _settle()
	assert_eq(hits.a, 1)
	assert_eq(_shown_text(), "B")


func test_click_reaches_control_when_next_highlight_is_not_resolvable_yet() -> void:
	catalog.map.erase("b")
	runner.run(_two())
	await _settle()
	_mouse(Vector2(100, 70), true)
	_mouse(Vector2(100, 70), false)
	await _settle()
	assert_eq(hits.a, 1)


func test_click_on_last_highlight_reaches_control() -> void:
	runner.run([{"target": "a", "arg": "", "text": "A"}])
	await _settle()
	_mouse(Vector2(100, 70), true)
	_mouse(Vector2(100, 70), false)
	await _settle()
	assert_eq(hits.a, 1)
	assert_false(overlay.is_active())


func test_click_outside_cutout_is_still_blocked() -> void:
	runner.run(_two())
	await _settle()
	_mouse(Vector2(450, 320), true)
	_mouse(Vector2(450, 320), false)
	await _settle()
	assert_eq(hits.b, 0, "B is outside the cutout of A")
	assert_eq(_shown_text(), "A")
