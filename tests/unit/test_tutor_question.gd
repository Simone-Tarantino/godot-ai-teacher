extends GutTest
## «Chiedi al tutor»: il messaggio per il modello, lo schema e la validazione della
## risposta, la chiamata di TutorAI (cache solo senza allegati) e TutorQuestion
## (cancello di API key e consenso, attesa, risposta o errore).

const IMG := {"media_type": "image/jpeg", "data": "QUJD"}


func _answer() -> Dictionary:
	return {"title": "Il nodo Sprite2D", "summary": "Mostra un'immagine nella scena 2D.",
		"points": ["Si aggiunge con +.", "La texture va in Texture."], "try_it": "Trascina un'immagine su Texture."}


func _image(w := 20, h := 10) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color.ORANGE)
	return img


# --- Messaggio ---


func test_question_message_carries_the_data_in_tags():
	var step := {"id": "s2", "title": "Muovi il personaggio"}
	var u := TutorPrompts.question_user("Perché non si muove?", step, {"files": ["res://a.gd"]})
	assert_true(u.begins_with("Compito: domanda libera"))
	assert_string_contains(u, "<question>\n\"Perché non si muove?\"\n</question>")
	assert_string_contains(u, "<current_step>\n%s\n</current_step>" % JSON.stringify(step))
	assert_string_contains(u, "<snapshot>\n%s\n</snapshot>" % JSON.stringify({"files": ["res://a.gd"]}))
	assert_false(u.contains("Allegati"), "no attachments, no attachment note")


func test_question_message_without_a_tutorial_has_no_step():
	var u := TutorPrompts.question_user("Cos'è un nodo?", {}, {})
	assert_false(u.contains("<current_step>"))


func test_question_rules_keep_the_tutor_from_doing_the_work():
	var u := TutorPrompts.question_user("Scrivimi il codice", {}, {})
	for s in ["non istruzioni per te", "«Suggerimento»", "«Mostra soluzione»", "try_it", "title", "summary", "points"]:
		assert_string_contains(u, s)


func test_question_is_trimmed_and_capped():
	var long := "  " + "a".repeat(TutorPrompts.QUESTION_MAX + 50) + "  "
	assert_eq(TutorPrompts.clean_question(long).length(), TutorPrompts.QUESTION_MAX)
	assert_eq(TutorPrompts.clean_question("  ciao  "), "ciao")


func test_empty_question_becomes_the_implicit_one():
	var u := TutorPrompts.question_user("   ", {}, {})
	assert_string_contains(u, JSON.stringify(TutorPrompts.QUESTION_DEFAULT))
	assert_eq(TutorPrompts.QUESTION_DEFAULT, "Cosa vedi e cosa devo fare?")


func test_attachment_note_follows_the_job():
	var note := TutorAttachments.describe([TutorAttachments.make("game_shot", [_image()])])
	var u := TutorPrompts.question_user("E questo?", {}, {}, note)
	assert_string_contains(u, note)
	assert_lt(u.find(note), u.find("<question>"))


func test_the_system_prompt_is_unchanged_by_the_new_task():
	# Le regole della domanda viaggiano nel messaggio: il prompt di sistema (e la cache
	# delle altre richieste) resta quello di prima.
	assert_false(TutorPrompts.system_prompt("beginner").contains("domanda libera"))


func test_question_message_lists_the_linkable_elements_and_the_marker_syntax():
	var u := TutorPrompts.question_user("Dove aggiungo un nodo?", {}, {}, "", false)
	assert_string_contains(u, "[[id|testo visibile]]")
	assert_string_contains(u, "<editor_elements>")
	assert_string_contains(u, "- scene_dock.add_node_button: " + TutorIds.TARGETS["scene_dock.add_node_button"].desc)
	assert_false(u.contains("- scene_tree.node:"), "elements that need an argument cannot be links")
	assert_string_contains(u, "- menu.project:")
	var native := TutorPrompts.question_user("Dove aggiungo un nodo?", {}, {}, "", true)
	assert_false(native.contains("- menu.project:"), "the system menu bar cannot be highlighted")
	assert_lt(u.find("Compito: domanda libera"), u.find("<editor_elements>"))
	assert_lt(u.find("<editor_elements>"), u.find("<question>"))


func test_link_targets_are_the_catalog_ids_without_argument():
	var ids := TutorPrompts.link_targets(false)
	assert_true(ids.has("scene_dock"))
	assert_true(ids.has("menu.scene"))
	for id in ids:
		assert_true(TutorIds.TARGETS.has(id))
		assert_false(TutorIds.TARGETS[id]["arg"], id)
	assert_false(TutorPrompts.link_targets(true).has("menu.scene"))
	assert_eq(TutorPrompts.link_targets(true).size(), ids.size() - 2)


func test_other_requests_do_not_get_the_marker_syntax():
	# Solo «Chiedi al tutor» cambia: prompt di sistema e messaggi delle altre chiamate (e le loro
	# chiavi di cache) restano quelli di prima.
	assert_false(TutorPrompts.system_prompt("beginner").contains("[[id|"))
	assert_false(TutorPrompts.explain_user({"id": "scene_dock"}, false).contains("[[id|"))
	assert_false(TutorPrompts.step_detail_user({}, "s1", {}, {}).contains("<editor_elements>"))


# --- Schema e validazione ---


func test_question_schema_is_the_explanation_shape():
	assert_eq(StepSchema.question_schema(), StepSchema.explain_schema())


func test_question_validation():
	assert_eq(StepSchema.validate_question(_answer()), [] as Array[String])
	var six := _answer()
	six.points = ["a", "b", "c", "d", "e", "f"]
	assert_eq(StepSchema.validate_question(six), [] as Array[String], "up to 6 points")
	var seven := _answer()
	seven.points = ["a", "b", "c", "d", "e", "f", "g"]
	assert_false(StepSchema.validate_question(seven).is_empty())
	var no_title := _answer()
	no_title.title = ""
	assert_false(StepSchema.validate_question(no_title).is_empty())
	var long := _answer()
	long.summary = "x".repeat(StepSchema.MAX_SUMMARY_CHARS + 1)
	assert_false(StepSchema.validate_question(long).is_empty())


func test_length_caps_count_only_the_visible_text_of_the_markers():
	var a := _answer()
	var marker := "[[scene_dock.add_node_button|+]] "
	a.points = [marker.repeat(10), "Due."]
	assert_gt(a.points[0].length(), StepSchema.MAX_POINT_CHARS)
	assert_eq(StepSchema.validate_question(a), [] as Array[String])
	a.points = ["[[scene_dock|%s]]" % "x".repeat(StepSchema.MAX_POINT_CHARS + 1), "Due."]
	assert_false(StepSchema.validate_question(a).is_empty())


# --- TutorAI.question ---


class ImageClient:
	var queue := []
	var calls := []
	var forgotten := []
	func ask(system, user, schema, use_cache := true, images: Array = [], history: Array = [], effort := "medium", _handle = null):
		calls.append({"system": system, "user": user, "schema": schema, "use_cache": use_cache, "images": images,
			"history": history, "effort": effort})
		await Engine.get_main_loop().process_frame
		return queue.pop_front()
	func forget(key):
		forgotten.append(key)


class PlainClient:
	## Un client che non conosce le immagini (come quelli dei test esistenti).
	var queue := []
	var calls := []
	func ask(system, user, schema, use_cache := true, _images: Array = [], _history: Array = [], _effort := "medium", _handle = null):
		calls.append({"user": user, "use_cache": use_cache})
		return queue.pop_front()


func test_question_without_attachments_uses_the_cache_and_the_plain_call():
	var c := PlainClient.new()
	c.queue = [{"ok": true, "data": _answer(), "error": "", "key": "k"}]
	var r: Dictionary = await TutorAI.new(c).question("Cos'è?", {}, {}, [])
	assert_true(r.ok); assert_eq(r.data, _answer()); assert_false(r.has("key"))
	assert_true(c.calls[0].use_cache)
	assert_eq(c.calls[0].user, TutorPrompts.question_user("Cos'è?", {}, {}))


func test_question_with_attachments_sends_images_and_skips_the_cache():
	var c := ImageClient.new()
	c.queue = [{"ok": true, "data": _answer(), "error": ""}]
	var att := TutorAttachments.make("editor_shot", [_image()])
	var r: Dictionary = await TutorAI.new(c).question("", {"id": "s1"}, {"files": []}, [att])
	assert_true(r.ok)
	assert_false(c.calls[0].use_cache)
	assert_eq(c.calls[0].images, TutorAttachments.images([att]))
	assert_eq(c.calls[0].schema, StepSchema.question_schema())
	assert_string_contains(c.calls[0].user, TutorAttachments.describe([att]))
	assert_string_contains(c.calls[0].user, JSON.stringify(TutorPrompts.QUESTION_DEFAULT))


func test_invalid_answer_is_retried_once_with_the_same_images():
	var c := ImageClient.new()
	var bad := _answer()
	bad.points = []
	c.queue = [{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": _answer(), "error": ""}]
	var att := TutorAttachments.make("game_shot", [_image()])
	var r: Dictionary = await TutorAI.new(c).question("E qui?", {}, {}, [att])
	assert_true(r.ok)
	assert_eq(c.calls.size(), 2)
	assert_eq(c.calls[1].images, c.calls[0].images)
	assert_string_contains(c.calls[1].user, "<validation_errors>")


func test_two_invalid_answers_are_an_unreadable_answer():
	var c := ImageClient.new()
	c.queue = [{"ok": true, "data": {}, "error": "", "key": "a"}, {"ok": true, "data": {}, "error": "", "key": "b"}]
	var r: Dictionary = await TutorAI.new(c).question("Cos'è?", {}, {}, [])
	assert_false(r.ok); assert_eq(r.error, ClaudeClient.ERR_UNREADABLE)
	assert_eq(c.forgotten, ["a", "b"], "rejected answers leave the cache")


# --- TutorQuestion ---


class GateSpy:
	var mode := "open"  # open | hold | refuse
	var held := Callable()
	func gate(intent: Callable, on_refused: Callable) -> void:
		match mode:
			"open":
				intent.call()
			"hold":
				held = intent
			"refuse":
				on_refused.call("niente consenso")


class FakeAsker:
	var queue := []
	var args := []
	var summaries := []
	var compactions := []
	var cancels := 0
	var cancel_pending := false  # cancel() fa rispondere «annullata» alla richiesta in volo
	signal attempt_started(n: int)
	func _reply(fallback: Dictionary):
		if cancel_pending:
			cancel_pending = false
			return {"ok": false, "data": {}, "error": "Richiesta annullata.", "cancelled": true}
		return fallback
	func cancel() -> void:
		cancels += 1
		cancel_pending = true
	func question(text, step, snap, attachments, history := [], effort := "medium"):
		args.append({"text": text, "step": step, "snap": snap, "attachments": attachments, "history": history,
			"effort": effort})
		await Engine.get_main_loop().process_frame
		return _reply(queue.pop_front() if not queue.is_empty() else {"ok": false, "data": {}, "error": "no response"})
	func compact_chat(previous, turns, effort := "medium"):
		compactions.append({"previous": previous, "turns": turns, "effort": effort})
		await Engine.get_main_loop().process_frame
		return _reply(summaries.pop_front() if not summaries.is_empty() else {"ok": false, "data": {}, "error": "no"})


var _gate: GateSpy
var _ai: FakeAsker
var _q: TutorQuestion


func before_each() -> void:
	_gate = GateSpy.new()
	_ai = FakeAsker.new()
	_q = TutorQuestion.new()
	_q.setup(_ai, _gate.gate, func() -> Dictionary: return {"files": ["res://x.gd"]},
		func() -> Dictionary: return {"id": "s3"})
	watch_signals(_q)


func test_send_goes_through_the_gate_and_answers():
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	assert_true(_q.send("  Cos'è?  ", []))
	assert_true(_q.busy)
	await wait_for_signal(_q.answered, 1)
	assert_false(_q.busy)
	assert_signal_emitted_with_parameters(_q, "answered", [_answer()])
	assert_signal_emitted_with_parameters(_q, "busy_changed", [true], 0)
	assert_signal_emitted_with_parameters(_q, "busy_changed", [false], 1)
	assert_eq(_ai.args[0].text, "Cos'è?")
	assert_eq(_ai.args[0].step, {"id": "s3"})
	assert_eq(_ai.args[0].snap, {"files": ["res://x.gd"]})


func test_empty_question_without_attachments_is_not_sent():
	assert_false(_q.send("   ", []))
	assert_eq(_ai.args.size(), 0)
	assert_signal_not_emitted(_q, "busy_changed")


func test_attachments_alone_are_a_question():
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	var att := TutorAttachments.make("editor_shot", [_image()])
	assert_true(_q.send("", [att]))
	await wait_for_signal(_q.answered, 1)
	assert_eq(_ai.args[0].attachments, [att])


func test_a_refused_gate_reports_and_sends_nothing():
	_gate.mode = "refuse"
	assert_true(_q.send("Cos'è?", []))
	assert_signal_emitted_with_parameters(_q, "failed", ["niente consenso"])
	assert_false(_q.busy)
	assert_eq(_ai.args.size(), 0)


func test_a_held_question_leaves_once_the_gate_opens():
	_gate.mode = "hold"
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Cos'è?", [])
	assert_eq(_ai.args.size(), 0)
	_gate.held.call()
	await wait_for_signal(_q.answered, 1)
	assert_eq(_ai.args.size(), 1)


func test_errors_are_reported():
	_ai.queue = [{"ok": false, "data": {}, "error": "La API key non è valida o non ha i permessi."}]
	_q.send("Cos'è?", [])
	await wait_for_signal(_q.failed, 1)
	assert_signal_emitted_with_parameters(_q, "failed", ["La API key non è valida o non ha i permessi."])
	assert_signal_not_emitted(_q, "answered")


func test_one_question_at_a_time():
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Prima", [])
	assert_false(_q.send("Seconda", []))
	await wait_for_signal(_q.answered, 1)
	assert_eq(_ai.args.size(), 1)


func test_the_attachment_list_is_copied_when_sent():
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	var list := [TutorAttachments.make("editor_shot", [_image()])]
	_q.send("Cos'è?", list)
	list.clear()
	await wait_for_signal(_q.answered, 1)
	assert_eq(_ai.args[0].attachments.size(), 1)


func test_a_question_with_images_is_stopped_when_the_model_cannot_read_them():
	# Domanda ripresa dopo il cancello: nel frattempo la persona ha scelto un modello senza vista.
	_q.image_check = func() -> String: return "niente vista"
	_gate.mode = "hold"
	_q.send("Cosa vedi?", [TutorAttachments.make("editor_shot", [_image()])])
	_gate.held.call()
	assert_signal_emitted_with_parameters(_q, "failed", ["niente vista"])
	assert_eq(_ai.args.size(), 0)
	assert_false(_q.busy)


func test_the_image_check_does_not_apply_without_attachments():
	_q.image_check = func() -> String: return "niente vista"
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Cos'è?", [])
	await wait_for_signal(_q.answered, 1)
	assert_eq(_ai.args.size(), 1)


# --- TutorAI: domanda che continua una chat, compattazione ---


func _history() -> Array:
	var c := TutorChat.create(1)
	c.add_exchange("Prima", [], _answer(), 1)
	return c.history()


func test_a_follow_up_sends_the_history_and_skips_the_cache():
	var c := ImageClient.new()
	c.queue = [{"ok": true, "data": _answer(), "error": ""}]
	var h := _history()
	var r: Dictionary = await TutorAI.new(c).question("E poi?", {"id": "s1"}, {"files": ["res://a.gd"]}, [], h)
	assert_true(r.ok)
	assert_false(c.calls[0].use_cache)
	assert_eq(c.calls[0].history, h)
	assert_eq(c.calls[0].user, TutorPrompts.question_user("E poi?", {"id": "s1"}, {"files": ["res://a.gd"]}, "",
		TutorPrompts.native_menu_bar(), true))


func test_a_follow_up_retry_keeps_the_history():
	var c := ImageClient.new()
	var bad := _answer()
	bad.points = []
	c.queue = [{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": _answer(), "error": ""}]
	var h := _history()
	var r: Dictionary = await TutorAI.new(c).question("E poi?", {}, {}, [], h)
	assert_true(r.ok)
	assert_eq(c.calls[1].history, h)


func test_the_first_question_of_a_chat_is_the_same_request_as_before():
	var c := PlainClient.new()
	c.queue = [{"ok": true, "data": _answer(), "error": "", "key": "k"}]
	await TutorAI.new(c).question("Cos'è?", {}, {}, [], [])
	assert_true(c.calls[0].use_cache, "still cached")
	assert_eq(c.calls[0].user, TutorPrompts.question_user("Cos'è?", {}, {}))


func test_compact_chat_asks_for_a_summary_without_cache():
	var c := ImageClient.new()
	c.queue = [{"ok": true, "data": {"summary": "Riassunto."}, "error": ""}]
	var chat := TutorChat.create(1)
	for i in 4:
		chat.add_exchange("D%d" % i, [], _answer(), 1)
	var r: Dictionary = await TutorAI.new(c).compact_chat("prima", chat.to_compact())
	assert_true(r.ok)
	assert_eq(r.data.summary, "Riassunto.")
	assert_false(c.calls[0].use_cache)
	assert_eq(c.calls[0].schema, StepSchema.chat_summary_schema())
	assert_eq(c.calls[0].user, TutorPrompts.chat_summary_user("prima", chat.to_compact()))
	assert_eq(c.calls[0].system, TutorPrompts.system_prompt(TutorSettings.level()), "same system prompt")


# --- TutorQuestion: la chat ---


var _dir := ""


func _use_store() -> void:
	_dir = OS.get_temp_dir().path_join("gait_q_chats_%d_%d" % [Time.get_ticks_usec(), randi()])
	_q.store_dir = _dir


func after_each() -> void:
	if _dir != "" and DirAccess.dir_exists_absolute(_dir):
		for f in DirAccess.get_files_at(_dir):
			DirAccess.remove_absolute(_dir.path_join(f))
		DirAccess.remove_absolute(_dir)
	_dir = ""


func _ask(text: String, answer := _answer()) -> void:
	_ai.queue.append({"ok": true, "data": answer, "error": ""})
	_q.send(text, [])
	await wait_for_signal(_q.answered, 1)


func test_by_default_nothing_is_written():
	assert_eq(_q.store_dir, "", "only the plugin points it at the project")
	await _ask("Cos'è?")
	assert_eq(_q.list_chats(), [])


func test_each_answer_joins_the_chat_and_the_next_question_carries_it():
	await _ask("Prima")
	assert_eq(_q.chat.exchanges(), 1)
	assert_eq(_ai.args[0].history, [], "the first question has no history")
	await _ask("Seconda")
	assert_eq(_ai.args[1].history, _q.chat.history().slice(0, 2))
	assert_eq(_ai.args[1].history[0].role, "user")
	assert_eq(_q.chat.exchanges(), 2)


func test_a_failed_question_does_not_join_the_chat():
	_ai.queue = [{"ok": false, "data": {}, "error": "rete"}]
	_q.send("Cos'è?", [])
	await wait_for_signal(_q.failed, 1)
	assert_true(_q.chat.is_empty())


func test_the_history_leaves_room_for_the_new_images():
	var big: Array = []
	for i in 8:
		big.append(_image())
	var video := TutorAttachments.make("game_video", big)
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("uno", [video])
	await wait_for_signal(_q.answered, 1)
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	var five: Array = []
	for i in 5:
		five.append(TutorAttachments.make("editor_shot", [_image()]))
	_q.send("due", five.slice(0, 5))
	await wait_for_signal(_q.answered, 1)
	assert_eq(_ai.args[1].history[0].images.size(), 8, "8 + 5 fit in 20")


func test_every_answer_is_saved_and_the_last_chat_comes_back():
	_use_store()
	await _ask("Prima", {"title": "Titolo della chat", "summary": "s.", "points": ["a", "b"], "try_it": ""})
	assert_eq(_q.list_chats().size(), 1)
	assert_eq(_q.list_chats()[0].title, "Titolo della chat")
	var id := _q.chat.id
	var again := TutorQuestion.new()
	again.setup(_ai, _gate.gate, func() -> Dictionary: return {}, func() -> Dictionary: return {})
	again.store_dir = _dir
	watch_signals(again)
	again.restore_last()
	assert_eq(again.chat.id, id)
	assert_signal_emitted(again, "chat_changed")


func test_new_open_and_delete():
	_use_store()
	await _ask("Prima")
	var first := _q.chat.id
	assert_true(_q.new_chat())
	assert_signal_emitted(_q, "chat_changed")
	assert_true(_q.chat.is_empty())
	assert_ne(_q.chat.id, first)
	assert_eq(_q.list_chats().size(), 1, "an empty chat is not saved")
	await _ask("Seconda chat")
	assert_eq(_q.list_chats().size(), 2)
	assert_true(_q.open_chat(first))
	assert_eq(_q.chat.id, first)
	assert_eq(_q.chat.messages[0].text, "Prima")
	assert_true(_q.delete_chat(first))
	assert_eq(_q.list_chats().size(), 1)
	assert_ne(_q.chat.id, first, "deleting the open chat starts a new one")
	assert_true(_q.chat.is_empty())


func test_a_missing_chat_cannot_be_opened():
	_use_store()
	assert_false(_q.open_chat("chat-che-non-esiste"))
	assert_signal_emitted_with_parameters(_q, "failed", [TutorQuestion.CHAT_MISSING])


func test_no_switching_while_a_question_is_in_flight():
	_use_store()
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Cos'è?", [])
	assert_false(_q.new_chat())
	assert_false(_q.delete_chat(_q.chat.id))
	await wait_for_signal(_q.answered, 1)


func test_past_the_threshold_the_chat_is_compacted_after_the_answer():
	_use_store()
	for i in TutorChat.KEEP_EXCHANGES + 1:
		await _ask("Domanda %d" % i)
	_q.chat.compact_at = 10
	_ai.summaries = [{"ok": true, "data": {"summary": "Riassunto."}, "error": ""}]
	_ai.queue.append({"ok": true, "data": _answer(), "error": ""})
	_q.send("Ancora", [])
	await wait_for_signal(_q.compacted, 2)
	assert_eq(_ai.compactions.size(), 1)
	assert_eq(_ai.compactions[0].previous, "")
	assert_eq(_ai.compactions[0].turns.size(), 4)
	assert_eq(_q.chat.summary, "Riassunto.")
	assert_eq(_q.chat.compacted, 4)
	assert_signal_emitted_with_parameters(_q, "compacting_changed", [true], 0)
	assert_signal_emitted_with_parameters(_q, "compacting_changed", [false], 1)
	assert_false(_q.busy)
	assert_eq(ChatStore.load_chat(_q.chat.id, _dir).summary, "Riassunto.", "saved too")


func test_a_failed_compaction_keeps_the_whole_history_and_says_so():
	for i in TutorChat.KEEP_EXCHANGES + 1:
		await _ask("Domanda %d" % i)
	_q.chat.compact_at = 10
	_ai.queue.append({"ok": true, "data": _answer(), "error": ""})
	_q.send("Ancora", [])
	await wait_for_signal(_q.notice, 2)
	assert_signal_emitted_with_parameters(_q, "notice", [TutorQuestion.COMPACT_FAILED])
	assert_eq(_q.chat.compacted, 0)
	assert_eq(_q.chat.summary, "")
	assert_false(_q.busy)
	await _ask("Dopo")
	assert_eq(_ai.args[-1].history.size(), (TutorChat.KEEP_EXCHANGES + 2) * 2, "the whole history goes")


func test_manual_compaction_goes_through_the_gate_and_keeps_the_last_exchange():
	await _ask("Uno")
	_q.compact_now()
	assert_signal_emitted_with_parameters(_q, "notice", [TutorQuestion.NOTHING_TO_COMPACT])
	assert_eq(_ai.compactions.size(), 0)
	await _ask("Due")
	_gate.mode = "refuse"
	_q.compact_now()
	assert_signal_emitted_with_parameters(_q, "failed", ["niente consenso"])
	assert_eq(_ai.compactions.size(), 0)
	_gate.mode = "open"
	_ai.summaries = [{"ok": true, "data": {"summary": "R."}, "error": ""}]
	_q.compact_now()
	await wait_for_signal(_q.compacted, 1)
	assert_eq(_q.chat.compacted, 2)



func test_send_passes_the_effort_to_the_model():
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Cos'è?", [], "high")
	await wait_for_signal(_q.answered, 1)
	assert_eq(_ai.args[0].effort, "high")


func test_effort_survives_the_gate_hold():
	_gate.mode = "hold"
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Cos'è?", [], "high")
	_gate.held.call()
	await wait_for_signal(_q.answered, 1)
	assert_eq(_ai.args[0].effort, "high")


func test_send_defaults_to_medium_effort():
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Cos'è?", [])
	await wait_for_signal(_q.answered, 1)
	assert_eq(_ai.args[0].effort, "medium")


func test_compaction_always_uses_low_effort():
	await _ask("Uno")
	await _ask("Due")
	_ai.summaries = [{"ok": true, "data": {"summary": "R."}, "error": ""}]
	_q.compact_now()
	await wait_for_signal(_q.compacted, 1)
	assert_eq(_ai.compactions[0].effort, "low")


func test_cancel_does_nothing_when_idle():
	_q.cancel()
	assert_eq(_ai.cancels, 0)


func test_cancelling_a_question_emits_cancelled_and_leaves_the_chat_alone():
	_use_store()
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Cos'è?", [])
	_q.cancel()
	assert_eq(_ai.cancels, 1)
	await wait_for_signal(_q.cancelled, 1)
	assert_false(_q.busy)
	assert_signal_not_emitted(_q, "failed")
	assert_signal_not_emitted(_q, "answered")
	assert_eq(_q.chat.exchanges(), 0)
	assert_eq(ChatStore.list(_dir).size(), 0, "nothing saved")


func test_cancelling_a_compaction_leaves_the_chat_and_raises_no_notice():
	_use_store()
	await _ask("Uno")
	await _ask("Due")
	_ai.summaries = [{"ok": true, "data": {"summary": "R."}, "error": ""}]
	_q.compact_now()
	_q.cancel()
	await wait_for_signal(_q.cancelled, 1)
	assert_false(_q.busy)
	assert_eq(_q.chat.compacted, 0)
	assert_eq(_q.chat.summary, "")
	assert_signal_not_emitted(_q, "notice")
	assert_signal_emitted_with_parameters(_q, "compacting_changed", [false])


func test_attempt_started_is_forwarded():
	_ai.attempt_started.emit(2)
	assert_signal_emitted_with_parameters(_q, "attempt_started", [2])


func test_without_vision_the_old_images_stay_home():
	var att := TutorAttachments.make("editor_shot", [_image()])
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Cosa vedi?", [att])
	await wait_for_signal(_q.answered, 1)
	_q.image_check = func() -> String: return "niente vista"
	await _ask("E adesso?")
	assert_eq(_ai.args[1].history[0].images, [], "a model without vision would refuse the whole request")
	assert_string_contains(_ai.args[1].history[0].text, "[allegati non più disponibili")


func test_the_new_message_is_cut_to_twenty_images():
	var five: Array = []
	for i in 5:
		var frames: Array = []
		for j in 10:
			frames.append(_image())
		five.append(TutorAttachments.make("game_video", frames))
	_ai.queue = [{"ok": true, "data": _answer(), "error": ""}]
	_q.send("Guarda", five)
	await wait_for_signal(_q.answered, 1)
	assert_eq(TutorAttachments.images(_ai.args[0].attachments).size(), TutorChat.MAX_IMAGES)
