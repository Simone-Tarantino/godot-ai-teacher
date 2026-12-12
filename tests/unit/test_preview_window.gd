extends GutTest
## L'anteprima di un allegato non ancora inviato: cosa mostra (i JPEG
## dell'allegato), il video in ciclo, come si apre e quando si chiude.

var win: TutorAskWindow
var box: TutorAskBox
var preview: TutorPreviewWindow
var _root_size: Vector2i


func before_all() -> void:
	# In GUT headless la finestra principale è 64x64.
	_root_size = get_tree().root.size
	get_tree().root.size = Vector2i(1600, 900)


func after_all() -> void:
	get_tree().root.size = _root_size


func before_each() -> void:
	win = TutorAskWindow.new()
	win.screens = func() -> Array: return [Rect2i(0, 0, 1600, 900)]
	add_child_autofree(win)
	win.open()
	box = win.ask_box
	preview = win.preview
	watch_signals(box)


func _image(w: int, h: int, color := Color.CORNFLOWER_BLUE) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(color)
	return img


func _shot(w := 200, h := 100) -> Dictionary:
	return TutorAttachments.make("editor_shot", [_image(w, h)])


func _video(n := 3) -> Dictionary:
	var frames: Array = []
	for i in n:
		frames.append(_image(60 + i, 40))
	return TutorAttachments.make("game_video", frames)


func _press(v: Viewport, keycode: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.physical_keycode = keycode
	e.pressed = true
	v.push_input(e)


func test_the_picture_fits_and_is_never_enlarged() -> void:
	assert_eq(TutorPicture.fit_rect(Vector2(200, 100), Vector2(400, 400)), Rect2(100, 150, 200, 100), "100% at most")
	assert_eq(TutorPicture.fit_rect(Vector2(800, 400), Vector2(400, 400)), Rect2(0, 100, 400, 200))
	assert_eq(TutorPicture.fit_rect(Vector2(100, 800), Vector2(400, 400)), Rect2(175, 0, 50, 400))
	assert_eq(TutorPicture.fit_rect(Vector2.ZERO, Vector2(400, 400)), Rect2())


func test_clicking_a_thumbnail_shows_what_the_model_will_get() -> void:
	var a := _shot(3000, 1500)
	box.add_attachment(a)
	box.thumb_button(0).pressed.emit()
	assert_true(preview.visible)
	assert_false(preview.exclusive, "does not block")
	assert_true(is_same(preview.attachment(), a))
	assert_eq(preview.picture.texture.get_size(), Vector2(1568, 784), "the reduced JPEG, not the original")
	assert_false(preview.play_button.visible)
	assert_false(preview.slider.visible)
	assert_string_contains(preview.title, "Screenshot dell'editor")


func test_a_thumbnail_opens_from_the_keyboard_too() -> void:
	box.add_attachment(_shot())
	var b := box.thumb_button(0)
	assert_eq(b.focus_mode, Control.FOCUS_ALL)
	assert_ne(b.accessibility_name, "")
	await wait_process_frames(2)
	b.grab_focus()
	_press(win, KEY_ENTER)
	var up := InputEventKey.new()
	up.keycode = KEY_ENTER
	win.push_input(up)
	assert_true(preview.visible)


func test_a_video_loops_and_can_be_paused_and_scrubbed() -> void:
	box.add_attachment(_video(3))
	box.thumb_button(0).pressed.emit()
	assert_true(preview.is_playing())
	assert_eq(preview._timer.wait_time, TutorAttachments.FRAME_INTERVAL)
	assert_eq(preview.counter.text, "1/3")
	for expected in [1, 2, 0]:
		preview._timer.timeout.emit()
		assert_eq(preview.frame_index(), expected)
		assert_eq(int(preview.slider.value), expected)
	preview.play_button.pressed.emit()
	assert_false(preview.is_playing())
	preview.play_button.pressed.emit()
	assert_true(preview.is_playing())
	preview.slider.value = 2
	assert_eq(preview.frame_index(), 2)
	assert_eq(preview.picture.texture.get_size(), Vector2(62, 40))
	assert_false(preview.is_playing(), "choosing a frame stops there")


func test_escape_closes_it_and_lets_the_images_go() -> void:
	box.add_attachment(_video())
	box.thumb_button(0).pressed.emit()
	_press(preview, KEY_ESCAPE)
	assert_false(preview.visible)
	assert_false(preview.is_playing())
	assert_null(preview.picture.texture)
	assert_eq(preview.attachment(), {})
	assert_eq(box.attachments.count(), 1, "the attachment stays")
	assert_true(win.visible)


func test_the_attachment_can_be_removed_from_the_preview() -> void:
	var first := _shot()
	var second := _shot()
	box.add_attachment(first)
	box.add_attachment(second)
	box.thumb_button(1).pressed.emit()
	preview.remove_button.pressed.emit()
	assert_eq(box.attachments.count(), 1)
	assert_true(is_same(box.attachments.items()[0], first), "that one, not an equal one")
	assert_false(preview.visible)


func test_it_closes_when_its_attachment_is_removed_or_sent() -> void:
	box.add_attachment(_shot())
	box.add_attachment(_shot())
	box.thumb_button(0).pressed.emit()
	box.remove_attachment(1)
	assert_true(preview.visible, "another attachment")
	box.remove_attachment(0)
	assert_false(preview.visible)
	box.add_attachment(_shot())
	box.thumb_button(0).pressed.emit()
	box.send_button.pressed.emit()
	assert_false(preview.visible)


func test_it_goes_away_with_the_chat_window() -> void:
	box.add_attachment(_shot())
	box.thumb_button(0).pressed.emit()
	win.hide_for_capture(true)
	assert_false(preview.visible, "not in the captured image")
	win.hide_for_capture(false)
	box.thumb_button(0).pressed.emit()
	assert_true(preview.visible)
	win.close_requested.emit()
	assert_false(preview.visible)


func test_no_removing_while_the_tutor_is_busy() -> void:
	box.add_attachment(_shot())
	box.thumb_button(0).pressed.emit()
	win.set_busy(true)
	assert_true(preview.remove_button.disabled)
	win.set_busy(false)
	assert_false(preview.remove_button.disabled)


func test_an_unreadable_attachment_opens_nothing() -> void:
	assert_false(preview.open({"kind": "file", "frames": []}))
	assert_false(preview.visible)
