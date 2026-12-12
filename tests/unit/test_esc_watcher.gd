extends GutTest
## `Esc` su un riferimento con le parti vere (TutorHighlights, HighlightRunner,
## TutorOverlay, TutorEscWatcher, finestra della chat) e tasti veri: lo chiude da
## qualunque finestra, una cosa alla volta. In headless le finestre sono
## incorporate, come in Single Window Mode.


class FakeCatalog:
	var map := {}

	func resolve(id: String, _arg: String) -> Dictionary:
		return map.get(id, {})


class FakeDock:
	var hidden: Array = []
	var link_off: Array = []

	func show_highlight_hidden(text := "") -> void:
		hidden.append(text)

	func show_link_highlight() -> void:
		pass

	func end_link_highlight(on: bool) -> void:
		link_off.append(on)

	func show_text_only(_text := "") -> void:
		pass


var ask: TutorAskWindow
var overlay: TutorOverlay
var runner: HighlightRunner
var hl: TutorHighlights
var dock: FakeDock
var watcher: TutorEscWatcher
var catalog: FakeCatalog
var line: LineEdit
var _root_size: Vector2i


func before_all() -> void:
	_root_size = get_tree().root.size
	get_tree().root.size = Vector2i(1600, 900)


func after_all() -> void:
	get_tree().root.size = _root_size


func before_each() -> void:
	var base := Control.new()
	base.size = Vector2(1600, 900)
	add_child_autofree(base)
	var target := Button.new()
	target.position = Vector2(50, 50)
	target.size = Vector2(100, 40)
	base.add_child(target)
	line = LineEdit.new()
	line.position = Vector2(50, 200)
	line.size = Vector2(100, 40)
	base.add_child(line)
	catalog = FakeCatalog.new()
	catalog.map = {"scene_dock": {"control": target}, "inspector": {"control": line}}
	overlay = TutorOverlay.new()
	runner = HighlightRunner.new()
	add_child_autofree(runner)
	var keep: Array[Control] = []
	runner.setup(catalog, overlay, keep)
	dock = FakeDock.new()
	hl = TutorHighlights.new()
	hl.catalog = catalog
	hl.setup(runner, dock, func() -> bool: return false)
	runner.dismissed.connect(hl.dismissed)
	watcher = TutorEscWatcher.new()
	watcher.takes = hl.link_shown
	watcher.escape_pressed.connect(hl.escape_link)
	add_child_autofree(watcher)
	ask = TutorAskWindow.new()
	ask.screens = func() -> Array: return [Rect2i(0, 0, 1600, 900)]
	add_child_autofree(ask)


func after_each() -> void:
	runner.stop()
	overlay.free()


func _escape() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.physical_keycode = KEY_ESCAPE
	e.pressed = true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	var up: InputEventKey = e.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()


func _step() -> void:
	hl.set_step({"id": "s0", "detail": {"highlights": [{"target": "inspector", "arg": "", "text": "Passo"}]}})


func test_from_the_chat_with_the_cursor_in_the_field() -> void:
	_step()
	ask.open()
	ask.ask_box.field.text = "Sto scrivendo"
	hl.show_link("scene_dock")
	await wait_process_frames(2)
	assert_true(ask.has_focus())
	_escape()
	assert_false(hl.link_active())
	assert_eq(dock.link_off, [true])
	assert_eq(dock.hidden, [], "only the link: the step is not hidden by the same Esc")
	assert_true(overlay.is_active())
	assert_eq(overlay.get_bubble_text(), "Passo")
	assert_true(ask.visible)
	assert_eq(ask.ask_box.field.text, "Sto scrivendo")
	await wait_process_frames(2)
	_escape()
	assert_true(overlay.is_active(), "no link: Esc in the chat does what it did before")


func test_from_the_compact_chat() -> void:
	ask.open()
	ask.set_compact(true)
	hl.show_link("scene_dock")
	await wait_process_frames(2)
	_escape()
	assert_false(hl.link_active())
	assert_false(overlay.is_active())
	assert_true(ask.is_compact())


func test_from_the_main_window_one_escape_one_thing() -> void:
	_step()
	hl.show_link("scene_dock")
	await wait_process_frames(2)
	_escape()
	assert_false(hl.link_active())
	assert_eq(dock.hidden, [])
	assert_eq(overlay.get_bubble_text(), "Passo")
	await wait_process_frames(2)
	_escape()
	assert_eq(dock.hidden, ["Passo"], "the second one hides the step, as always")
	assert_false(overlay.is_active())


func test_from_a_dialog_that_stays_open() -> void:
	var d := AcceptDialog.new()
	add_child_autofree(d)
	d.popup(Rect2i(300, 300, 400, 300))
	hl.show_link("scene_dock")
	await wait_process_frames(2)
	assert_false(d.dialog_close_on_escape)
	_escape()
	assert_false(hl.link_active())
	assert_true(d.visible, "Esc closed only the link")
	await wait_process_frames(2)
	assert_true(d.dialog_close_on_escape)
	_escape()
	await wait_process_frames(2)
	assert_false(d.visible)


func test_the_element_inside_a_dialog() -> void:
	var d := AcceptDialog.new()
	add_child_autofree(d)
	d.popup(Rect2i(300, 300, 400, 300))
	var b := Button.new()
	b.text = "x"
	d.add_child(b)
	await wait_process_frames(2)
	catalog.map["scene_dock"] = {"control": b}
	hl.show_link("scene_dock")
	await wait_process_frames(2)
	assert_eq(overlay.get_parent(), d)
	_escape()
	assert_false(hl.link_active())
	assert_true(d.visible)
	await wait_process_frames(2)
	assert_true(d.dialog_close_on_escape, "mask and watcher both let it go")


func test_from_the_preview_the_link_goes_first() -> void:
	ask.open()
	var img := Image.create(40, 20, false, Image.FORMAT_RGB8)
	ask.ask_box.add_attachment(TutorAttachments.make("file", [img]))
	ask.ask_box.thumb_button(0).pressed.emit()
	hl.show_link("scene_dock")
	await wait_process_frames(2)
	_escape()
	assert_false(hl.link_active())
	assert_true(ask.preview.visible)
	await wait_process_frames(2)
	_escape()
	assert_false(ask.preview.visible)


func test_choosing_a_part_keeps_its_own_escape() -> void:
	var crop := TutorCropWindow.new()
	crop.cover = func() -> Rect2i: return Rect2i(0, 0, 800, 600)
	add_child_autofree(crop)
	hl.show_link("scene_dock")
	crop.open(Image.create(80, 60, false, Image.FORMAT_RGB8))
	await wait_process_frames(2)
	_escape()
	assert_false(crop.visible)
	assert_true(hl.link_active())


func test_a_window_opened_later_is_covered_and_nothing_is_left_behind() -> void:
	hl.show_link("scene_dock")
	await wait_process_frames(2)
	ask.open()
	await wait_process_frames(2)
	_escape()
	assert_false(hl.link_active())
	await wait_process_frames(2)
	for w in [get_tree().root, ask]:
		for c in w.get_children(true):
			assert_false(c is TutorEscWatcher.Ear, "no ears without a link")


## Conta gli `Esc` premuti che nessuno ha consumato.
class EscapeCounter extends Node:
	var count := 0

	func _unhandled_input(event: InputEvent) -> void:
		var key := event as InputEventKey
		if key != null and key.pressed and key.keycode == KEY_ESCAPE:
			count += 1


func test_without_a_link_escape_is_not_consumed() -> void:
	var counter := EscapeCounter.new()
	add_child_autofree(counter)
	get_tree().root.gui_release_focus()  # un campo a fuoco prenderebbe Esc per sé
	await wait_process_frames(2)
	_escape()
	assert_eq(counter.count, 1, "goes on to the editor")
	assert_eq(dock.link_off, [])
	hl.show_link("scene_dock")
	await wait_process_frames(2)
	_escape()
	assert_eq(counter.count, 1, "with a link it is consumed")
	await wait_process_frames(2)
	_escape()
	assert_eq(counter.count, 2, "and then it passes again")


func _ears(w: Window) -> int:
	return w.get_children(true).filter(func(c: Node) -> bool: return c is TutorEscWatcher.Ear).size()


func test_a_window_that_leaves_the_tree_and_comes_back_has_one_ear() -> void:
	var d := AcceptDialog.new()
	autofree(d)
	add_child(d)
	d.popup(Rect2i(300, 300, 400, 300))
	hl.show_link("scene_dock")
	await wait_process_frames(2)
	assert_eq(_ears(d), 1)
	remove_child(d)
	await wait_process_frames(2)
	assert_eq(_ears(d), 0, "taken away with the window out of the tree")
	assert_true(d.dialog_close_on_escape)
	add_child(d)
	d.popup(Rect2i(300, 300, 400, 300))
	await wait_process_frames(2)
	assert_eq(_ears(d), 1)
	assert_false(d.dialog_close_on_escape)
	_escape()
	await wait_process_frames(2)
	assert_eq(_ears(d), 0, "no orphan ear")
	assert_true(d.dialog_close_on_escape)


func test_two_holders_of_a_dialog_in_any_order() -> void:
	for before in [true, false]:
		var d := AcceptDialog.new()
		d.dialog_close_on_escape = before
		TutorEscWatcher.hold(d)
		TutorEscWatcher.hold(d)
		TutorEscWatcher.release(d)
		assert_false(d.dialog_close_on_escape)
		TutorEscWatcher.release(d)
		assert_eq(d.dialog_close_on_escape, before)
		TutorEscWatcher.release(d)
		assert_eq(d.dialog_close_on_escape, before)
		d.free()
