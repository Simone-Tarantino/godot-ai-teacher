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
	assert_eq(ClaudeClient.parse_response(529, "").error, "Il modello è momentaneamente sovraccarico. Riprova tra poco.")
	assert_eq(ClaudeClient.parse_response(0, "").error, "Non riesco a contattare il modello. Controlla la connessione e riprova.")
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
		assert_eq(r.error, "Risposta del modello non leggibile. Riprova.", body)
	assert_false(ClaudeClient.parse_response(200, _ok_body("[1]")).ok)
	assert_true(ClaudeClient.parse_response(400, '{"error":{}}').error.begins_with("Richiesta rifiutata: "))
	assert_true(ClaudeClient.parse_response(400, '{"error":"x"}').error.begins_with("Richiesta rifiutata: "))
	assert_true(ClaudeClient.parse_response(400, "[]").error.begins_with("Richiesta rifiutata: "))
	assert_eq(ClaudeClient.parse_response(403, "").error, "La API key non è valida o non ha i permessi.")
	assert_eq(ClaudeClient.parse_response(500, "").error, "Il modello è momentaneamente sovraccarico. Riprova tra poco.")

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
	assert_eq(r.error, "Serve il tuo consenso all'invio del progetto al fornitore del modello.")
	assert_eq(c.get_child_count(), 0)

func test_ask_outside_tree_returns_network_error():
	var c := ClaudeClient.new()
	c.settings_reader = _cfg("k", true)
	var r: Dictionary = await c.ask("s", "u", {})
	assert_false(r.ok)
	assert_eq(r.error, "Non riesco a contattare il modello. Controlla la connessione e riprova.")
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
func _transport(req: Dictionary, _handle = null) -> Array:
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
	assert_eq(ClaudeClient.cache_key("s", "u", schema), ClaudeClient.cache_key("s", "u", schema.duplicate(true)))
	var reordered := {"properties": {"b": {"type": "string"}, "a": {"type": "string"}}, "type": "object"}
	assert_eq(ClaudeClient.cache_key("s", "u", schema), ClaudeClient.cache_key("s", "u", reordered), "schema key order")
	var base := ClaudeClient.cache_key("s", "u", schema)
	assert_eq(base.length(), 64)
	assert_eq(base, JSON.stringify([ClaudeClient.CACHE_VERSION, "s", "u", schema, "medium"]).sha256_text())
	assert_ne(base, ClaudeClient.cache_key("s2", "u", schema))
	assert_ne(base, ClaudeClient.cache_key("s", "u2", schema))
	assert_ne(base, ClaudeClient.cache_key("s", "u", {"type": "array"}))
	assert_ne(base, ClaudeClient.cache_key("s", "u", schema, "medium", ClaudeClient.CACHE_VERSION + 1))
	# Through ask: every changed component is a new request.
	for i in 4:
		_replies.append(_ok('{"text":"%d"}' % i))
	await c.ask("s", "u", schema)
	await c.ask("s2", "u", schema)
	await c.ask("s", "u2", schema)
	await c.ask("s", "u", {"type": "array"})
	assert_eq(_sent.size(), 4)


## Cache condivisa: né il modello né il fornitore fanno parte della chiave.
func test_cache_is_shared_across_models_and_providers():
	var c := _cached_client("claude-opus-5-5")
	_replies = [_ok('{"text":"da claude"}')]
	var r1: Dictionary = await c.ask("s", "u", {"type": "object"})
	c.settings_reader = func(): return {"api_key": "k", "model": "claude-haiku-5-5", "consent": true}
	var r2: Dictionary = await c.ask("s", "u", {"type": "object"})
	assert_true(r2.cached, "other model")
	c.settings_reader = func(): return {"provider": "openai", "api_key": "k2", "model": "gpt-x", "consent": true}
	var r3: Dictionary = await c.ask("s", "u", {"type": "object"})
	assert_true(r3.cached, "other provider"); assert_eq(r3.data, {"text": "da claude"})
	assert_eq(r3.key, r1.key)
	c.settings_reader = func(): return {"provider": "deepseek", "api_key": "k3", "model": "d", "consent": true}
	var r4: Dictionary = await c.ask("s", "u", {"type": "object"})
	assert_true(r4.cached, "json_object provider, same canonical key")
	assert_eq(_sent.size(), 1)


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


func test_key_for_is_the_key_ask_uses_whatever_the_model():
	var c := _cached_client("claude-sonnet-5-5")
	_replies = [_ok('{"text":"a"}')]
	var r: Dictionary = await c.ask("s", "u", {"type": "object"})
	assert_eq(c.key_for("s", "u", {"type": "object"}), r.key)
	assert_eq(c.key_for("s", "u", {"type": "object"}), ClaudeClient.cache_key("s", "u", {"type": "object"}))
	c.settings_reader = func(): return {"provider": "gemini", "api_key": "k", "model": "g", "consent": true}
	assert_eq(c.key_for("s", "u", {"type": "object"}), r.key)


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


## Una rigenerazione fatta con un altro fornitore sovrascrive la voce: chi torna ad Anthropic vede la nuova.
func test_regeneration_with_another_provider_overwrites_the_shared_entry():
	var c := _cached_client()
	_replies = [_ok('{"text":"vecchia"}')]
	await c.ask("s", "u", {})
	c.settings_reader = func(): return {"provider": "zai", "api_key": "k", "model": "glm", "consent": true}
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"nuova"}')]]
	var fresh: Dictionary = await c.ask("s", "u-regenerate", {}, false)
	c.remember(c.key_for("s", "u", {}), fresh.data)
	c.settings_reader = _cfg("k", true)
	var r: Dictionary = await c.ask("s", "u", {})
	assert_true(r.cached); assert_eq(r.data, {"text": "nuova"}); assert_eq(_sent.size(), 2)


# --- Fornitori compatibili OpenAI ---


func _compat_body(content: String, finish := "stop") -> String:
	return JSON.stringify({"choices": [{"finish_reason": finish, "message": {"role": "assistant", "content": content}}]})


func _compat_client(provider: String, model := "m") -> ClaudeClient:
	var c := _cached_client()
	c.settings_reader = func(): return {"provider": provider, "api_key": "sk-SEGRETA", "model": model, "consent": true}
	return c


func test_ask_routes_to_the_active_provider():
	for id in ["openai", "deepseek", "gemini", "zai"]:
		var c := _compat_client(id, "modello-" + id)
		_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"%s"}' % id)]]
		var r: Dictionary = await c.ask("SYS", "USR", {"type": "object"})
		assert_true(r.ok, id); assert_eq(r.data, {"text": id}, id)
		assert_eq(_sent[0].url, TutorProviders.entry(id).url, id)
		assert_has(_sent[0].headers, "Authorization: Bearer sk-SEGRETA")
		assert_eq(JSON.parse_string(_sent[0].body).model, "modello-" + id, id)
		assert_eq(r.key, ClaudeClient.cache_key("SYS", "USR", {"type": "object"}), id)


func test_anthropic_is_the_default_and_unknown_providers_fall_back_to_it():
	for provider in [null, "boh"]:
		var c := _cached_client()
		c.settings_reader = func(): return {"provider": provider, "api_key": "k", "model": "claude-opus-5-5", "consent": true} \
			if provider != null else {"api_key": "k", "model": "claude-opus-5-5", "consent": true}
		_replies = [_ok('{"text":"a"}')]
		var r: Dictionary = await c.ask("s", "u", {})
		assert_true(r.ok); assert_eq(_sent[0].url, ClaudeClient.URL)


func test_empty_model_uses_the_providers_first_suggestion():
	var c := _compat_client("deepseek", "  ")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"a"}')]]
	await c.ask("s", "u", {})
	assert_eq(JSON.parse_string(_sent[0].body).model, TutorProviders.default_model("deepseek"))


## Senza schema garantito (json_object) un JSON non leggibile si richiede una volta sola.
func test_json_object_provider_retries_unreadable_json_once():
	var c := _compat_client("deepseek")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body("non json")],
		[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('```json\n{"text":"ok"}\n```')]]
	var r: Dictionary = await c.ask("s", "u", {})
	assert_true(r.ok); assert_eq(r.data, {"text": "ok"}); assert_eq(_sent.size(), 2)
	assert_eq(c.cache.size(), 1)
	c = _compat_client("zai")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body("non json")],
		[HTTPRequest.RESULT_SUCCESS, 200, _compat_body("ancora no")],
		[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"troppo tardi"}')]]
	r = await c.ask("s", "u", {})
	assert_false(r.ok); assert_eq(r.error, ClaudeClient.ERR_UNREADABLE); assert_eq(_sent.size(), 2)
	assert_eq(c.cache.size(), 0)


func test_schema_providers_and_other_errors_are_not_retried():
	var c := _compat_client("openai")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body("non json")]]
	var r: Dictionary = await c.ask("s", "u", {})
	assert_eq(r.error, ClaudeClient.ERR_UNREADABLE); assert_eq(_sent.size(), 1)
	c = _compat_client("deepseek")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 401, "{}"], [HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"x"}')]]
	r = await c.ask("s", "u", {})
	assert_eq(r.error, ClaudeClient.ERR_AUTH); assert_eq(_sent.size(), 1)
	c = _compat_client("zai")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"a":', "length")]]
	r = await c.ask("s", "u", {})
	assert_eq(r.error, ClaudeClient.ERR_TOO_LONG); assert_eq(_sent.size(), 1)


func test_compat_cache_file_holds_no_api_key_nor_schema_prompt():
	var c := _compat_client("deepseek")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"risposta"}')]]
	await c.ask("SISTEMA-UNICO", "MESSAGGIO-UNICO", {"title": "SCHEMA-UNICO"})
	var text := FileAccess.get_file_as_string(CACHE_PATH)
	assert_string_contains(text, "risposta")
	for secret in ["sk-SEGRETA", "SISTEMA-UNICO", "MESSAGGIO-UNICO", "SCHEMA-UNICO"]:
		assert_false(text.contains(secret), secret)


# --- Conversazione a più turni («Chiedi al tutor» come chat) ---

const HISTORY := [{"role": "user", "text": "D1", "images": [{"media_type": "image/jpeg", "data": "QUJD"}]},
	{"role": "assistant", "text": "{\"title\":\"R1\"}", "images": []},
	{"role": "user", "text": "D2", "images": []},
	{"role": "assistant", "text": "{\"title\":\"R2\"}", "images": []}]


func test_build_request_with_history_alternates_roles_and_ends_with_the_user():
	var r := ClaudeClient.build_request("k", "claude-opus-5-5", "SYS", "NUOVA", {"type": "object"}, [], HISTORY)
	var b: Dictionary = JSON.parse_string(r.body)
	var roles: Array = b.messages.map(func(m): return m.role)
	assert_eq(roles, ["user", "assistant", "user", "assistant", "user"])
	assert_eq(b.messages[0].content[0].type, "image", "a turn's images stay before its text")
	assert_eq(b.messages[0].content[1], {"type": "text", "text": "D1"})
	assert_eq(b.messages[1].content, "{\"title\":\"R1\"}")
	assert_eq(b.messages[2].content, "D2")
	assert_eq(b.messages[4].content, "NUOVA", "the new message is last: no assistant prefill")
	assert_eq(b.output_config.format.type, "json_schema", "still structured output")
	assert_eq(b.system[0].text, "SYS")


func test_build_request_without_history_is_unchanged():
	var a := ClaudeClient.build_request("k", "claude-opus-5-5", "S", "U", {})
	var b := ClaudeClient.build_request("k", "claude-opus-5-5", "S", "U", {}, [], [])
	assert_eq(a.body, b.body)


func test_a_follow_up_never_touches_the_cache():
	var c := _cached_client()
	_replies = [_ok('{"text":"uno"}'), _ok('{"text":"due"}')]
	var r: Dictionary = await c.ask("s", "u", {}, true, [], HISTORY)
	assert_true(r.ok); assert_eq(r.key, "")
	assert_eq(c.cache.size(), 0, "not written")
	c.cache.put(ClaudeClient.cache_key("s", "u", {}), {"text": "vecchia"})
	r = await c.ask("s", "u", {}, true, [], HISTORY)
	assert_eq(r.data.text, "due", "not read either")
	assert_eq(_sent.size(), 2)
	assert_eq(JSON.parse_string(_sent[0].body).messages.size(), 5)


func test_a_follow_up_reaches_compatible_providers_with_the_history():
	var c := _compat_client("openai")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"ok"}')]]
	var r: Dictionary = await c.ask("SYS", "NUOVA", {}, true, [], HISTORY)
	assert_true(r.ok)
	var roles: Array = JSON.parse_string(_sent[0].body).messages.map(func(m): return m.role)
	assert_eq(roles, ["system", "user", "assistant", "user", "assistant", "user"])


# --- Effort ---


func test_build_request_uses_effort():
	var b: Dictionary = JSON.parse_string(ClaudeClient.build_request("k", "claude-opus-5-5", "S", "U", {}, [], [], "high").body)
	assert_eq(b.output_config.effort, "high")
	b = JSON.parse_string(ClaudeClient.build_request("k", "claude-opus-5-5", "S", "U", {}).body)
	assert_eq(b.output_config.effort, "medium")


func test_unknown_effort_falls_back_to_medium():
	var b: Dictionary = JSON.parse_string(ClaudeClient.build_request("k", "claude-opus-5-5", "S", "U", {}, [], [], "max").body)
	assert_eq(b.output_config.effort, "medium")
	var o: Dictionary = JSON.parse_string(OpenAICompat.build_request(TutorProviders.entry("openai"), "k", "m", "S", "U", {}, [], [], "max").body)
	assert_eq(o.reasoning_effort, "medium")


func test_cache_key_depends_on_effort():
	assert_eq(ClaudeClient.CACHE_VERSION, 2)
	assert_ne(ClaudeClient.cache_key("s", "u", {}, "low"), ClaudeClient.cache_key("s", "u", {}, "high"))
	assert_eq(ClaudeClient.cache_key("s", "u", {}, "low"), ClaudeClient.cache_key("s", "u", {}, "low"))
	assert_eq(ClaudeClient.cache_key("s", "u", {}, "max"), ClaudeClient.cache_key("s", "u", {}))
	assert_ne(_cached_client().key_for("s", "u", {}, "low"), _cached_client().key_for("s", "u", {}, "high"))


func test_low_then_high_is_not_a_cache_hit():
	var c := _cached_client()
	_replies = [_ok('{"text":"a"}'), _ok('{"text":"b"}')]
	await c.ask("s", "u", {}, true, [], [], "low")
	var r: Dictionary = await c.ask("s", "u", {}, true, [], [], "high")
	assert_eq(_sent.size(), 2); assert_false(r.get("cached", false))
	var again: Dictionary = await c.ask("s", "u", {}, true, [], [], "low")
	assert_true(again.cached); assert_eq(_sent.size(), 2)


func test_400_with_effort_retries_once_without():
	var c := _compat_client("openai")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 400, '{"error":{"message":"bad reasoning_effort"}}'],
		[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"ok"}')]]
	var r: Dictionary = await c.ask("s", "u", {}, true, [], [], "high")
	assert_true(r.ok); assert_eq(_sent.size(), 2)
	assert_true(JSON.parse_string(_sent[0].body).has("reasoning_effort"))
	assert_false(JSON.parse_string(_sent[1].body).has("reasoning_effort"))
	# A second 400 is not retried again.
	c = _compat_client("openai")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 400, "{}"], [HTTPRequest.RESULT_SUCCESS, 400, "{}"], _ok("{}")]
	r = await c.ask("s", "u", {})
	assert_false(r.ok); assert_eq(_sent.size(), 2)


func test_400_with_anthropic_effort_retries_without_it():
	var c := _cached_client()
	_replies = [[HTTPRequest.RESULT_SUCCESS, 400, "{}"], _ok('{"text":"ok"}')]
	var r: Dictionary = await c.ask("s", "u", {})
	assert_true(r.ok); assert_eq(_sent.size(), 2)
	var b: Dictionary = JSON.parse_string(_sent[1].body)
	assert_false(b.output_config.has("effort")); assert_true(b.output_config.has("format"))


func test_400_without_effort_param_is_not_retried():
	var c := _compat_client("deepseek")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 400, "{}"], [HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"ok"}')]]
	var r: Dictionary = await c.ask("s", "u", {})
	assert_false(r.ok); assert_eq(_sent.size(), 1)


func test_provider_without_effort_ignores_saved_value():
	var c := _compat_client("deepseek")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"ok"}')]]
	var r: Dictionary = await c.ask("s", "u", {}, true, [], [], "high")
	assert_true(r.ok)
	var b: Dictionary = JSON.parse_string(_sent[0].body)
	assert_false(b.has("reasoning_effort")); assert_false(b.has("effort"))


# --- Cancelling a request (ClaudeRequest) ---

## Slow fake transport: waits two frames, then answers with the next queued reply.
func _slow_transport(req: Dictionary, _handle = null) -> Array:
	_sent.append(req)
	await get_tree().process_frame
	await get_tree().process_frame
	return _replies.pop_front() if not _replies.is_empty() else [HTTPRequest.RESULT_CANT_CONNECT, 0, ""]


func test_cancel_during_request_returns_cancelled():
	var c := _cached_client()
	c.transport = _slow_transport
	_replies = [_ok('{"text":"tardi"}')]
	var h := ClaudeRequest.new()
	var pending := [{}]
	var run := func() -> void: pending[0] = await c.ask("s", "u", {}, true, [], [], "medium", h)
	run.call()
	await get_tree().process_frame
	c.cancel(h)
	for _i in 4:
		await get_tree().process_frame
	var r: Dictionary = pending[0]
	assert_true(r.get("cancelled", false)); assert_false(r.ok)
	assert_eq(r.error, "Richiesta annullata.")
	assert_null(c.recall(ClaudeClient.cache_key("s", "u", {})), "a cancelled answer is never cached")


## The caller's code after `await ask(...)` runs after `cancel` has returned, never inside it.
func test_cancel_delivers_the_answer_deferred():
	var c := _cached_client()
	c.transport = func(_req: Dictionary, h = null) -> Array:
		return await h._done
	var h := ClaudeRequest.new()
	var after := [false]
	var run := func() -> void:
		await c.ask("s", "u", {}, true, [], [], "medium", h)
		after[0] = true
	run.call()
	await get_tree().process_frame
	c.cancel(h)
	assert_false(after[0], "the code after the await has not run when cancel returns")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(after[0])


func test_cancel_after_completion_is_a_noop():
	var c := _cached_client()
	_replies = [_ok('{"text":"fatto"}')]
	var h := ClaudeRequest.new()
	var r: Dictionary = await c.ask("s", "u", {}, true, [], [], "medium", h)
	assert_true(r.ok)
	c.cancel(h)
	assert_false(h.cancelled)
	assert_eq(c.recall(r.key), {"text": "fatto"})


## Ruling: a cancel in the frame of a cache hit wins; the caller gets "cancelled", not the cached answer.
func test_cancel_on_cache_hit():
	var c := _cached_client()
	_replies = [_ok('{"text":"a"}')]
	await c.ask("s", "u", {})
	var h := ClaudeRequest.new()
	var pending := [{}]
	var run := func() -> void: pending[0] = await c.ask("s", "u", {}, true, [], [], "medium", h)
	run.call()
	c.cancel(h)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(pending[0].get("cancelled", false))
	assert_eq(pending[0].error, "Richiesta annullata.")
	assert_eq(_sent.size(), 1)


func test_attempt_started_emitted():
	var c := _compat_client("deepseek")
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body("non json")],
		[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"ok"}')]]
	var h := ClaudeRequest.new()
	var seen := []
	h.attempt_started.connect(func(n: int) -> void: seen.append(n))
	var r: Dictionary = await c.ask("s", "u", {}, true, [], [], "medium", h)
	assert_true(r.ok)
	assert_eq(seen, [1, 2])


func test_cancelled_stops_json_object_retry():
	var c := _compat_client("deepseek")
	c.transport = _slow_transport
	_replies = [[HTTPRequest.RESULT_SUCCESS, 200, _compat_body("non json")],
		[HTTPRequest.RESULT_SUCCESS, 200, _compat_body('{"text":"ok"}')]]
	var h := ClaudeRequest.new()
	var pending := [{}]
	var run := func() -> void: pending[0] = await c.ask("s", "u", {}, true, [], [], "medium", h)
	run.call()
	await get_tree().process_frame
	c.cancel(h)
	for _i in 4:
		await get_tree().process_frame
	assert_true(pending[0].get("cancelled", false))
	assert_eq(_sent.size(), 1, "no second attempt after a cancel")
