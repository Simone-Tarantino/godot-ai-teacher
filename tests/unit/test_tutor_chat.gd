extends GutTest
## La chat di «Chiedi al tutor»: la cronologia che va al modello (ruoli alternati,
## fotografia solo nell'ultimo messaggio, tetto delle immagini, riepilogo della
## compattazione), la soglia di compattazione e il salvataggio su disco
## (ChatStore) in una cartella temporanea, mai quella del progetto.

const T0 := 1765400000

var dir := ""


func before_each() -> void:
	dir = OS.get_temp_dir().path_join("gait_chats_%d_%d" % [Time.get_ticks_usec(), randi()])


func after_each() -> void:
	if dir != "" and DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)


func _image() -> Image:
	var img := Image.create(20, 10, false, Image.FORMAT_RGBA8)
	img.fill(Color.ORANGE)
	return img


func _shot(kind := "editor_shot") -> Dictionary:
	return TutorAttachments.make(kind, [_image()])


func _video(frames: int) -> Dictionary:
	var list: Array = []
	for i in frames:
		var img := Image.create(20, 10, false, Image.FORMAT_RGBA8)
		img.fill(Color(float(i) / frames, 0.5, 0.2))
		list.append(img)
	return TutorAttachments.make("game_video", list)


func _answer(title := "Il nodo Sprite2D") -> Dictionary:
	return {"title": title, "summary": "Mostra un'immagine.", "points": ["Uno.", "Due."], "try_it": ""}


func _chat(exchanges: int) -> TutorChat:
	var c := TutorChat.create(T0)
	for i in exchanges:
		c.add_exchange("Domanda %d" % i, [], _answer("Risposta %d" % i), T0 + i)
	return c


# --- Cronologia per il modello ---


func test_a_new_chat_has_no_history() -> void:
	var c := TutorChat.create(T0)
	assert_true(c.is_empty())
	assert_eq(c.history(), [])
	assert_eq(c.title, "")
	assert_true(c.id != "")


func test_history_alternates_user_and_assistant_starting_with_the_user() -> void:
	var c := _chat(3)
	var h := c.history()
	assert_eq(h.size(), 6)
	for i in h.size():
		assert_eq(h[i].role, "user" if i % 2 == 0 else "assistant", str(i))
	assert_eq(h[0].text, TutorPrompts.history_user("Domanda 0", ""))
	assert_eq(JSON.parse_string(h[1].text), _answer("Risposta 0"), "past answers travel as their JSON text")


func test_old_questions_carry_neither_snapshot_nor_step_nor_rules() -> void:
	var h := _chat(2).history()
	for m in h:
		assert_false(m.text.contains("<snapshot>"))
		assert_false(m.text.contains("<current_step>"))
		assert_false(m.text.contains("Compito: domanda libera"))
		assert_false(m.text.contains("<editor_elements>"))


func test_the_title_comes_from_the_first_answer() -> void:
	var c := TutorChat.create(T0)
	c.add_exchange("Cos'è?", [], _answer("Il pannello [[scene_dock|Scene]] e **altro**"), T0)
	c.add_exchange("E poi?", [], _answer("Altro titolo"), T0 + 5)
	assert_eq(c.title, "Il pannello Scene e altro")
	assert_eq(c.updated, T0 + 5)
	assert_eq(c.created, T0)


func test_images_stay_in_their_turn_with_the_attachment_note() -> void:
	var c := TutorChat.create(T0)
	var att := _shot()
	c.add_exchange("Cosa vedi?", [att], _answer(), T0)
	var h := c.history()
	assert_eq(h[0].images, TutorAttachments.images([att]))
	assert_string_contains(h[0].text, TutorAttachments.describe([att]))
	assert_eq(h[1].images, [])


func test_at_most_twenty_images_the_oldest_go_first() -> void:
	var c := TutorChat.create(T0)
	c.add_exchange("uno", [_video(8)], _answer(), T0)
	c.add_exchange("due", [_video(8)], _answer(), T0 + 1)
	c.add_exchange("tre", [_video(8)], _answer(), T0 + 2)
	var h := c.history()
	assert_eq(h[0].images, [], "the oldest turn loses its images")
	assert_eq(h[2].images.size(), 8)
	assert_eq(h[4].images.size(), 8)
	assert_string_contains(h[0].text, "[allegati non più disponibili: 1 video del gioco]")
	assert_false(h[0].text.contains(TutorAttachments.DESCRIBE_HEAD))
	# Il messaggio nuovo conta: con 5 immagini nuove ne restano 15 per la cronologia.
	h = c.history(5)
	assert_eq(h[2].images, [], "older than the one that does not fit: dropped too")
	assert_eq(h[4].images.size(), 8)
	var total := 0
	for m in c.history(5):
		total += m.images.size()
	assert_lte(total + 5, TutorChat.MAX_IMAGES)


func test_a_part_is_still_a_part_in_a_saved_chat() -> void:
	var img := Image.create(40, 20, false, Image.FORMAT_RGB8)
	var part := Rect2i(0, 0, 20, 10)
	var c := TutorChat.create(1)
	c.add_exchange("Cos'è?", [TutorAttachments.make_part("editor_shot", img, part),
		TutorAttachments.make("editor_shot", [img]), TutorAttachments.make_part("game_shot", img, part),
		TutorAttachments.make_part("game_shot", img, part)], {"title": "T"}, 1)
	var saved := JSON.stringify(c.to_dict())
	assert_false(saved.contains("_images"), "no images on disk")
	var back := TutorChat.from_dict(JSON.parse_string(saved))
	assert_eq(back.messages[0].attachments, ["editor_part", "editor_shot", "game_part", "game_part"])
	var label := "1 parte di uno screenshot dell'editor, 1 screenshot dell'editor, 2 parti di screenshot del gioco"
	assert_eq(TutorAttachments.label_of(back.messages[0].attachments), label)
	assert_string_contains(back.history()[0].text, "[allegati non più disponibili: %s]" % label)


func test_unavailable_attachments_are_described_by_kind() -> void:
	assert_eq(TutorAttachments.label_of(["editor_shot", "file", "file", "game_video"]),
		"1 screenshot dell'editor, 2 immagini dal disco, 1 video del gioco")
	assert_eq(TutorAttachments.unavailable_note(["editor_shot"]), "[allegati non più disponibili: 1 screenshot dell'editor]")
	assert_eq(TutorAttachments.unavailable_note([]), "")


# --- Compattazione ---


func test_compaction_is_needed_only_past_the_threshold_with_old_turns() -> void:
	var c := _chat(TutorChat.KEEP_EXCHANGES + 2)
	c.compact_at = 100000
	assert_false(c.needs_compaction())
	c.compact_at = 10
	assert_true(c.needs_compaction())
	var few := _chat(TutorChat.KEEP_EXCHANGES)
	few.compact_at = 10
	assert_false(few.needs_compaction(), "only the turns that stay whole: nothing to compact")


func test_the_default_threshold_is_a_prudent_number_of_characters() -> void:
	assert_eq(TutorChat.COMPACT_AT, 24000)
	assert_eq(TutorChat.KEEP_EXCHANGES, 3)
	assert_eq(TutorChat.MAX_IMAGES, 20)


func test_after_compaction_the_summary_opens_the_first_kept_question() -> void:
	var c := _chat(5)
	var until := c.compactable_until()
	assert_eq(until, (5 - TutorChat.KEEP_EXCHANGES) * 2)
	assert_eq(c.to_compact().size(), until)
	c.apply_summary("La persona ha chiesto di Sprite2D.", until)
	assert_eq(c.compacted, until)
	var h := c.history()
	assert_eq(h.size(), TutorChat.KEEP_EXCHANGES * 2, "only the summary and the kept turns")
	assert_eq(h[0].role, "user")
	assert_true(h[0].text.begins_with(TutorPrompts.summary_block("La persona ha chiesto di Sprite2D.")))
	assert_string_contains(h[0].text, TutorPrompts.history_user("Domanda 2", ""))
	for i in h.size():
		assert_eq(h[i].role, "user" if i % 2 == 0 else "assistant")
	assert_eq(c.messages.size(), 10, "the screen keeps everything")


func test_compaction_drops_the_images_of_the_compacted_turns_but_keeps_the_thumbnails() -> void:
	var c := TutorChat.create(T0)
	c.add_exchange("uno", [_shot()], _answer(), T0)
	for i in 3:
		c.add_exchange("x", [], _answer(), T0)
	c.apply_summary("riassunto", c.compactable_until())
	assert_false(c.messages[0].has("_images"))
	assert_eq(c.messages[0]._thumbs.size(), 1, "the screen still shows what was attached")


func test_manual_compaction_keeps_only_the_last_exchange() -> void:
	var c := _chat(2)
	assert_eq(c.compactable_until(TutorChat.KEEP_MANUAL), 2)
	assert_eq(_chat(1).compactable_until(TutorChat.KEEP_MANUAL), 0)


func test_a_second_compaction_starts_from_the_first() -> void:
	var c := _chat(6)
	c.apply_summary("primo", 4)
	assert_eq(c.to_compact().size(), c.compactable_until() - 4)
	assert_eq(c.to_compact()[0].text, "Domanda 2")


func test_history_chars_estimates_what_is_sent() -> void:
	var c := _chat(2)
	var n := 0
	for m in c.history():
		n += m.text.length()
	assert_eq(c.history_chars(), n)


# --- Messaggi per il modello ---


func test_a_follow_up_question_says_it_continues_a_conversation() -> void:
	var first := TutorPrompts.question_user("Cos'è?", {}, {}, "", false)
	var next := TutorPrompts.question_user("Cos'è?", {}, {}, "", false, true)
	assert_false(first.contains(TutorPrompts.CHAT_NOTE), "the first question is the same as before (same cache key)")
	assert_string_contains(next, TutorPrompts.CHAT_NOTE)
	assert_lt(next.find(TutorPrompts.CHAT_NOTE), next.find("<question>"))
	assert_string_contains(next, "<snapshot>")


func test_summary_request_has_its_own_job_and_schema() -> void:
	var c := _chat(4)
	var u := TutorPrompts.chat_summary_user("prima", c.to_compact())
	assert_true(u.begins_with("Compito: riassumi"))
	assert_string_contains(u, "<previous_summary>")
	assert_string_contains(u, "<conversation>")
	assert_string_contains(u, "Domanda 0")
	assert_string_contains(u, "Risposta 0")
	assert_false(TutorPrompts.chat_summary_user("", c.to_compact()).contains("<previous_summary>"))
	assert_eq(StepSchema.chat_summary_schema(), {"type": "object", "properties": {"summary": {"type": "string"}},
		"required": ["summary"], "additionalProperties": false})
	assert_eq(StepSchema.validate_chat_summary({"summary": "ok"}), [] as Array[String])
	assert_false(StepSchema.validate_chat_summary({"summary": ""}).is_empty())
	assert_false(StepSchema.validate_chat_summary({"summary": "x".repeat(StepSchema.MAX_CHAT_SUMMARY_CHARS + 1)}).is_empty())


func test_the_system_prompt_does_not_mention_chats() -> void:
	var sys := TutorPrompts.system_prompt("beginner", false)
	assert_false(sys.contains("chat_summary"))
	assert_false(sys.contains("conversazione"))


# --- Salvataggio ---


func test_save_and_load_round_trip_without_images() -> void:
	var c := TutorChat.create(T0)
	c.add_exchange("Cosa vedi?", [_shot(), _shot("file")], _answer(), T0 + 1)
	c.add_exchange("E qui?", [], _answer("Due"), T0 + 2)
	c.apply_summary("riassunto", 2)
	assert_eq(ChatStore.save(c, dir), OK)
	var text := FileAccess.get_file_as_string(dir.path_join(c.id + ".json"))
	assert_false(text.contains(str(TutorAttachments.images([_shot()])[0].data)), "no image data on disk")
	assert_false(text.contains("_images"))
	assert_false(text.contains("_thumbs"))
	var back := ChatStore.load_chat(c.id, dir)
	assert_not_null(back)
	assert_eq(back.id, c.id)
	assert_eq(back.title, c.title)
	assert_eq(back.summary, "riassunto")
	assert_eq(back.compacted, 2)
	assert_eq(back.created, T0)
	assert_eq(back.updated, T0 + 2)
	assert_eq(back.messages.size(), 4)
	assert_eq(back.messages[0].attachments, ["editor_shot", "file"])
	assert_eq(back.messages[1].data, _answer())


func test_a_reloaded_chat_sends_a_note_instead_of_the_images() -> void:
	var c := TutorChat.create(T0)
	c.add_exchange("Cosa vedi?", [_shot()], _answer(), T0)
	ChatStore.save(c, dir)
	var h := ChatStore.load_chat(c.id, dir).history()
	assert_eq(h[0].images, [])
	assert_string_contains(h[0].text, "[allegati non più disponibili: 1 screenshot dell'editor]")


func test_the_folder_keeps_chats_out_of_git_and_of_the_import() -> void:
	ChatStore.save(_chat(1), dir)
	assert_eq(FileAccess.get_file_as_string(dir.path_join(".gitignore")).strip_edges(), "*")
	assert_true(FileAccess.file_exists(dir.path_join(".gdignore")))


func test_list_is_newest_first_with_title_and_date() -> void:
	var a := _chat(1)
	a.updated = T0 + 10
	var b := TutorChat.create(T0 + 1)
	b.add_exchange("x", [], _answer("Seconda"), T0 + 20)
	ChatStore.save(a, dir)
	ChatStore.save(b, dir)
	var list := ChatStore.list(dir)
	assert_eq(list.size(), 2)
	assert_eq(list[0], {"id": b.id, "title": "Seconda", "updated": T0 + 20})
	assert_eq(list[1].id, a.id)
	assert_eq(ChatStore.latest(dir).id, b.id)


func test_no_more_than_fifty_chats_the_oldest_goes() -> void:
	var first := ""
	for i in ChatStore.MAX_CHATS + 1:
		var c := TutorChat.create(T0 + i)
		c.add_exchange("q", [], _answer(), T0 + i)
		if i == 0:
			first = c.id
		assert_eq(ChatStore.save(c, dir), OK)
	var list := ChatStore.list(dir)
	assert_eq(list.size(), ChatStore.MAX_CHATS)
	assert_false(list.any(func(e: Dictionary) -> bool: return e.id == first))
	assert_false(FileAccess.file_exists(dir.path_join(first + ".json")))


func test_unreadable_or_unknown_files_are_ignored() -> void:
	ChatStore.save(_chat(1), dir)
	DirAccess.make_dir_recursive_absolute(dir)
	for pair in [["rotto", "{non json"], ["futuro", JSON.stringify({"version": 99, "id": "futuro", "messages": []})],
			["dispari", JSON.stringify({"version": 1, "id": "dispari", "messages": [{"role": "user", "text": "x"}]})],
			["lista", "[]"]]:
		var f := FileAccess.open(dir.path_join(pair[0] + ".json"), FileAccess.WRITE)
		f.store_string(pair[1])
		f.close()
	assert_eq(ChatStore.list(dir).size(), 1)
	for id in ["rotto", "futuro", "dispari", "lista", "manca"]:
		assert_null(ChatStore.load_chat(id, dir), id)


func test_ids_cannot_leave_the_folder() -> void:
	assert_null(ChatStore.load_chat("../progress", dir))
	assert_false(ChatStore.valid_id("../x"))
	assert_false(ChatStore.valid_id(""))
	assert_true(ChatStore.valid_id(TutorChat.create(T0).id))


func test_remove_deletes_the_file() -> void:
	var c := _chat(1)
	ChatStore.save(c, dir)
	ChatStore.remove(c.id, dir)
	assert_eq(ChatStore.list(dir), [])
	assert_null(ChatStore.latest(dir))


func test_saving_twice_replaces_the_file_and_leaves_no_temp() -> void:
	var c := _chat(1)
	ChatStore.save(c, dir)
	c.add_exchange("altra", [], _answer(), T0 + 9)
	assert_eq(ChatStore.save(c, dir), OK)
	assert_eq(ChatStore.load_chat(c.id, dir).messages.size(), 4)
	for f in DirAccess.get_files_at(dir):
		assert_false(f.ends_with(".tmp"), f)


func test_the_default_folder_is_next_to_the_tutorial_progress() -> void:
	assert_eq(ChatStore.DEFAULT_DIR, "res://.godot_ai_teacher/chats")
	assert_eq(ChatStore.DEFAULT_DIR.get_base_dir(), ProgressStore.DEFAULT_PATH.get_base_dir())


func test_a_compacted_index_past_the_last_exchange_is_clamped() -> void:
	var d := _chat(2).to_dict()
	d.compacted = 99
	d.summary = "s"
	var c := TutorChat.from_dict(d)
	assert_eq(c.compacted, 2, "the last exchange always stays whole")
	assert_true(c.history()[0].text.begins_with(TutorPrompts.summary_block("s")))



# --- Correzioni dalla revisione ---


func test_without_vision_the_history_carries_notes_instead_of_images() -> void:
	var c := TutorChat.create(T0)
	c.add_exchange("Cosa vedi?", [_shot()], _answer(), T0)
	var h := c.history(0, false)
	assert_eq(h[0].images, [])
	assert_string_contains(h[0].text, "[allegati non più disponibili: 1 screenshot dell'editor]")
	assert_eq(c.history()[0].images.size(), 1, "kept in memory: a model with vision gets them again")


func test_turns_that_can_never_be_sent_again_free_their_images_not_their_thumbnails() -> void:
	var c := TutorChat.create(T0)
	c.add_exchange("uno", [_video(8)], _answer(), T0)
	c.add_exchange("due", [_video(8)], _answer(), T0 + 1)
	assert_eq(c.messages[0]._images.size(), 8, "still fits")
	c.add_exchange("tre", [_video(8)], _answer(), T0 + 2)
	assert_false(c.messages[0].has("_images"), "8 + 8 newer images leave no room for it, ever")
	assert_eq(c.messages[0]._thumbs.size(), 1)
	assert_eq(c.messages[2]._images.size(), 8)


func test_an_odd_compacted_index_is_realigned_and_no_summary_means_none() -> void:
	var d := _chat(4).to_dict()
	d.compacted = 3
	d.summary = "s"
	assert_eq(TutorChat.from_dict(d).compacted, 2)
	d.compacted = 4
	d.summary = ""
	assert_eq(TutorChat.from_dict(d).compacted, 0)


func test_the_new_message_alone_never_passes_twenty_images() -> void:
	var five: Array = []
	for i in 5:
		five.append(_video(10))
	var fitted := TutorAttachments.fit(five, TutorChat.MAX_IMAGES)
	assert_eq(TutorAttachments.images(fitted).size(), 20)
	for a in fitted:
		assert_eq(a.frames.size(), 4)
		assert_eq(a.of, 10)
	# Fotogrammi distribuiti su tutto il video: il primo e l'ultimo ci sono.
	assert_eq(fitted[0].frames[0], five[0].frames[0])
	assert_eq(fitted[0].frames[1], five[0].frames[3], "evenly spread: 0, 3, 6, 9")
	assert_eq(fitted[0].frames[-1], five[0].frames[-1])
	var note := TutorAttachments.describe(fitted)
	assert_string_contains(note, "4 fotogrammi")
	assert_string_contains(note, "dei 10 registrati")
	assert_false(note.contains("0,5 s"), "no longer half a second apart")
	var shots := [_shot(), _video(10), _video(10)]
	var mixed := TutorAttachments.fit(shots, TutorChat.MAX_IMAGES)
	assert_eq(TutorAttachments.images(mixed).size(), 20)
	assert_eq(mixed[0], shots[0], "screenshots stay as they are")
	var small := [_video(10)]
	assert_eq(TutorAttachments.fit(small, 20)[0], small[0], "within the cap: untouched")
	assert_false(TutorAttachments.describe(small).contains("registrati"))


func test_a_save_interrupted_before_the_rename_is_recovered() -> void:
	var c := _chat(1)
	ChatStore.save(c, dir)
	var path := ChatStore.path_of(c.id, dir)
	DirAccess.rename_absolute(path, path + ".tmp")
	var back := ChatStore.load_chat(c.id, dir)
	assert_not_null(back)
	assert_true(FileAccess.file_exists(path), "the temp becomes the file again")
	assert_false(FileAccess.file_exists(path + ".tmp"))
	DirAccess.rename_absolute(path, path + ".tmp")
	assert_eq(ChatStore.list(dir).size(), 1, "listed too")


func test_saving_below_the_limit_reads_no_other_chat() -> void:
	ChatStore.save(_chat(1), dir)
	var f := FileAccess.open(dir.path_join("rotta.json"), FileAccess.WRITE)
	f.store_string("{non json")
	f.close()
	var before := ChatStore.reads
	ChatStore.save(_chat(1), dir)
	assert_eq(ChatStore.reads, before, "no chat parsed just to save one")
