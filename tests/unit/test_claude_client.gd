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

func test_ask_guards():
	var c := ClaudeClient.new()
	add_child_autofree(c)
	var r: Dictionary = await c.ask("s", "u", {})
	assert_false(r.ok)
	assert_eq(r.error, "Manca la API key. Aprila da Impostazioni nel pannello Tutor.")
	assert_eq(c.get_child_count(), 0)

func test_ask_outside_tree_returns_network_error():
	var c := ClaudeClient.new()
	var r: Dictionary = await c.ask("s", "u", {})
	assert_eq(r.error, "Manca la API key. Aprila da Impostazioni nel pannello Tutor.")
	c.free()
