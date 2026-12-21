extends GutTest
## Allegati della domanda «Chiedi al tutor»: elenco in memoria (al massimo 5, un video
## conta uno), riduzione e codifica JPEG, descrizione per il modello, richieste con
## immagini per Anthropic e per i fornitori compatibili OpenAI, niente cache con allegati,
## fornitori e modelli che leggono immagini.

const SCHEMA := {"type": "object", "properties": {"text": {"type": "string"}}, "required": ["text"],
	"additionalProperties": false}
const IMG := {"media_type": "image/jpeg", "data": "QUJD"}
const IMG2 := {"media_type": "image/jpeg", "data": "REVG"}


func _image(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.6, 0.9))
	return img


func _shot(kind := "editor_shot") -> Dictionary:
	return TutorAttachments.make(kind, [_image(40, 20)])


# --- Elenco e limite ---


func test_at_most_five_attachments_and_a_video_counts_as_one():
	var list := TutorAttachments.new()
	var frames: Array[Image] = []
	for i in 10:
		frames.append(_image(30, 20))
	assert_true(list.add(TutorAttachments.make("game_video", frames)))
	assert_eq(list.count(), 1, "ten frames, one attachment")
	for i in 4:
		assert_true(list.add(_shot()))
	assert_eq(list.count(), 5)
	assert_true(list.is_full())
	assert_false(list.add(_shot()), "the sixth is refused")
	assert_eq(list.count(), 5)
	list.remove(0)
	assert_eq(list.count(), 4)
	assert_false(list.is_full())
	list.clear()
	assert_eq(list.count(), 0)


func test_empty_or_invalid_attachments_are_refused():
	var list := TutorAttachments.new()
	assert_false(list.add({}))
	assert_false(list.add(TutorAttachments.make("editor_shot", [])))
	assert_false(list.add(TutorAttachments.make("boh", [_image(4, 4)])))
	assert_eq(list.count(), 0)
	list.remove(3)  # fuori dall'elenco: niente errori
	assert_eq(list.count(), 0)


func test_video_keeps_at_most_ten_frames():
	var frames: Array[Image] = []
	for i in 14:
		frames.append(_image(8, 8))
	var a := TutorAttachments.make("editor_video", frames)
	assert_eq((a.frames as Array).size(), TutorAttachments.MAX_FRAMES)


# --- Dimensioni e codifica ---


func test_shrink_keeps_the_ratio_and_never_enlarges():
	var big := TutorAttachments.shrink(_image(3000, 1500), 1568)
	assert_eq(big.get_size(), Vector2i(1568, 784))
	var tall := TutorAttachments.shrink(_image(500, 2048), 1024)
	assert_eq(tall.get_size(), Vector2i(250, 1024))
	var small := TutorAttachments.shrink(_image(300, 200), 1568)
	assert_eq(small.get_size(), Vector2i(300, 200), "small images keep their size")


func test_shrink_does_not_touch_the_original():
	var src := _image(2000, 1000)
	TutorAttachments.shrink(src, 1000)
	assert_eq(src.get_size(), Vector2i(2000, 1000))


func test_screenshots_and_video_frames_have_their_own_long_edge():
	var shot := TutorAttachments.make("editor_shot", [_image(3200, 1600)])
	assert_eq(_decoded(shot.frames[0]).get_size(), Vector2i(1568, 784))
	var file := TutorAttachments.make("file", [_image(1600, 3200)])
	assert_eq(_decoded(file.frames[0]).get_size(), Vector2i(784, 1568))
	var frames: Array[Image] = [_image(2048, 1024)]
	var video := TutorAttachments.make("game_video", frames)
	assert_eq(_decoded(video.frames[0]).get_size(), Vector2i(1024, 512))


func test_frames_are_jpeg_in_base64():
	var a := _shot()
	var raw := Marshalls.base64_to_raw(a.frames[0])
	assert_eq(raw.slice(0, 3), PackedByteArray([0xFF, 0xD8, 0xFF]), "JPEG magic")
	assert_eq(TutorAttachments.images([a]), [{"media_type": "image/jpeg", "data": a.frames[0]}])


func test_already_encoded_jpeg_frames_are_accepted():
	# I fotogrammi del gioco arrivano già ridotti e codificati (PackedByteArray JPEG).
	var jpg := _image(64, 32).save_jpg_to_buffer(0.7)
	var a := TutorAttachments.make("game_shot", [jpg])
	assert_eq(Marshalls.base64_to_raw(a.frames[0]), jpg)
	assert_not_null(a.thumb)


func test_thumbnail_is_small():
	var a := TutorAttachments.make("editor_shot", [_image(1600, 900)])
	assert_true(a.thumb is Texture2D)
	assert_lte((a.thumb as Texture2D).get_height(), TutorAttachments.THUMB_SIDE)
	assert_lte((a.thumb as Texture2D).get_width(), TutorAttachments.THUMB_SIDE)


func _decoded(b64: String) -> Image:
	var img := Image.new()
	img.load_jpg_from_buffer(Marshalls.base64_to_raw(b64))
	return img


# --- Cosa riceve il modello ---


func test_images_flatten_in_attachment_order():
	var frames: Array[Image] = [_image(10, 10), _image(12, 10), _image(14, 10)]
	var a := _shot("game_shot")
	var v := TutorAttachments.make("editor_video", frames)
	var imgs := TutorAttachments.images([a, v])
	assert_eq(imgs.size(), 4)
	assert_eq(imgs[0].data, a.frames[0])
	assert_eq(imgs[3].data, v.frames[2])


func test_describe_names_each_image_in_order():
	var frames: Array[Image] = [_image(10, 10), _image(10, 10), _image(10, 10)]
	var text := TutorAttachments.describe([_shot("editor_shot"), TutorAttachments.make("game_video", frames),
		_shot("file")])
	assert_string_contains(text, "Immagine 1: screenshot dell'editor di Godot.")
	assert_string_contains(text, "Immagini 2-4: fotogrammi di un video del gioco in esecuzione, a 0,5 s di distanza, in ordine di tempo.")
	assert_string_contains(text, "Immagine 5: immagine scelta dalla persona dal disco.")
	assert_eq(TutorAttachments.describe([]), "")


func test_a_part_is_cut_before_the_reduction_and_the_model_is_told() -> void:
	var img := _image(3200, 1800)
	img.fill_rect(Rect2i(1000, 500, 1600, 800), Color.RED)
	var a := TutorAttachments.make_part("editor_shot", img, Rect2i(1000, 500, 1600, 800))
	assert_eq(a.kind, "editor_shot")
	assert_true(a.part)
	var out := _decoded(a.frames[0])
	assert_eq(out.get_size(), Vector2i(1568, 784), "cut at full resolution, then reduced")
	assert_gt(out.get_pixel(5, 5).r, 0.9)
	assert_lt(out.get_pixel(1560, 780).g, 0.1)
	var small := TutorAttachments.make_part("game_shot", img, Rect2i(0, 0, 100, 60))
	assert_eq(_decoded(small.frames[0]).get_size(), Vector2i(100, 60), "never enlarged")
	var text := TutorAttachments.describe([a, small, _shot("editor_shot")])
	assert_string_contains(text, "Immagine 1: screenshot dell'editor di Godot (solo una parte, ritagliata dalla persona: il resto non si vede).")
	assert_string_contains(text, "Immagine 2: screenshot del gioco in esecuzione (solo una parte")
	assert_string_contains(text, "Immagine 3: screenshot dell'editor di Godot.")
	assert_eq(TutorAttachments.make_part("editor_shot", img, Rect2i(4000, 0, 50, 50)), {}, "outside the image")


func test_one_frame_video_is_still_described_as_a_video():
	var frames: Array[Image] = [_image(10, 10)]
	var text := TutorAttachments.describe([TutorAttachments.make("editor_video", frames)])
	assert_string_contains(text, "Immagine 1: l'unico fotogramma di un video dell'editor di Godot.")


# --- Richieste con immagini ---


func test_anthropic_request_puts_image_blocks_before_the_text():
	var r := ClaudeClient.build_request("k", "claude-opus-5-5", "SYS", "USR", SCHEMA, [IMG, IMG2])
	var b: Dictionary = JSON.parse_string(r.body)
	assert_eq(b.messages, [{"role": "user", "content": [
		{"type": "image", "source": {"type": "base64", "media_type": "image/jpeg", "data": "QUJD"}},
		{"type": "image", "source": {"type": "base64", "media_type": "image/jpeg", "data": "REVG"}},
		{"type": "text", "text": "USR"}]}])


func test_compat_request_uses_image_url_data_urls_before_the_text():
	for id in ["openai", "deepseek", "gemini", "zai"]:
		var r := OpenAICompat.build_request(TutorProviders.entry(id), "k", "m", "SYS", "USR", SCHEMA, [IMG, IMG2])
		var b: Dictionary = JSON.parse_string(r.body)
		assert_eq(b.messages[1], {"role": "user", "content": [
			{"type": "image_url", "image_url": {"url": "data:image/jpeg;base64,QUJD"}},
			{"type": "image_url", "image_url": {"url": "data:image/jpeg;base64,REVG"}},
			{"type": "text", "text": "USR"}]}, id)
		assert_eq(b.messages[0].role, "system", id)


func test_without_images_the_requests_are_unchanged():
	assert_eq(ClaudeClient.build_request("k", "claude-opus-5-5", "S", "U", SCHEMA, []).body,
		ClaudeClient.build_request("k", "claude-opus-5-5", "S", "U", SCHEMA).body)
	var p := TutorProviders.entry("gemini")
	assert_eq(OpenAICompat.build_request(p, "k", "m", "S", "U", SCHEMA, []).body,
		OpenAICompat.build_request(p, "k", "m", "S", "U", SCHEMA).body)
	var b: Dictionary = JSON.parse_string(ClaudeClient.build_request("k", "claude-opus-5-5", "S", "U", SCHEMA).body)
	assert_eq(b.messages, [{"role": "user", "content": "U"}], "plain string content as before")


# --- Cache ---


const CACHE_PATH := "user://test_attachments_cache/responses.json"
var _sent := []
var _replies := []


func _transport(req: Dictionary, _handle = null) -> Array:
	_sent.append(req)
	return _replies.pop_front() if not _replies.is_empty() else [HTTPRequest.RESULT_CANT_CONNECT, 0, ""]


func _ok(text: String) -> Array:
	return [HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"stop_reason": "end_turn",
		"content": [{"type": "text", "text": text}]})]


func _client() -> ClaudeClient:
	for p in [CACHE_PATH, CACHE_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	_sent = []
	_replies = []
	var c := ClaudeClient.new()
	add_child_autofree(c)
	c.settings_reader = func(): return {"api_key": "k", "model": "claude-opus-5-5", "consent": true}
	c.transport = _transport
	c.cache = ResponseCache.new(CACHE_PATH)
	return c


func after_all() -> void:
	for p in [CACHE_PATH, CACHE_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(CACHE_PATH.get_base_dir())


func test_ask_with_images_neither_reads_nor_writes_the_cache():
	var c := _client()
	_replies = [_ok('{"text":"senza"}'), _ok('{"text":"con"}'), _ok('{"text":"ancora con"}')]
	var r0: Dictionary = await c.ask("s", "u", SCHEMA)
	assert_eq(c.cache.size(), 1)
	var r1: Dictionary = await c.ask("s", "u", SCHEMA, true, [IMG])
	assert_true(r1.ok); assert_eq(r1.data.text, "con"); assert_false(r1.get("cached", false))
	assert_eq(r1.get("key", ""), "", "nothing to forget: it was never stored")
	var r2: Dictionary = await c.ask("s", "u", SCHEMA, true, [IMG])
	assert_eq(r2.data.text, "ancora con")
	assert_eq(_sent.size(), 3)
	assert_eq(c.cache.size(), 1, "only the answer without images")
	var again: Dictionary = await c.ask("s", "u", SCHEMA)
	assert_true(again.cached); assert_eq(again.data.text, "senza"); assert_eq(r0.key, again.key)


func test_images_reach_the_transport_and_never_the_cache_file():
	var c := _client()
	_replies = [_ok('{"text":"vista"}')]
	await c.ask("s", "u", SCHEMA, true, [IMG])
	assert_string_contains(_sent[0].body, "QUJD")
	c.cache.flush()
	if FileAccess.file_exists(CACHE_PATH):
		assert_false(FileAccess.get_file_as_string(CACHE_PATH).contains("QUJD"))


# --- Fornitori che leggono immagini ---


func test_vision_table_follows_the_documentation():
	for m in TutorProviders.entry("anthropic").models:
		assert_eq(TutorProviders.reads_images("anthropic", m), TutorProviders.VISION_YES, m)
	for m in TutorProviders.entry("openai").models:
		assert_eq(TutorProviders.reads_images("openai", m), TutorProviders.VISION_YES, m)
	for m in TutorProviders.entry("gemini").models:
		assert_eq(TutorProviders.reads_images("gemini", m), TutorProviders.VISION_YES, m)
	assert_eq(TutorProviders.reads_images("deepseek", "deepseek-flash"), TutorProviders.VISION_YES)
	assert_eq(TutorProviders.reads_images("deepseek", "deepseek-v4-pro"), TutorProviders.VISION_NO)
	assert_eq(TutorProviders.reads_images("zai", "glm-5.4"), TutorProviders.VISION_YES)
	assert_eq(TutorProviders.reads_images("zai", "glm-5.3-flash"), TutorProviders.VISION_YES)
	assert_eq(TutorProviders.reads_images("zai", "glm-5.3"), TutorProviders.VISION_NO)


func test_every_suggested_model_has_a_vision_entry():
	for id in TutorProviders.ids():
		var p := TutorProviders.entry(id)
		for m in p.models:
			assert_true((p.vision as Dictionary).has(m), "%s %s" % [id, m])


func test_vision_of_hand_written_and_empty_models():
	assert_eq(TutorProviders.reads_images("zai", "glm-9-sconosciuto"), TutorProviders.VISION_UNKNOWN)
	assert_eq(TutorProviders.reads_images("deepseek", " DeepSeek-V4-Pro "), TutorProviders.VISION_NO, "trimmed, any case")
	assert_eq(TutorProviders.reads_images("deepseek", ""), TutorProviders.VISION_NO, "empty: the default model (v4-pro)")
	assert_eq(TutorProviders.reads_images("boh", "claude-opus-5-5"), TutorProviders.VISION_YES, "unknown id: Anthropic")


# --- Trasparenza e interpolazione ---


func test_transparent_png_is_flattened_on_white_before_jpeg():
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 0, 0, 0))  # rosso del tutto trasparente
	img.fill_rect(Rect2i(0, 0, 16, 32), Color(0, 0, 1, 1))  # metà sinistra blu opaca
	var a := TutorAttachments.make("file", [img])
	var out := _decoded(a.frames[0])
	var c := out.get_pixel(28, 16)
	assert_gt(c.r, 0.9); assert_gt(c.g, 0.9); assert_gt(c.b, 0.9)
	assert_gt(out.get_pixel(4, 16).b, 0.8, "opaque parts keep their colour")


func test_flatten_leaves_opaque_images_alone():
	var img := _image(8, 8)
	assert_eq(TutorAttachments.flatten(img).get_pixel(3, 3), img.get_pixel(3, 3))


func test_video_frames_use_a_light_interpolation():
	assert_eq(TutorAttachments.interpolation("game_video"), Image.INTERPOLATE_BILINEAR)
	assert_eq(TutorAttachments.interpolation("editor_video"), Image.INTERPOLATE_BILINEAR)
	assert_eq(TutorAttachments.interpolation("editor_shot"), Image.INTERPOLATE_LANCZOS)
	assert_eq(TutorAttachments.interpolation("file"), Image.INTERPOLATE_LANCZOS)
	var probe := preload("res://addons/godot_ai_teacher/runtime/tutor_game_probe.gd")
	assert_eq(probe.FRAME_INTERPOLATION, Image.INTERPOLATE_BILINEAR)
	assert_eq(probe.SHOT_INTERPOLATION, Image.INTERPOLATE_LANCZOS)
