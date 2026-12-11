extends GutTest
class FakeClient:
	var queue := []; var calls := []; var forgotten := []
	func ask(system, user, schema, use_cache := true): calls.append({"system": system, "user": user, "use_cache": use_cache}); return queue.pop_front()
	func forget(key): forgotten.append(key)
func _good_step() -> Dictionary:  # come _step() del Task 2
	return {"explanation": "x", "instructions": ["Clicca +."], "kind": "action", "highlights": [{"target": "scene_dock.add_node_button", "arg": "", "text": "t"}],
		"check": {"type": "node_exists", "node_type": "Node2D", "node_name": "", "parent_type": "", "action": "", "property": "", "value": "", "path": ""},
		"code": {"script_path": "", "goal": "", "concepts": []}}
func _ai(q: Array):
	var c := FakeClient.new(); c.queue = q; return [TutorAI.new(c), c]

func test_system_prompt_lists_every_target_and_check_and_is_stable():
	var s := TutorPrompts.system_prompt("beginner")
	for id in TutorIds.TARGETS: assert_string_contains(s, id)
	for t in TutorIds.CHECKS: assert_string_contains(s, t)
	assert_eq(s, TutorPrompts.system_prompt("beginner"))
	assert_ne(s, TutorPrompts.system_prompt("programmer"))
func test_valid_step_single_call():
	var p = _ai([{"ok": true, "data": _good_step(), "error": ""}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_true(r.ok); assert_eq(p[1].calls.size(), 1)
func test_invalid_then_valid_retries_with_errors():
	var bad := _good_step(); bad.check.type = "bogus"
	var p = _ai([{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": _good_step(), "error": ""}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_true(r.ok); assert_string_contains(p[1].calls[1].user, "<validation_errors>")
func test_only_target_errors_twice_falls_back_to_text_only():
	var bad := _good_step(); bad.highlights[0].target = "nope"
	var p = _ai([{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": bad.duplicate(true), "error": ""}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_true(r.ok); assert_eq(r.data.highlights.size(), 0)
func test_other_errors_twice_is_readable_error():
	var bad := _good_step(); bad.kind = "weird"
	var p = _ai([{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": bad, "error": ""}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_false(r.ok); assert_eq(r.error, "Claude ha prodotto un passo non valido. Riprova.")
func test_client_error_passes_through_without_retry():
	var p = _ai([{"ok": false, "data": {}, "error": "E"}])
	var r = await p[0].outline("x", {})
	assert_eq(r.error, "E"); assert_eq(p[1].calls.size(), 1)


# --- Additional tests (beyond the brief) ---

class SchemaClient:
	var reply: Dictionary
	var schemas := []
	var systems := []
	func ask(system, _user, schema, _use_cache := true):
		systems.append(system); schemas.append(schema); return reply


func _outline_data() -> Dictionary:
	return {"title": "T", "steps": [
		{"id": "s1", "title": "A", "learn": "a"}, {"id": "s2", "title": "B", "learn": "b"}, {"id": "s3", "title": "C", "learn": "c"}]}


## Calls every TutorAI method once and returns their results in order.
func _call_all(ai: TutorAI) -> Array:
	var step := _good_step()
	return [
		await ai.outline("req", {}),
		await ai.step_detail(_outline_data(), "s1", {}, {}),
		await ai.code_review(step, {}),
		await ai.hint(step, 1, {}),
		await ai.solution(step, {}),
		await ai.judge_different(step, "d", {}),
		await ai.revise_outline(_outline_data(), {}, {}),
		await ai.explain({}, false),
	]


func test_each_method_uses_its_schema_and_the_cached_system_prompt():
	var c := SchemaClient.new()
	c.reply = {"ok": false, "data": {}, "error": "E"}
	await _call_all(TutorAI.new(c))
	var expected := [StepSchema.outline_schema(), StepSchema.step_schema(), StepSchema.review_schema(),
		StepSchema.hint_schema(), StepSchema.solution_schema(), StepSchema.judge_schema(),
		StepSchema.revise_schema(), StepSchema.explain_schema()]
	assert_eq(c.schemas, expected)
	for s in c.systems:
		assert_eq(s, TutorPrompts.system_prompt(TutorSettings.level()))


func test_malformed_data_never_crashes_and_is_an_error():
	for data in [null, [], "text", {}, {"steps": "no", "files": 3, "text": 1, "passed": "yes"}]:
		var c := SchemaClient.new()
		c.reply = {"ok": true, "data": data, "error": ""}
		var results := await _call_all(TutorAI.new(c))
		for r in results:
			assert_false(r.ok, "data %s" % str(data))
			assert_true(r.error is String and not r.error.is_empty())


func test_typed_methods_return_data_when_shape_is_right():
	var cases := [
		["code_review", {"passed": true, "feedback": "ok"}],
		["hint", {"text": "t"}],
		["solution", {"files": [{"path": "res://a.gd", "action": "create", "content": "c", "why": "w"}], "notes": ""}],
		["judge_different", {"achieved": false, "feedback": "f"}],
		["revise_outline", {"steps": [{"id": "n1", "title": "N", "learn": "n"}]}],
		["explain", {"text": "t"}],
	]
	for case in cases:
		var p = _ai([{"ok": true, "data": case[1], "error": ""}])
		var r
		match case[0]:
			"code_review": r = await p[0].code_review(_good_step(), {})
			"hint": r = await p[0].hint(_good_step(), 2, {})
			"solution": r = await p[0].solution(_good_step(), {})
			"judge_different": r = await p[0].judge_different(_good_step(), "d", {})
			"revise_outline": r = await p[0].revise_outline(_outline_data(), {"s1": "done", "s2": "pending", "s3": "pending"}, {})
			"explain": r = await p[0].explain({"class": "Button"}, true)
		assert_true(r.ok, case[0]); assert_eq(r.data, case[1], case[0])


func test_revised_steps_must_not_reuse_closed_step_ids():
	var p = _ai([{"ok": true, "data": {"steps": [{"id": "s1", "title": "X", "learn": ""}]}, "error": ""}])
	var r = await p[0].revise_outline(_outline_data(), {"s1": "skipped", "s2": "pending", "s3": "pending"}, {})
	assert_false(r.ok)


func test_valid_outline_single_call():
	var p = _ai([{"ok": true, "data": _outline_data(), "error": ""}])
	var r = await p[0].outline("req", {})
	assert_true(r.ok); assert_eq(r.data, _outline_data()); assert_eq(p[1].calls.size(), 1)


func test_invalid_outline_twice_is_readable_error():
	var bad := {"title": "T", "steps": [{"id": "a", "title": "A", "learn": ""}]}
	var p = _ai([{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": bad, "error": ""}])
	var r = await p[0].outline("req", {})
	assert_false(r.ok); assert_eq(r.error, "Claude ha prodotto un passo non valido. Riprova.")
	assert_string_contains(p[1].calls[1].user, "<validation_errors>")


func test_client_error_on_retry_passes_through():
	var bad := _good_step(); bad.kind = "weird"
	var p = _ai([{"ok": true, "data": bad, "error": ""}, {"ok": false, "data": {}, "error": "E2"}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_false(r.ok); assert_eq(r.error, "E2"); assert_eq(p[1].calls.size(), 2)


func _between(text: String, tag: String) -> Variant:
	var open := "<%s>" % tag
	var start := text.find(open)
	var end := text.find("</%s>" % tag)
	if start < 0 or end < 0:
		return "missing <%s>" % tag
	return JSON.parse_string(text.substr(start + open.length(), end - start - open.length()))


func test_user_messages_carry_arguments_as_json_in_tags():
	var snap := {"files": ["res://main.tscn"], "selected": ["Player"]}
	var step := _good_step()
	var u := TutorPrompts.outline_user("un personaggio 2D", snap)
	assert_eq(_between(u, "request"), "un personaggio 2D")
	assert_eq(_between(u, "snapshot"), snap)
	u = TutorPrompts.judge_different_user(step, "ho usato un Area2D", snap)
	assert_eq(_between(u, "step"), JSON.parse_string(JSON.stringify(step)))
	assert_eq(_between(u, "description"), "ho usato un Area2D")
	u = TutorPrompts.step_detail_user(_outline_data(), "s2", {"s1": "done"}, snap)
	assert_eq(_between(u, "outline"), _outline_data())


func test_catalog_lines_carry_arg_flag_description_and_required_fields():
	var lines := TutorPrompts.system_prompt("beginner").split("\n")
	for id in TutorIds.TARGETS:
		var line := _line_starting(lines, "- %s " % id)
		assert_string_contains(line, TutorIds.TARGETS[id].desc)
		assert_string_contains(line, TutorPrompts.ARG_REQUIRED if TutorIds.TARGETS[id].arg else TutorPrompts.ARG_EMPTY)
	for t in TutorIds.CHECKS:
		var line := _line_starting(lines, "- %s " % t)
		for field in TutorIds.CHECKS[t]:
			assert_string_contains(line, field)


func _line_starting(lines: PackedStringArray, prefix: String) -> String:
	for l in lines:
		if l.begins_with(prefix):
			return l
	return "no line starting with '%s'" % prefix


# --- I3: la spiegazione di un passo di codice non dà l'algoritmo ---

func test_code_step_guidance_names_pieces_not_their_order():
	for level in TutorSettings.LEVELS:
		var s := TutorPrompts.system_prompt(level, false)
		assert_false(s.contains("Input.get_vector, imposta velocity"), "no reference-demo algorithm")
		assert_false(s.contains("esempi di sintassi generici"), "no permission for syntax examples")
		assert_false(s.contains("sono accettabili"), "no permission for syntax examples")
		assert_string_contains(s, "Nomina i pezzi, non l'ordine in cui combinarli")
		assert_string_contains(s, "Timer")


# --- I4: con la barra dei menu di sistema i menu.* non sono nel catalogo ---

func test_native_menu_bar_leaves_menu_targets_out_and_says_why():
	var native := TutorPrompts.system_prompt("beginner", true)
	var lines := native.split("\n")
	for id in TutorIds.TARGETS:
		var listed := _line_starting(lines, "- %s " % id).begins_with("- ")
		assert_eq(listed, not id.begins_with("menu."), id)
	assert_string_contains(native, "la barra dei menu è quella di sistema")
	assert_false(native.contains("evidenzia il menu che le contiene"))
	assert_eq(native, TutorPrompts.system_prompt("beginner", true), "byte-stable within a platform")


func test_embedded_menu_bar_keeps_menu_targets():
	var embedded := TutorPrompts.system_prompt("beginner", false)
	assert_string_contains(embedded, "- menu.project ")
	assert_string_contains(embedded, "evidenzia il menu che le contiene")
	assert_false(embedded.contains("la barra dei menu è quella di sistema"))
	assert_ne(embedded, TutorPrompts.system_prompt("beginner", true))
	# Fuori dall'editor (test) la barra non è di sistema: il default è il prompt completo.
	assert_eq(TutorPrompts.system_prompt("beginner"), embedded)


# --- Istruzioni: la spiegazione è il concetto, le azioni stanno in instructions ---

func test_prompt_describes_instructions_and_concept_only_explanation():
	for level in TutorSettings.LEVELS:
		for native in [false, true]:
			var s := TutorPrompts.system_prompt(level, native)
			assert_string_contains(s, "- instructions:")
			assert_string_contains(s, "da 1 a 6")
			assert_string_contains(s, "niente azioni")
			assert_string_contains(s, "nelle instructions")
			assert_eq(s, TutorPrompts.system_prompt(level, native), "byte-stable")


func test_code_and_observe_rules_cover_instructions():
	var s := TutorPrompts.system_prompt("beginner", false)
	assert_string_contains(s, "Le stesse regole valgono per instructions")
	assert_string_contains(s, "nei passi observe le instructions dicono cosa guardare")


func test_step_without_instructions_is_retried():
	var bad := _good_step(); bad.erase("instructions")
	var p = _ai([{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": _good_step(), "error": ""}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_true(r.ok); assert_eq(p[1].calls.size(), 2)
	assert_string_contains(p[1].calls[1].user, "instructions")


# --- Cache delle risposte: scaletta esclusa, risposte rifiutate dimenticate ---

func test_outline_and_revision_skip_the_cache_others_use_it():
	var c := FakeClient.new()
	for i in 8:
		c.queue.append({"ok": false, "data": {}, "error": "E"})
	await _call_all(TutorAI.new(c))
	var flags := c.calls.map(func(call): return call.use_cache)
	# outline, step_detail, code_review, hint, solution, judge_different, revise_outline, explain
	assert_eq(flags, [false, true, true, true, true, true, false, true])


func test_rejected_step_answer_is_forgotten_and_valid_retry_kept():
	var bad := _good_step(); bad.check.type = "bogus"
	var p = _ai([{"ok": true, "data": bad, "error": "", "key": "k1"}, {"ok": true, "data": _good_step(), "error": "", "key": "k2"}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_true(r.ok); assert_eq(p[1].forgotten, ["k1"])
	assert_false(r.has("key"))


func test_retry_rejected_again_forgets_both():
	var bad := _good_step(); bad.kind = "weird"
	var p = _ai([{"ok": true, "data": bad, "error": "", "key": "k1"}, {"ok": true, "data": bad, "error": "", "key": "k2"}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_false(r.ok); assert_eq(p[1].forgotten, ["k1", "k2"])


func test_target_only_fallback_forgets_the_raw_retry():
	var bad := _good_step(); bad.highlights[0].target = "nope"
	var p = _ai([{"ok": true, "data": bad, "error": "", "key": "k1"}, {"ok": true, "data": bad.duplicate(true), "error": "", "key": "k2"}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_true(r.ok); assert_eq(p[1].forgotten, ["k1", "k2"])


func test_bad_property_equals_value_is_forgotten():
	var bad := _good_step()
	bad.check = {"type": "property_equals", "node_type": "", "node_name": "Player", "parent_type": "", "action": "",
		"property": "speed", "value": "OS.execute()", "path": ""}
	assert_false(StepSchema.validate_step(bad).is_empty(), "precondition: the value is rejected")
	var p = _ai([{"ok": true, "data": bad, "error": "", "key": "k1"}, {"ok": true, "data": _good_step(), "error": "", "key": "k2"}])
	var r = await p[0].step_detail({}, "s1", {}, {})
	assert_true(r.ok); assert_eq(p[1].forgotten, ["k1"])


func test_malformed_typed_answer_is_forgotten():
	var p = _ai([{"ok": true, "data": {"passed": "yes"}, "error": "", "key": "k1"}])
	var r = await p[0].code_review(_good_step(), {})
	assert_false(r.ok); assert_eq(p[1].forgotten, ["k1"])


func test_empty_explanation_or_hint_is_an_error_and_forgotten():
	var p = _ai([{"ok": true, "data": {"text": "  "}, "error": "", "key": "k1"}, {"ok": true, "data": {"text": ""}, "error": "", "key": "k2"}])
	var r = await p[0].explain({"class": "Button"}, false)
	assert_false(r.ok); assert_eq(r.error, ClaudeClient.ERR_UNREADABLE)
	r = await p[0].hint(_good_step(), 1, {})
	assert_false(r.ok)
	assert_eq(p[1].forgotten, ["k1", "k2"])


func test_accepted_answers_are_not_forgotten():
	var p = _ai([{"ok": true, "data": {"text": "t"}, "error": "", "key": "k1"}])
	var r = await p[0].explain({"class": "Button"}, false)
	assert_true(r.ok); assert_eq(p[1].forgotten, []); assert_false(r.has("key"))


## With the real client and cache: a rejected step is not served again, the retry is.
func test_real_client_rejected_step_is_asked_again_next_time():
	var path := "user://test_tutor_ai_cache/responses.json"
	var sent := []
	var bad := _good_step(); bad.check.type = "bogus"
	var replies := [bad, _good_step(), _good_step()]
	var client := ClaudeClient.new()
	add_child_autofree(client)
	client.settings_reader = func(): return {"api_key": "k", "model": "claude-opus-5-5", "consent": true}
	client.transport = func(req: Dictionary) -> Array:
		sent.append(req)
		var body := JSON.stringify({"stop_reason": "end_turn", "content": [{"type": "text", "text": JSON.stringify(replies.pop_front())}]})
		return [HTTPRequest.RESULT_SUCCESS, 200, body]
	client.cache = ResponseCache.new(path)
	client.cache.clear()
	var ai := TutorAI.new(client)
	var r = await ai.step_detail({}, "s1", {}, {})
	assert_true(r.ok); assert_eq(sent.size(), 2)
	assert_eq(client.cache.size(), 1, "only the valid retry stays")
	r = await ai.step_detail({}, "s1", {}, {})
	assert_true(r.ok); assert_eq(sent.size(), 3, "the rejected first answer was not served from the cache")
	r = await ai.step_detail({}, "s1", {}, {})
	assert_eq(sent.size(), 3, "now the valid first answer is cached")
	client.cache.clear()
	DirAccess.remove_absolute(path.get_base_dir())
