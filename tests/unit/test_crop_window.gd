extends GutTest
## La scelta di una parte dell'immagine: trascinamento vero (push_input), dalla
## schermata ai pixel, annullamento, rettangoli troppo piccoli, e il giro
## completo con TutorCapture e la finestra di «Chiedi al tutor».

var win: TutorCropWindow
var _root_size: Vector2i


func before_all() -> void:
	_root_size = get_tree().root.size
	get_tree().root.size = Vector2i(1600, 900)


func after_all() -> void:
	get_tree().root.size = _root_size


func before_each() -> void:
	win = TutorCropWindow.new()
	win.cover = func() -> Rect2i: return Rect2i(0, 0, 800, 600)
	add_child_autofree(win)
	watch_signals(win)


func _image(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGB8)


func _button(at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = at
	e.global_position = at
	e.pressed = pressed
	win.push_input(e)


func _move(to: Vector2, mask: int = MOUSE_BUTTON_MASK_LEFT) -> void:
	var m := InputEventMouseMotion.new()
	m.position = to
	m.global_position = to
	m.button_mask = mask
	win.push_input(m)


func _drag(from: Vector2, to: Vector2) -> void:
	_button(from, true)
	_move(to)
	_button(to, false)


func _escape() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	win.push_input(e)


func test_from_screen_to_image_pixels() -> void:
	var image := Vector2i(1600, 1200)
	assert_eq(TutorCropView.to_pixels(Rect2(10, 20, 100, 50), Rect2(0, 0, 1600, 1200), image), Rect2i(10, 20, 100, 50))
	assert_eq(TutorCropView.to_pixels(Rect2(10, 20, 100, 50), Rect2(0, 0, 800, 600), image), Rect2i(20, 40, 200, 100),
		"a Retina image shown at half size")
	assert_eq(TutorCropView.to_pixels(Rect2(100, 50, 100, 50), Rect2(100, 50, 800, 600), image), Rect2i(0, 0, 200, 100),
		"an image that does not start at the corner")
	assert_eq(TutorCropView.to_pixels(Rect2(0, 0, 5000, 5000), Rect2(0, 0, 800, 600), image), Rect2i(0, 0, 1600, 1200))
	assert_eq(TutorCropView.to_pixels(Rect2(900, 0, 50, 50), Rect2(0, 0, 800, 600), image), Rect2i())
	assert_eq(TutorCropView.to_pixels(Rect2(0, 0, 533.3333, 100), Rect2(0, 0, 533.3333, 400), Vector2i(1600, 1200)).size.x, 1600)


func test_dragging_chooses_that_part_and_closes() -> void:
	win.open(_image(1600, 1200))
	await wait_process_frames(2)
	assert_true(win.visible)
	assert_eq(win.size, Vector2i(800, 600))
	_drag(Vector2(300, 200), Vector2(100, 50))
	assert_signal_emitted_with_parameters(win, "region_selected", [Rect2i(200, 100, 400, 300)])
	assert_false(win.visible)
	assert_null(win.view.texture, "the image is let go")
	assert_signal_not_emitted(win, "canceled")


func test_dragging_out_of_the_image_stops_at_its_edge() -> void:
	win.open(_image(400, 300))  # al 100%, al centro: da (200, 150)
	await wait_process_frames(2)
	_drag(Vector2(300, 250), Vector2(790, 590))
	assert_signal_emitted_with_parameters(win, "region_selected", [Rect2i(100, 100, 300, 200)])


func test_a_tiny_rectangle_is_ignored_and_one_can_retry() -> void:
	win.open(_image(800, 600))
	await wait_process_frames(2)
	_drag(Vector2(100, 100), Vector2(107, 300))
	_drag(Vector2(100, 100), Vector2(100, 100))
	assert_signal_not_emitted(win, "region_selected")
	assert_signal_not_emitted(win, "canceled")
	assert_true(win.visible)
	_drag(Vector2(100, 100), Vector2(108, 108))
	assert_signal_emitted_with_parameters(win, "region_selected", [Rect2i(100, 100, 8, 8)])


func test_a_release_lost_with_the_focus_ends_the_drag() -> void:
	win.open(_image(800, 600))
	await wait_process_frames(2)
	_button(Vector2(100, 100), true)
	_move(Vector2(200, 200))
	assert_true(win.view.selection().has_area())
	_move(Vector2(300, 300), 0)  # il rilascio è andato a un'altra finestra
	assert_false(win.view.selection().has_area())
	_button(Vector2(300, 300), false)
	assert_signal_not_emitted(win, "region_selected")
	assert_signal_not_emitted(win, "canceled")
	assert_true(win.visible)
	_drag(Vector2(100, 100), Vector2(200, 200))
	assert_signal_emitted_with_parameters(win, "region_selected", [Rect2i(100, 100, 100, 100)])


func test_escape_and_right_click_cancel() -> void:
	win.open(_image(800, 600))
	await wait_process_frames(2)
	_escape()
	assert_signal_emit_count(win, "canceled", 1)
	assert_false(win.visible)
	win.open(_image(800, 600))
	await wait_process_frames(2)
	_button(Vector2(100, 100), true)
	_button(Vector2(200, 200), true, MOUSE_BUTTON_RIGHT)
	assert_signal_emit_count(win, "canceled", 2)
	assert_signal_not_emitted(win, "region_selected")


func test_the_chat_window_is_away_while_choosing_and_always_comes_back() -> void:
	var ask := TutorAskWindow.new()
	ask.screens = func() -> Array: return [Rect2i(0, 0, 1600, 900)]
	add_child_autofree(ask)
	var cap := TutorCapture.new()
	var shot := _image(1600, 1200)
	cap.editor_image = func() -> Variant: return shot
	cap.draw_signal = get_tree().process_frame
	add_child_autofree(cap)
	cap.editor_capturing.connect(ask.hide_for_capture)
	cap.captured.connect(ask.ask_box.add_attachment)
	cap.region_requested.connect(win.open)
	win.region_selected.connect(cap.choose_region)
	win.canceled.connect(cap.cancel_region)
	ask.open()
	for escape in [true, false]:
		await cap.editor_part()
		await wait_process_frames(2)
		assert_true(win.visible)
		assert_false(ask.visible)
		if escape:
			_escape()
		else:
			_drag(Vector2(0, 0), Vector2(100, 100))
		assert_false(win.visible)
		assert_true(ask.visible)
		assert_eq(ask.ask_box.attachments.count(), 0 if escape else 1)
		assert_eq(ask.ask_box.status_label.text, "", "canceling is not an error")
