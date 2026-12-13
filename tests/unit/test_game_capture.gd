extends GutTest
## Cattura per gli allegati: lo script nel gioco (TutorGameProbe) con un finto
## canale del debugger, TutorCapture (editor e gioco) con finti canale e immagini,
## l'autoload aggiunto e tolto.

const PROBE := preload("res://addons/godot_ai_teacher/runtime/tutor_game_probe.gd")


func _image(w := 64, h := 32) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.SEA_GREEN)
	return img


func _jpg(w := 64, h := 32) -> PackedByteArray:
	return _image(w, h).save_jpg_to_buffer(0.7)


func _size_of(jpg: PackedByteArray) -> Vector2i:
	var img := Image.new()
	img.load_jpg_from_buffer(jpg)
	return img.get_size()


# --- Lo script nel gioco ---


class Sent:
	var messages := []
	func send(message: String, data: Array) -> void:
		messages.append([message, data])
	func names() -> Array:
		return messages.map(func(m: Array) -> String: return m[0])


func _probe(sent: Sent, img := Image.new()) -> Node:
	var p: Node = PROBE.new()
	p.sender = sent.send
	p.grabber = func() -> Image: return img
	p.waiter = func() -> void: await get_tree().process_frame
	add_child_autofree(p)
	return p


func test_probe_does_nothing_without_the_debugger():
	var sent := Sent.new()
	var p := _probe(sent)
	assert_false(EngineDebugger.is_active(), "GUT runs without the debugger")
	assert_false(EngineDebugger.has_capture(PROBE.CAPTURE), "no capture registered")
	assert_eq(sent.messages, [], "no hello")
	assert_false(p.is_processing(), "no per-frame cost")
	assert_false(p.is_physics_processing())
	assert_eq(p.get_child_count(), 0, "no visible node")


func test_probe_shot_sends_one_shrunk_jpeg_frame_then_done():
	var sent := Sent.new()
	var p := _probe(sent, _image(3000, 1500))
	assert_true(p.on_message("shot", [7, 1568]))
	await wait_until(func() -> bool: return sent.names().has(PROBE.CAPTURE + ":done"), 1)
	assert_eq(sent.names(), [PROBE.CAPTURE + ":frame", PROBE.CAPTURE + ":done"])
	var frame: Array = sent.messages[0][1]
	assert_eq(frame[0], 7); assert_eq(frame[1], 0)
	assert_eq(_size_of(frame[2]), Vector2i(1568, 784))
	assert_eq(sent.messages[1][1], [7])


func test_probe_accepts_the_prefixed_message_name_too():
	var sent := Sent.new()
	var p := _probe(sent, _image())
	assert_true(p.on_message(PROBE.CAPTURE + ":shot", [1, 1568]))
	await wait_until(func() -> bool: return sent.messages.size() == 2, 1)
	assert_eq(sent.messages.size(), 2)


func test_probe_ignores_unknown_messages():
	var p := _probe(Sent.new())
	assert_false(p.on_message("boh", []))
	assert_false(p.on_message("shot", []), "malformed data")


func test_probe_records_frames_at_the_interval_until_the_count():
	var sent := Sent.new()
	var p := _probe(sent, _image(2048, 1024))
	p.on_message("record", [3, 1024, 4, 0.01])
	await wait_until(func() -> bool: return sent.names().has(PROBE.CAPTURE + ":done"), 2)
	var frames := sent.messages.filter(func(m: Array) -> bool: return m[0] == PROBE.CAPTURE + ":frame")
	assert_eq(frames.size(), 4)
	assert_eq(frames.map(func(m: Array) -> int: return m[1][1]), [0, 1, 2, 3])
	assert_eq(_size_of(frames[0][1][2]), Vector2i(1024, 512))
	assert_false(p.is_processing(), "still no per-frame processing after recording")


func test_probe_stop_ends_the_recording_early():
	var sent := Sent.new()
	var p := _probe(sent, _image())
	p.on_message("record", [5, 1024, 10, 0.05])
	await wait_until(func() -> bool: return sent.messages.size() >= 1, 1)
	p.on_message("stop", [5])
	await wait_until(func() -> bool: return sent.names().has(PROBE.CAPTURE + ":done"), 1)
	var frames := sent.messages.filter(func(m: Array) -> bool: return m[0] == PROBE.CAPTURE + ":frame")
	assert_between(frames.size(), 1, 2)


func test_probe_without_an_image_sends_done_only():
	var sent := Sent.new()
	var p := _probe(sent, null)
	p.grabber = func() -> Image: return null
	p.on_message("shot", [2, 1568])
	await wait_until(func() -> bool: return sent.messages.size() >= 1, 1)
	assert_eq(sent.names(), [PROBE.CAPTURE + ":done"])


func test_probe_shot_at_full_resolution_for_a_part():
	var sent := Sent.new()
	var p := _probe(sent, _image(3000, 1500))
	p.on_message("shot", [4, TutorCapture.PART_SIDE, TutorCapture.PART_QUALITY])
	await wait_until(func() -> bool: return sent.messages.size() == 2, 1)
	assert_eq(_size_of(sent.messages[0][1][2]), Vector2i(3000, 1500))


func test_probe_image_always_fits_in_a_debugger_message():
	assert_lt(PROBE.MAX_BYTES, 8 * 1024 * 1024)
	var noise := Image.create(600, 400, false, Image.FORMAT_RGB8)
	seed(1)
	for y in 400:
		for x in 600:
			noise.set_pixel(x, y, Color(randf(), randf(), randf()))
	var full := noise.save_jpg_to_buffer(0.95).size()
	var same: PackedByteArray = PROBE.encode(noise, 9999, 0.95, Image.INTERPOLATE_LANCZOS)
	assert_eq(same.size(), full, "small enough: untouched")
	var limit := noise.save_jpg_to_buffer(PROBE.QUALITY).size() + 10
	var lighter: PackedByteArray = PROBE.encode(noise, 9999, 0.95, Image.INTERPOLATE_LANCZOS, limit)
	assert_lte(lighter.size(), limit)
	assert_eq(_size_of(lighter), Vector2i(600, 400), "quality goes first")
	var smaller: PackedByteArray = PROBE.encode(noise, 9999, 0.95, Image.INTERPOLATE_LANCZOS, limit / 2)
	assert_lte(smaller.size(), limit / 2)
	assert_lt(_size_of(smaller).x, 600)


# --- TutorCapture: editor ---


var _cap: TutorCapture
var _channel: Sent
var _editor_img: Variant
var _redraws := 0
## Un segnale che non viene mai emesso: l'editor fermo, in modalità a basso consumo.
signal never_drawn


func before_each() -> void:
	_channel = Sent.new()
	_editor_img = _image(3200, 1800)
	_cap = TutorCapture.new()
	_cap.editor_image = func() -> Variant: return _editor_img
	_cap.auto_tick = false  # i test chiamano editor_tick() a mano
	_cap.draw_signal = get_tree().process_frame  # headless: frame_post_draw non arriva mai
	_cap.redraw = func() -> void: _redraws += 1
	_cap.send_to_game = func(name: String, data: Array) -> bool:
		_channel.send(name, data)
		return true
	add_child_autofree(_cap)
	watch_signals(_cap)


func _captured() -> Dictionary:
	var params: Variant = get_signal_parameters(_cap, "captured")
	return params[0] if params is Array else {}


func test_editor_shot_is_a_shrunk_attachment():
	await _cap.editor_shot()
	var a := _captured()
	assert_eq(a.kind, "editor_shot")
	var img := Image.new()
	img.load_jpg_from_buffer(Marshalls.base64_to_raw(a.frames[0]))
	assert_eq(img.get_size(), Vector2i(1568, 882))


func test_no_editor_image_says_so_and_adds_nothing():
	_editor_img = null
	await _cap.editor_shot()
	assert_signal_not_emitted(_cap, "captured")
	assert_signal_emitted_with_parameters(_cap, "failed", [TutorCapture.MSG_NO_EDITOR_IMAGE])
	_editor_img = Image.new()
	await _cap.editor_shot()
	assert_signal_emit_count(_cap, "failed", 2, "an empty image is no image")


func test_editor_video_takes_a_frame_per_tick_and_stops_at_ten():
	await _cap.start_editor_video()
	assert_eq(_cap.recording, "editor")
	for i in 12:
		await _cap.editor_tick()
	assert_eq(_cap.recording, "")
	var a := _captured()
	assert_eq(a.kind, "editor_video")
	assert_eq((a.frames as Array).size(), 10)
	assert_signal_emit_count(_cap, "captured", 1)


func test_editor_video_can_be_stopped_early():
	await _cap.start_editor_video()
	await _cap.editor_tick()
	await _cap.editor_tick()
	_cap.stop_recording()
	assert_eq(_cap.recording, "")
	assert_eq((_captured().frames as Array).size(), 3, "the first frame at once, then one per tick")


func test_editor_video_keeps_going_when_the_editor_never_redraws():
	_cap.draw_signal = never_drawn
	_cap.draw_timeout = 0.05
	_cap.auto_tick = true
	_cap.tick_interval = 0.06
	_redraws = 0
	await _cap.start_editor_video()
	assert_false(_cap.is_grabbing(), "the wait ends on its own")
	await wait_until(func() -> bool: return _cap.recording == "", 3)
	assert_eq(_cap.recording, "", "stopped by itself at ten frames")
	assert_eq((_captured().frames as Array).size(), TutorAttachments.MAX_FRAMES)
	assert_gte(_redraws, TutorAttachments.MAX_FRAMES, "a redraw is asked before every frame")
	assert_false(_cap.is_waiting(), "nothing stays stuck: other captures can start")
	await _cap.editor_shot()
	assert_signal_emit_count(_cap, "captured", 2)
	assert_false(never_drawn.get_connections().size() > 0, "no connection left behind")


func test_a_drawn_frame_ends_the_wait_early():
	_cap.draw_timeout = 5.0
	var start := Time.get_ticks_msec()
	await _cap.editor_shot()
	assert_lt(Time.get_ticks_msec() - start, 1000, "process_frame ends the wait, not the timeout")
	assert_signal_emit_count(_cap, "captured", 1)


func test_editor_video_without_images_fails():
	_editor_img = null
	await _cap.start_editor_video()
	assert_eq(_cap.recording, "")
	assert_signal_emitted_with_parameters(_cap, "failed", [TutorCapture.MSG_NO_EDITOR_IMAGE])


func test_recording_reports_seconds():
	await _cap.start_editor_video()
	assert_signal_emitted_with_parameters(_cap, "recording_changed", ["editor", 0.5], 0)
	await _cap.editor_tick()
	assert_signal_emitted_with_parameters(_cap, "recording_changed", ["editor", 1.0])
	_cap.stop_recording()
	assert_signal_emitted_with_parameters(_cap, "recording_changed", ["", 0.0])


func test_an_editor_shot_says_when_the_editor_is_being_captured():
	await _cap.editor_shot()
	assert_signal_emit_count(_cap, "editor_capturing", 2)
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [true], 0)
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [false], 1)


func test_editor_capturing_ends_even_without_an_image():
	_editor_img = null
	await _cap.editor_shot()
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [false], 1)
	await _cap.start_editor_video()
	assert_signal_emit_count(_cap, "editor_capturing", 4)
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [false], 3)


func test_an_editor_video_is_one_capture_from_start_to_stop():
	await _cap.start_editor_video()
	await _cap.editor_tick()
	assert_signal_emit_count(_cap, "editor_capturing", 1, "no flicker between frames")
	_cap.stop_recording()
	assert_signal_emit_count(_cap, "editor_capturing", 2)
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [false], 1)


func test_an_editor_video_stopped_while_grabbing_the_first_frame_ends_the_capture():
	_cap.start_editor_video()  # senza await: si ferma mentre aspetta il primo fotogramma
	_cap.stop_recording()
	await wait_until(func() -> bool: return not _cap.is_grabbing(), 1)
	await wait_process_frames(2)
	assert_signal_emit_count(_cap, "editor_capturing", 2)
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [false], 1)


func test_game_captures_do_not_touch_the_editor():
	_start_game()
	_cap.game_shot()
	_cap.on_game_message("frame", [1, 0, _image(40, 20).save_jpg_to_buffer()])
	_cap.on_game_message("done", [1])
	assert_signal_not_emitted(_cap, "editor_capturing")


# --- TutorCapture: gioco ---


func _start_game() -> void:
	_cap.game_started()
	_cap.on_game_message("hello", [])


func test_game_is_ready_only_after_the_probe_says_hello():
	assert_false(_cap.game_ready)
	_cap.game_started()
	assert_false(_cap.game_ready, "a game without the probe")
	_cap.on_game_message("hello", [])
	assert_true(_cap.game_ready)
	_cap.game_stopped()
	assert_false(_cap.game_ready)


func test_game_shot_without_the_game_fails():
	_cap.game_shot()
	assert_signal_emitted_with_parameters(_cap, "failed", [TutorCapture.MSG_NO_GAME])
	assert_eq(_channel.messages, [])


func test_game_shot_asks_the_game_and_keeps_the_frame():
	_start_game()
	_cap.game_shot()
	assert_eq(_channel.messages.size(), 1)
	assert_eq(_channel.messages[0][0], "shot")
	var id: int = _channel.messages[0][1][0]
	assert_eq(_channel.messages[0][1][1], TutorAttachments.SHOT_SIDE)
	_cap.on_game_message("frame", [id + 1, 0, _jpg()])
	assert_signal_not_emitted(_cap, "captured", "a frame of another request is ignored")
	_cap.on_game_message("frame", [id, 0, _jpg()])
	_cap.on_game_message("done", [id])
	assert_eq(_captured().kind, "game_shot")
	assert_signal_emit_count(_cap, "captured", 1)


func test_game_shot_without_a_frame_fails():
	_start_game()
	_cap.game_shot()
	_cap.on_game_message("done", [_channel.messages[0][1][0]])
	assert_signal_emitted_with_parameters(_cap, "failed", [TutorCapture.MSG_GAME_NO_IMAGE])


func test_game_video_collects_frames_until_done():
	_start_game()
	_cap.start_game_video()
	assert_eq(_cap.recording, "game")
	var msg: Array = _channel.messages[0]
	assert_eq(msg[0], "record")
	var id: int = msg[1][0]
	assert_eq(msg[1].slice(1), [TutorAttachments.FRAME_SIDE, TutorAttachments.MAX_FRAMES, TutorAttachments.FRAME_INTERVAL])
	for i in 3:
		_cap.on_game_message("frame", [id, i, _jpg()])
	assert_signal_emitted_with_parameters(_cap, "recording_changed", ["game", 1.5])
	_cap.on_game_message("done", [id])
	assert_eq(_cap.recording, "")
	var a := _captured()
	assert_eq(a.kind, "game_video")
	assert_eq((a.frames as Array).size(), 3)


func test_stopping_a_game_video_keeps_what_arrived_and_tells_the_game():
	_start_game()
	_cap.start_game_video()
	var id: int = _channel.messages[0][1][0]
	_cap.on_game_message("frame", [id, 0, _jpg()])
	_cap.stop_recording()
	assert_eq(_channel.messages[-1], ["stop", [id]])
	assert_eq((_captured().frames as Array).size(), 1)
	_cap.on_game_message("frame", [id, 1, _jpg()])
	_cap.on_game_message("done", [id])
	assert_signal_emit_count(_cap, "captured", 1, "late frames are dropped")


func test_stopping_a_game_video_before_any_frame_is_not_a_closed_game():
	_start_game()
	_cap.start_game_video()
	_cap.stop_recording()
	assert_signal_not_emitted(_cap, "captured")
	assert_signal_emitted_with_parameters(_cap, "failed", [TutorCapture.MSG_STOPPED_EMPTY])
	assert_ne(TutorCapture.MSG_STOPPED_EMPTY, TutorCapture.MSG_GAME_CLOSED)


func test_game_closing_during_a_video_keeps_the_frames():
	_start_game()
	_cap.start_game_video()
	var id: int = _channel.messages[0][1][0]
	_cap.on_game_message("frame", [id, 0, _jpg()])
	_cap.on_game_message("frame", [id, 1, _jpg()])
	_cap.game_stopped()
	assert_eq(_cap.recording, "")
	assert_eq((_captured().frames as Array).size(), 2)


func test_game_closing_before_any_frame_fails():
	_start_game()
	_cap.start_game_video()
	_cap.game_stopped()
	assert_signal_not_emitted(_cap, "captured")
	assert_signal_emitted_with_parameters(_cap, "failed", [TutorCapture.MSG_GAME_CLOSED])


func test_a_silent_game_times_out():
	_start_game()
	_cap.game_timeout = 0.05
	_cap.game_shot()
	await wait_for_signal(_cap.failed, 1)
	assert_signal_emitted_with_parameters(_cap, "failed", [TutorCapture.MSG_GAME_SILENT])
	assert_false(_cap.is_waiting())


func test_one_capture_at_a_time():
	_start_game()
	_cap.start_game_video()
	await _cap.editor_shot()
	_cap.game_shot()
	assert_signal_not_emitted(_cap, "captured")
	assert_eq(_channel.messages.size(), 1)


# --- Una parte dell'immagine ---


func _region_image() -> Image:
	var params: Variant = get_signal_parameters(_cap, "region_requested")
	return params[0] if params is Array else null


func test_editor_part_asks_which_part_of_the_full_image():
	await _cap.editor_part()
	assert_signal_not_emitted(_cap, "captured")
	assert_eq(_region_image().get_size(), Vector2i(3200, 1800), "full resolution")
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [true])
	assert_signal_emit_count(_cap, "editor_capturing", 1, "the chat stays hidden while choosing")
	assert_true(_cap.is_waiting(), "no other capture meanwhile")
	_cap.choose_region(Rect2i(100, 100, 400, 200))
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [false])
	var a := _captured()
	assert_eq(a.kind, "editor_shot")
	assert_true(a.part)
	assert_eq(_size_of(Marshalls.base64_to_raw(a.frames[0])), Vector2i(400, 200))
	assert_false(_cap.is_waiting())


func test_canceling_a_part_attaches_nothing_and_is_no_error():
	await _cap.editor_part()
	_cap.cancel_region()
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [false])
	assert_signal_not_emitted(_cap, "captured")
	assert_signal_not_emitted(_cap, "failed")
	assert_false(_cap.is_waiting())
	_cap.choose_region(Rect2i(0, 0, 50, 50))
	assert_signal_not_emitted(_cap, "captured", "too late")


func test_editor_part_without_an_image_fails_and_the_chat_comes_back():
	_editor_img = null
	await _cap.editor_part()
	assert_signal_not_emitted(_cap, "region_requested")
	assert_signal_emitted_with_parameters(_cap, "failed", [TutorCapture.MSG_NO_EDITOR_IMAGE])
	assert_signal_emitted_with_parameters(_cap, "editor_capturing", [false])


func test_game_part_asks_the_game_for_the_full_image():
	_start_game()
	_cap.game_part()
	assert_signal_not_emitted(_cap, "editor_capturing", "nothing hides while the game answers")
	var msg: Array = _channel.messages[0]
	assert_eq(msg[0], "shot")
	assert_gt(int(msg[1][1]), 7680, "not reduced to SHOT_SIDE")
	_cap.on_game_message("frame", [msg[1][0], 0, _jpg(2400, 1200)])
	_cap.on_game_message("done", [msg[1][0]])
	assert_signal_not_emitted(_cap, "captured")
	assert_eq(_region_image().get_size(), Vector2i(2400, 1200))
	_cap.game_stopped()
	assert_signal_not_emitted(_cap, "failed", "the image is already here")
	_cap.choose_region(Rect2i(0, 0, 2000, 1000))
	var a := _captured()
	assert_eq(a.kind, "game_shot")
	assert_true(a.part)
	assert_eq(_size_of(Marshalls.base64_to_raw(a.frames[0])), Vector2i(1568, 784))
	_start_game()
	_cap.game_shot()
	assert_eq(_channel.messages[-1][1][1], TutorAttachments.SHOT_SIDE, "a whole shot is as before")


# --- Immagini dal disco ---


func test_file_image_is_loaded_and_shrunk():
	var path := "user://test_capture_disk.png"
	_image(2000, 1000).save_png(path)
	_cap.add_file(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(path)
	var a := _captured()
	assert_eq(a.kind, "file")
	var img := Image.new()
	img.load_jpg_from_buffer(Marshalls.base64_to_raw(a.frames[0]))
	assert_eq(img.get_size(), Vector2i(1568, 784))


func test_unreadable_file_fails():
	_cap.add_file("/nessuna/parte/immagine.png")
	assert_signal_emitted_with_parameters(_cap, "failed", [TutorCapture.MSG_BAD_FILE])
	_cap.add_file("/tmp/documento.txt")
	assert_signal_emit_count(_cap, "failed", 2)


# --- Autoload ---


class Host:
	var calls := []
	func add_autoload_singleton(name: String, path: String) -> void:
		calls.append(["add", name, path])
	func remove_autoload_singleton(name: String) -> void:
		calls.append(["remove", name])


class Settings:
	var value: Variant = null
	func has_setting(name: String) -> bool:
		return value != null and name == "autoload/" + TutorProbeSetup.NAME
	func get_setting(name: String, default: Variant = null) -> Variant:
		return value if has_setting(name) else default


func test_autoload_is_added_when_missing_and_only_then():
	var host := Host.new()
	var s := Settings.new()
	assert_eq(TutorProbeSetup.ensure(host, s), TutorProbeSetup.ADDED)
	assert_eq(host.calls, [["add", "TutorGameProbe", "res://addons/godot_ai_teacher/runtime/tutor_game_probe.gd"]])
	s.value = "*" + TutorProbeSetup.PATH
	assert_eq(TutorProbeSetup.ensure(host, s), TutorProbeSetup.PRESENT)
	assert_eq(host.calls.size(), 1)


func test_autoload_is_removed_only_when_it_is_ours():
	var host := Host.new()
	var s := Settings.new()
	assert_false(TutorProbeSetup.remove(host, s))
	s.value = "*" + TutorProbeSetup.PATH
	assert_true(TutorProbeSetup.remove(host, s))
	assert_eq(host.calls, [["remove", "TutorGameProbe"]])


func test_a_name_taken_by_another_script_is_left_alone():
	var host := Host.new()
	var s := Settings.new()
	s.value = "*res://altro/mio_probe.gd"
	assert_eq(TutorProbeSetup.ensure(host, s), TutorProbeSetup.TAKEN)
	assert_false(TutorProbeSetup.remove(host, s))
	assert_eq(host.calls, [], "never touched")
	assert_ne(TutorProbeSetup.MSG_TAKEN, "")


func test_probe_and_editor_share_the_prefix():
	assert_eq(PROBE.CAPTURE, TutorCapture.CAPTURE)


func test_probe_path_exists():
	assert_true(ResourceLoader.exists(TutorProbeSetup.PATH))
