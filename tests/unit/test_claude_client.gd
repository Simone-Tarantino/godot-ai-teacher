extends GutTest
func _ok_body(text: String, stop := "end_turn") -> String:
	return JSON.stringify({"stop_reason": stop, "content": [
		{"type": "thinking", "thinking": ""}, {"type": "text", "text": text}]})

func test_build_request_headers_and_body():
	var r := ClaudeClient.build_request("k", "claude-opus-5-5", "SYS", "USR", {"type": "object"})
	assert_eq(r.url, "https://api.anthropic.com/v1/messages")
	assert_has(r.headers, "x-api-key: k"); assert_has(r.headers, "anthropic-version: 2026-10-21")
	assert_has(r.headers, "anthropic-beta: server-side-fallback-2026-07-01")
	var b: Dictionary = JSON.parse_string(r.body)
	assert_eq(b.model, "claude-opus-5-5"); assert_eq(b.fallbacks, "default")
	assert_eq(b.output_config.format.type, "json_schema"); assert_eq(b.output_config.effort, "medium")
	assert_eq(b.system[0].cache_control.type, "ephemeral")
	for k in ["temperature", "top_p", "thinking", "tool_choice"]: assert_false(b.has(k))
func test_haiku_has_no_fallbacks():
	var r := ClaudeClient.build_request("k", "claude-haiku-5-5", "S", "U", {})
	assert_false(JSON.parse_string(r.body).has("fallbacks"))
	assert_false(Array(r.headers).any(func(h): return h.begins_with("anthropic-beta")))
func test_parse_skips_thinking_and_returns_json():
	var r := ClaudeClient.parse_response(200, _ok_body('{"text":"ciao"}'))
	assert_true(r.ok); assert_eq(r.data.text, "ciao")
func test_parse_errors():
	assert_eq(ClaudeClient.parse_response(401, "{}").error, "La API key non è valida o non ha i permessi.")
	assert_eq(ClaudeClient.parse_response(429, "{}").error, "Troppe richieste o credito esaurito. Riprova tra poco.")
	assert_eq(ClaudeClient.parse_response(529, "").error, "Claude è momentaneamente sovraccarico. Riprova tra poco.")
	assert_eq(ClaudeClient.parse_response(0, "").error, "Non riesco a contattare Claude. Controlla la connessione e riprova.")
	assert_true(ClaudeClient.parse_response(400, '{"error":{"message":"bad"}}').error.ends_with("bad"))
	assert_false(ClaudeClient.parse_response(200, _ok_body("{}", "refusal")).ok)
	assert_false(ClaudeClient.parse_response(200, _ok_body('{"a":', "max_tokens")).ok)
	assert_false(ClaudeClient.parse_response(200, _ok_body("non json")).ok)
	assert_false(ClaudeClient.parse_response(200, "<html>").ok)

# Extra robustness tests (not in the brief)
func test_parse_robust_shapes():
	for body in ["[]", "123", '"x"', "{}", '{"content":[]}', '{"content":[{"type":"thinking"}]}', '{"content":"x"}', '{"content":[1,null]}']:
		var r := ClaudeClient.parse_response(200, body)
		assert_false(r.ok, body)
		assert_eq(r.error, "Risposta di Claude non leggibile. Riprova.", body)
	assert_false(ClaudeClient.parse_response(200, _ok_body("[1]")).ok)
	assert_true(ClaudeClient.parse_response(400, '{"error":{}}').error.begins_with("Richiesta rifiutata: "))
	assert_true(ClaudeClient.parse_response(400, '{"error":"x"}').error.begins_with("Richiesta rifiutata: "))
	assert_true(ClaudeClient.parse_response(400, "[]").error.begins_with("Richiesta rifiutata: "))
	assert_eq(ClaudeClient.parse_response(403, "").error, "La API key non è valida o non ha i permessi.")
	assert_eq(ClaudeClient.parse_response(500, "").error, "Claude è momentaneamente sovraccarico. Riprova tra poco.")

func _cfg(key: String, consent: bool) -> Callable:
	return func(): return {"api_key": key, "model": "claude-opus-5-5", "consent": consent}

func test_ask_no_key():
	var c := ClaudeClient.new()
	add_child_autofree(c)
	c.settings_reader = _cfg("", true)
	var r: Dictionary = await c.ask("s", "u", {})
	assert_false(r.ok)
	assert_eq(r.error, "Manca la API key. Aprila da Impostazioni nel pannello Tutor.")
	assert_eq(c.get_child_count(), 0)

func test_ask_no_consent():
	var c := ClaudeClient.new()
	add_child_autofree(c)
	c.settings_reader = _cfg("k", false)
	var r: Dictionary = await c.ask("s", "u", {})
	assert_false(r.ok)
	assert_eq(r.error, "Serve il tuo consenso all'invio del progetto ad Anthropic.")
	assert_eq(c.get_child_count(), 0)

func test_ask_outside_tree_returns_network_error():
	var c := ClaudeClient.new()
	c.settings_reader = _cfg("k", true)
	var r: Dictionary = await c.ask("s", "u", {})
	assert_false(r.ok)
	assert_eq(r.error, "Non riesco a contattare Claude. Controlla la connessione e riprova.")
	c.free()

func test_parse_null_error_message():
	assert_eq(ClaudeClient.parse_response(400, '{"error":{"message":null}}').error, "Richiesta rifiutata: ")


# --- Cache delle risposte ---

const CACHE_PATH := "user://test_claude_client_cache/responses.json"
var _sent := []
var _replies := []


func _clean_cache() -> void:
	for p in [CACHE_PATH, CACHE_PATH + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func after_all() -> void:
	_clean_cache()
	DirAccess.remove_absolute(CACHE_PATH.get_base_dir())


## Fake HTTP: records each request and answers with the next queued [result, code, body].
func _transport(req: Dictionary) -> Array:
	_sent.append(req)
	return _replies.pop_front() if not _replies.is_empty() else [HTTPRequest.RESULT_CANT_CONNECT, 0, ""]


func _cached_client(model := "claude-opus-5-5", key := "k", consent := true) -> ClaudeClient:
	_clean_cache()
	_sent = []
	_replies = []
	var c := ClaudeClient.new()
	add_child_autofree(c)
	c.settings_reader = func(): return {"api_key": key, "model": model, "consent": consent}
	c.transport = _transport
	c.cache = ResponseCache.new(CACHE_PATH)
	return c


func _ok(text: String) -> Array:
	return [HTTPRequest.RESULT_SUCCESS, 200, _ok_body(text)]


func test_fake_transport_success_without_cache():
	var c := _cached_client()
	c.cache = null
	_replies = [_ok('{"text":"a"}'), _ok('{"text":"b"}')]
	var r: Dictionary = await c.ask("s", "u", {})
	assert_true(r.ok); assert_eq(r.data.text, "a"); assert_false(r.get("cached", false))
	r = await c.ask("s", "u", {})
	assert_eq(r.data.text, "b"); assert_eq(_sent.size(), 2)


func test_second_identical_ask_is_a_cache_hit():
	var c := _cached_client()
	_replies = [_ok('{"text":"ciao"}')]
	var r1: Dictionary = await c.ask("s", "u", {"type": "object"})
	var r2: Dictionary = await c.ask("s", "u", {"type": "object"})
	assert_eq(_sent.size(), 1)
	assert_true(r2.ok); assert_true(r2.cached); assert_eq(r2.data, {"text": "ciao"}); assert_eq(r2.error, "")
	assert_false(r1.get("cached", false))


func test_hit_waits_one_frame_like_a_request():
	var c := _cached_client()
	_replies = [_ok('{"text":"ciao"}')]
	await c.ask("s", "u", {})
	var before := Engine.get_process_frames()
	await c.ask("s", "u", {})
	assert_gt(Engine.get_process_frames(), before)


func test_key_changes_with_each_component():
	var c := _cached_client()
	var schema := {"type": "object", "properties": {"a": {"type": "string"}, "b": {"type": "string"}}}
	assert_eq(ClaudeClient.cache_key("m", "s", "u", schema), ClaudeClient.cache_key("m", "s", "u", schema.duplicate(true)))
	var reordered := {"properties": {"b": {"type": "string"}, "a": {"type": "string"}}, "type": "object"}
	assert_eq(ClaudeClient.cache_key("m", "s", "u", schema), ClaudeClient.cache_key("m", "s", "u", reordered), "schema key order")
	var base := ClaudeClient.cache_key("m", "s", "u", schema)
	assert_eq(base.length(), 64)
	assert_ne(base, ClaudeClient.cache_key("m2", "s", "u", schema))
	assert_ne(base, ClaudeClient.cache_key("m", "s2", "u", schema))
	assert_ne(base, ClaudeClient.cache_key("m", "s", "u2", schema))
	assert_ne(base, ClaudeClient.cache_key("m", "s", "u", {"type": "array"}))
	assert_ne(base, ClaudeClient.cache_key("m", "s", "u", schema, ClaudeClient.CACHE_VERSION + 1))
	# Through ask: every changed component is a new request.
	for i in 5:
		_replies.append(_ok('{"text":"%d"}' % i))
	await c.ask("s", "u", schema)
	await c.ask("s2", "u", schema)
	await c.ask("s", "u2", schema)
	await c.ask("s", "u", {"type": "array"})
	assert_eq(_sent.size(), 4)
	c.settings_reader = func(): return {"api_key": "k", "model": "claude-haiku-5-5", "consent": true}
	await c.ask("s", "u", schema)
	assert_eq(_sent.size(), 5, "model")


func test_cached_data_is_a_copy():
	var c := _cached_client()
	_replies = [_ok('{"files":[{"path":"a"}]}')]
	var r1: Dictionary = await c.ask("s", "u", {})
	r1.data.files[0].path = "mutated"
	var r2: Dictionary = await c.ask("s", "u", {})
	assert_eq(r2.data.files[0].path, "a")
	r2.data["extra"] = true
	var r3: Dictionary = await c.ask("s", "u", {})
	assert_false(r3.data.has("extra"))


func test_errors_are_never_cached():
	var c := _cached_client()
	_replies = [
		[HTTPRequest.RESULT_CANT_CONNECT, 0, ""],
		[HTTPRequest.RESULT_SUCCESS, 500, ""],
		[HTTPRequest.RESULT_SUCCESS, 200, _ok_body("{}", "refusal")],
		[HTTPRequest.RESULT_SUCCESS, 200, _ok_body('{"a":', "max_tokens")],
		[HTTPRequest.RESULT_SUCCESS, 200, _ok_body("non json")],
		_ok('{"text":"finalmente"}'),
	]
	for i in 5:
		var r: Dictionary = await c.ask("s", "u", {})
		assert_false(r.ok, str(i))
	assert_eq(c.cache.size(), 0)
	var ok: Dictionary = await c.ask("s", "u", {})
	assert_true(ok.ok); assert_eq(_sent.size(), 6); assert_eq(c.cache.size(), 1)


func test_opt_out_neither_reads_nor_writes_the_cache():
	var c := _cached_client()
	_replies = [_ok('{"text":"1"}'), _ok('{"text":"2"}'), _ok('{"text":"3"}')]
	var r1: Dictionary = await c.ask("s", "u", {}, false)
	assert_eq(c.cache.size(), 0)
	await c.ask("s", "u", {})
	var r3: Dictionary = await c.ask("s", "u", {}, false)
	assert_eq(_sent.size(), 3)
	assert_eq(r1.data.text, "1"); assert_eq(r3.data.text, "3"); assert_false(r3.get("cached", false))


func test_guards_run_before_the_cache():
	var c := _cached_client()
	_replies = [_ok('{"text":"ciao"}')]
	await c.ask("s", "u", {})
	c.settings_reader = _cfg("k", false)
	var r: Dictionary = await c.ask("s", "u", {})
	assert_false(r.ok); assert_eq(r.error, ClaudeClient.ERR_NO_CONSENT)
	c.settings_reader = _cfg("  ", true)
	r = await c.ask("s", "u", {})
	assert_false(r.ok); assert_eq(r.error, ClaudeClient.ERR_NO_KEY)
	assert_eq(_sent.size(), 1)


func test_forget_drops_the_answer_so_the_next_ask_calls_again():
	var c := _cached_client()
	_replies = [_ok('{"text":"cattiva"}'), _ok('{"text":"buona"}')]
	var r1: Dictionary = await c.ask("s", "u", {})
	assert_true(r1.key is String and r1.key.length() == 64)
	c.forget(r1.key)
	var r2: Dictionary = await c.ask("s", "u", {})
	assert_eq(r2.data.text, "buona"); assert_eq(_sent.size(), 2)
	var r3: Dictionary = await c.ask("s", "u", {})
	assert_true(r3.cached); assert_eq(r3.key, r2.key)


func test_cache_file_holds_no_request_text_nor_api_key():
	var c := _cached_client("claude-opus-5-5", "sk-ant-SEGRETO")
	_replies = [_ok('{"text":"risposta"}')]
	await c.ask("SISTEMA-UNICO", "MESSAGGIO-UNICO", {"title": "SCHEMA-UNICO"})
	var text := FileAccess.get_file_as_string(CACHE_PATH)
	assert_string_contains(text, "risposta")
	for secret in ["sk-ant-SEGRETO", "SISTEMA-UNICO", "MESSAGGIO-UNICO", "SCHEMA-UNICO"]:
		assert_false(text.contains(secret), secret)


# --- Rigenerazioni: una risposta nuova ricordata sotto la chiave della domanda originale ---


func test_key_for_is_the_key_ask_uses_with_the_current_model():
	var c := _cached_client("claude-sonnet-5-5")
	_replies = [_ok('{"text":"a"}')]
	var r: Dictionary = await c.ask("s", "u", {"type": "object"})
	assert_eq(c.key_for("s", "u", {"type": "object"}), r.key)
	assert_eq(c.key_for("s", "u", {"type": "object"}), ClaudeClient.cache_key("claude-sonnet-5-5", "s", "u", {"type": "object"}))


func test_remember_replaces_the_answer_served_to_the_original_request():
	var c := _cached_client()
	_replies = [_ok('{"text":"vecchia"}')]
	await c.ask("s", "u", {})
	c.remember(c.key_for("s", "u", {}), {"text": "nuova"})
	var r: Dictionary = await c.ask("s", "u", {})
	assert_true(r.cached); assert_eq(r.data, {"text": "nuova"}); assert_eq(_sent.size(), 1)


func test_remember_and_recall_without_cache_or_key_do_nothing():
	var c := _cached_client()
	c.remember("", {"text": "x"})
	assert_eq(c.cache.size(), 0)
	assert_null(c.recall(""))
	var k := "ab".repeat(32)
	c.remember(k, {"text": "x"})
	assert_eq(c.recall(k), {"text": "x"})
	c.cache = null
	c.remember(k, {"text": "y"})
	assert_null(c.recall(k))
