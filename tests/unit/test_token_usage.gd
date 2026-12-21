extends GutTest
## I consumi: cosa si legge dalle risposte, chi li conta (tutorial e chat), come si salvano e si mostrano.

const P := "user://usage_test/progress.json"
const CHATS := "user://usage_test_chats"
const OUTLINE := {"title": "T", "steps": [{"id": "a", "title": "A", "learn": "a"}, {"id": "b", "title": "B", "learn": "b"},
	{"id": "c", "title": "C", "learn": "c"}]}
const TOKENS := {"sent": 1000, "received": 200}
const STEP := {"explanation": "x", "instructions": ["y"], "kind": "code", "highlights": [], "check": {"type": "ai_code"},
	"code": {"script_path": "", "goal": "", "concepts": []}}
const ANSWER := {"title": "T", "summary": "s", "points": ["a", "b"], "try_it": ""}


class FakeSnap:
	func light() -> Dictionary: return {}
	func full(_first := "") -> Dictionary: return {}
	func extended(_first := "") -> Dictionary: return {}
	func read_script_source(_n: String) -> Variant: return null
	func read_property(_n: String, _p: String) -> Variant: return null
	func reset_game_ran() -> void: pass


func after_each() -> void:
	TutorLang.use("it")
	ProgressStore.clear(P)
	for f in DirAccess.get_files_at(CHATS) if DirAccess.dir_exists_absolute(CHATS) else PackedStringArray():
		DirAccess.remove_absolute(CHATS.path_join(f))


func _ok(data: Dictionary) -> Dictionary:
	return {"ok": true, "data": data.duplicate(true), "error": ""}


# --- Lettura ---


func test_anthropic_counts_cached_input_too():
	assert_eq(TokenUsage.read({"usage": {"input_tokens": 100, "cache_creation_input_tokens": 20,
		"cache_read_input_tokens": 3000.0, "output_tokens": 50}}), {"sent": 3120, "received": 50})


func test_anthropic_with_a_fallback_counts_every_attempt():
	assert_eq(TokenUsage.read({"usage": {"input_tokens": 100, "output_tokens": 50, "iterations": [
		{"type": "message", "input_tokens": 100, "output_tokens": 5},
		{"type": "fallback_message", "input_tokens": 100, "cache_read_input_tokens": 7, "output_tokens": 50}]}}),
		{"sent": 207, "received": 55})


func test_compatible_providers_count_reasoning_left_out_of_completion():
	assert_eq(TokenUsage.read({"usage": {"prompt_tokens": 100, "completion_tokens": 40, "total_tokens": 140}}),
		{"sent": 100, "received": 40})
	assert_eq(TokenUsage.read({"usage": {"prompt_tokens": 100, "completion_tokens": 40, "total_tokens": 500}}),
		{"sent": 100, "received": 400}, "Gemini's reasoning shows only in the total")
	assert_eq(TokenUsage.read({"usage": {"prompt_tokens": 100, "completion_tokens": 40}}), {"sent": 100, "received": 40})


func test_missing_or_broken_usage_is_unknown():
	for body in [null, [], {}, {"usage": null}, {"usage": {}}, {"usage": "x"}]:
		assert_eq(TokenUsage.read(body), {}, str(body))
	assert_eq(TokenUsage.read({"usage": {"input_tokens": "x", "output_tokens": -4, "iterations": []}}), {"sent": 0, "received": 0})


# --- Client ---


func _client(replies: Array, provider := "anthropic") -> ClaudeClient:
	var c: ClaudeClient = add_child_autofree(ClaudeClient.new())
	c.settings_reader = func() -> Dictionary: return {"provider": provider, "api_key": "k", "model": "", "consent": true}
	c.transport = func(_req: Dictionary, _handle = null) -> Array: return replies.pop_front()
	return c


func _reply(text: String, code := 200) -> Array:
	return [HTTPRequest.RESULT_SUCCESS, code, JSON.stringify({"stop_reason": "end_turn",
		"content": [{"type": "text", "text": text}], "usage": {"input_tokens": 10, "output_tokens": 2}})]


func _asked(c: ClaudeClient) -> Array:
	var h := ClaudeRequest.new()
	var seen: Array = []
	h.used.connect(func(t: Dictionary) -> void: seen.append(t))
	await c.ask("s", "u", {}, true, [], [], "medium", h)
	return seen


func test_the_client_reports_what_was_charged():
	assert_eq(await _asked(_client([_reply('{"a":1}')])), [{"sent": 10, "received": 2}])
	assert_eq(await _asked(_client([_reply("not json")])), [{"sent": 10, "received": 2}], "an unreadable answer is paid too")
	assert_eq(await _asked(_client([_reply("", 529)])), [], "an HTTP error costs nothing")
	assert_eq(await _asked(_client([[HTTPRequest.RESULT_CANT_CONNECT, 0, ""]])), [])
	assert_eq(await _asked(_client([[HTTPRequest.RESULT_TIMEOUT, 0, ""]])), [{}], "a timeout may have been charged")


func test_an_answer_from_the_cache_costs_nothing():
	var c := _client([_reply('{"a":1}')])
	c.cache = ResponseCache.new("user://usage_test_cache.json")
	c.cache.clear()
	assert_eq((await _asked(c)).size(), 1)
	assert_eq(await _asked(c), [])
	c.cache.clear()


func test_a_canceled_request_is_unknown():
	var c := _client([])
	c.transport = func(_req: Dictionary, h = null) -> Array: return await h._done
	var h := ClaudeRequest.new()
	var seen: Array = []
	h.used.connect(func(t: Dictionary) -> void: seen.append(t))
	var run := func() -> void: await c.ask("s", "u", {}, true, [], [], "medium", h)
	run.call()
	await get_tree().process_frame
	c.cancel(h)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(seen, [{}])


func test_rejected_answers_and_second_attempts_are_counted():
	var bad := _reply('{"summary":""}')
	var ai := TutorAI.new(_client([bad, bad]))
	var usage := TokenUsage.new()
	ai.used.connect(usage.add)
	var r: Dictionary = await ai.hint(STEP, 1, {})
	assert_false(r.ok)
	assert_eq([usage.sent, usage.received, usage.partial], [20, 4, false])


# --- Tutorial ---


func _engine(ai: FakeAI) -> TutorialEngine:
	var e: TutorialEngine = add_child_autofree(TutorialEngine.new())
	e.setup(ai, FakeSnap.new(), P)
	return e


func test_the_tutorial_counts_from_its_outline_and_is_saved():
	var ai := FakeAI.new()
	ai.tokens = TOKENS
	ai.responses = {"outline": [_ok(OUTLINE)], "step_detail": [_ok(STEP)],
		"code_review": [_ok({"passed": false, "feedback": "no"})]}
	var e := _engine(ai)
	watch_signals(e)
	await e.start("x")
	assert_eq(e.state.usage.total(), 2400, "outline and first step")
	await e.verify()
	assert_eq(e.state.usage.total(), 3600)
	assert_signal_emit_count(e, "usage_changed", 2)
	var saved: TutorialState = ProgressStore.load_state(P).state
	assert_eq([saved.usage.sent, saved.usage.received, saved.usage.partial], [3000, 600, false],
		"saved even when the step stays open")


func test_a_failed_new_tutorial_does_not_charge_the_old_one():
	var ai := FakeAI.new()
	ai.tokens = TOKENS
	ai.responses = {"outline": [_ok(OUTLINE)], "step_detail": [_ok(STEP)]}
	var e := _engine(ai)
	await e.start("x")
	await e.start("un altro")
	assert_eq(e.state.request, "x")
	assert_eq(e.state.usage.total(), 2400)


func test_a_canceled_request_makes_the_total_a_minimum():
	var ai := FakeAI.new()
	ai.tokens = TOKENS
	ai.responses = {"outline": [_ok(OUTLINE)], "step_detail": [_ok(STEP)]}
	var e := _engine(ai)
	await e.start("x")
	e.hint()
	e.cancel()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(e.state.usage.total(), 2400)
	assert_true(ProgressStore.load_state(P).state.usage.partial)


func test_a_tutorial_saved_before_the_count_is_a_minimum():
	var d := TutorialState.from_outline("x", OUTLINE).to_dict()
	assert_false(TutorialState.from_dict(d).usage.partial)
	d.erase("usage")
	assert_true(TutorialState.from_dict(d).usage.partial)
	d["usage"] = "rotto"
	assert_true(TutorialState.from_dict(d).usage.partial, "a broken count never loses the tutorial")


# --- Chat ---


func test_the_chat_counts_its_questions_and_is_saved():
	var ai := FakeChatAI.new()
	ai.replies = [_ok(ANSWER), {"ok": false, "data": {}, "error": "E"}]
	var q := TutorQuestion.new()
	q.store_dir = CHATS
	q.setup(ai, Callable(), Callable(), Callable())
	watch_signals(q)
	q.send("uno", [])
	await get_tree().process_frame
	await get_tree().process_frame
	q.send("due", [])
	await get_tree().process_frame
	await get_tree().process_frame
	assert_signal_emit_count(q, "usage_changed", 2)
	assert_eq(ChatStore.load_chat(q.chat.id, CHATS).usage.total(), 2400, "a failed question is counted and saved")
	q.new_chat()
	assert_true(q.chat.usage.is_empty())


class FakeChatAI:
	signal used(tokens: Dictionary)
	var replies: Array = []

	func question(_t, _s, _sn, _a, _h, _e := "medium") -> Dictionary:
		await Engine.get_main_loop().process_frame
		used.emit({"sent": 1000, "received": 200})
		return replies.pop_front()


func test_an_old_chat_is_a_minimum_and_an_empty_one_is_not():
	var c := TutorChat.create()
	var d := c.to_dict()
	d.erase("usage")
	assert_false(TutorChat.from_dict(d).usage.partial)
	c.add_exchange("q", [], ANSWER)
	d = c.to_dict()
	d.erase("usage")
	assert_true(TutorChat.from_dict(d).usage.partial)


# --- A schermo ---


func _usage(sent: int, received: int, partial := false) -> TokenUsage:
	return TokenUsage.from_dict({"sent": sent, "received": received, "partial": partial}, false)


func test_thousands_follow_the_language():
	assert_eq(TutorLang.integer(0), "0")
	assert_eq(TutorLang.integer(999), "999")
	assert_eq(TutorLang.integer(1234567), "1.234.567")
	TutorLang.use("en")
	assert_eq(TutorLang.integer(42000), "42,000")


func test_the_dock_shows_the_tokens_of_the_tutorial():
	var dock: TutorDock = add_child_autofree(TutorDock.new())
	assert_false(dock.usage_label.visible)
	var st := TutorialState.from_outline("x", OUTLINE)
	dock.show_outline(st)
	assert_false(dock.usage_label.visible, "nothing spent, nothing said")
	dock.show_usage(_usage(38000, 4000))
	assert_eq(dock.usage_label.text, "Questo tutorial: 42.000 token (38.000 inviati, 4.000 ricevuti)")
	dock.show_usage(_usage(38000, 4000, true))
	assert_eq(dock.usage_label.text, "Questo tutorial: almeno 42.000 token (38.000 inviati, 4.000 ricevuti)")
	dock.show_finished()
	assert_true(dock.usage_label.visible, "the total is still there at the end")
	TutorLang.use("en")
	dock.retranslate()
	assert_eq(dock.usage_label.text, "This tutorial: at least 42,000 tokens (38,000 sent, 4,000 received)")
	dock.show_outline(null)
	assert_false(dock.usage_label.visible)


func test_the_chat_shows_its_tokens():
	var box: TutorAskBox = add_child_autofree(TutorAskBox.new())
	var c := TutorChat.create()
	box.show_chat(c)
	assert_false(box.usage_label.visible)
	c.usage = _usage(1500, 500)
	box.show_chat(c)
	assert_eq(box.usage_label.text, "Questa chat: 2.000 token (1.500 inviati, 500 ricevuti)")
	TutorLang.use("en")
	box.retranslate()
	assert_eq(box.usage_label.text, "This chat: 2,000 tokens (1,500 sent, 500 received)")
