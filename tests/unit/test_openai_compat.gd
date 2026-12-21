extends GutTest
## OpenAICompat: richiesta e risposta per i fornitori compatibili con /chat/completions.

const SCHEMA := {"type": "object", "properties": {"text": {"type": "string"}}, "required": ["text"],
	"additionalProperties": false}


func _body(content: Variant, finish := "stop", refusal: Variant = null) -> String:
	return JSON.stringify({"choices": [{"index": 0, "finish_reason": finish,
		"message": {"role": "assistant", "content": content, "refusal": refusal}}]})


func test_json_schema_request():
	var p := TutorProviders.entry("openai")
	var r := OpenAICompat.build_request(p, "sk-SEGRETA", "gpt-x", "SYS", "USR", SCHEMA)
	assert_eq(r.url, p.url)
	assert_has(r.headers, "Authorization: Bearer sk-SEGRETA")
	assert_has(r.headers, "Content-Type: application/json")
	var b: Dictionary = JSON.parse_string(r.body)
	assert_eq(b.model, "gpt-x")
	assert_eq(b.messages, [{"role": "system", "content": "SYS"}, {"role": "user", "content": "USR"}])
	assert_eq(b.response_format.type, "json_schema")
	assert_eq(b.response_format.json_schema.strict, true)
	assert_eq(b.response_format.json_schema.schema, SCHEMA)
	assert_true(str(b.response_format.json_schema.name) != "")
	assert_eq(int(b.max_completion_tokens), int(p.max_tokens))
	assert_false(b.has("max_tokens"))
	assert_false(r.body.contains("sk-SEGRETA"), "the key is only in the header")


func test_json_object_request_puts_the_schema_in_the_system_prompt():
	var p := TutorProviders.entry("deepseek")
	var r := OpenAICompat.build_request(p, "k", "deepseek-x", "SYS", "USR", SCHEMA)
	var b: Dictionary = JSON.parse_string(r.body)
	assert_eq(b.response_format, {"type": "json_object"})
	var sys: String = b.messages[0].content
	assert_true(sys.begins_with("SYS\n\n"))
	assert_string_contains(sys, "JSON")
	assert_string_contains(sys, JSON.stringify(SCHEMA))
	assert_eq(b.messages[1].content, "USR")
	assert_eq(int(b.max_tokens), int(p.max_tokens))
	assert_false(b.has("max_completion_tokens"))


func test_parse_ok_and_fenced_json():
	var r := OpenAICompat.parse_response(200, _body('{"text":"ciao"}'))
	assert_true(r.ok); assert_eq(r.data, {"text": "ciao"}); assert_eq(r.error, "")
	for fenced in ['```json\n{"text":"a"}\n```', '```\n{"text":"a"}\n```', '  ```JSON\n{"text":"a"}```  ']:
		r = OpenAICompat.parse_response(200, _body(fenced))
		assert_true(r.ok, fenced); assert_eq(r.data, {"text": "a"}, fenced)


func test_parse_http_errors():
	assert_eq(OpenAICompat.parse_response(0, "").error, ClaudeClient.ERR_NETWORK)
	assert_eq(OpenAICompat.parse_response(401, "{}").error, ClaudeClient.ERR_AUTH)
	assert_eq(OpenAICompat.parse_response(403, "").error, ClaudeClient.ERR_AUTH)
	assert_eq(OpenAICompat.parse_response(429, "{}").error, ClaudeClient.ERR_RATE)
	assert_eq(OpenAICompat.parse_response(500, "").error, ClaudeClient.ERR_OVERLOAD)
	assert_eq(OpenAICompat.parse_response(503, "").error, ClaudeClient.ERR_OVERLOAD)
	assert_eq(OpenAICompat.parse_response(400, '{"error":{"message":"bad"}}').error, "Richiesta rifiutata: bad")
	assert_eq(OpenAICompat.parse_response(400, '[{"error":{"message":"bad"}}]').error, "Richiesta rifiutata: bad")
	assert_eq(OpenAICompat.parse_response(400, '{"error":{"message":null}}').error, "Richiesta rifiutata: ")
	assert_eq(OpenAICompat.parse_response(404, "<html>").error, "Richiesta rifiutata: ")


func test_parse_finish_reasons_and_refusal():
	assert_eq(OpenAICompat.parse_response(200, _body('{"text":', "length")).error, ClaudeClient.ERR_TOO_LONG)
	assert_eq(OpenAICompat.parse_response(200, _body("", "content_filter")).error, ClaudeClient.ERR_REFUSAL)
	assert_eq(OpenAICompat.parse_response(200, _body("", "sensitive")).error, ClaudeClient.ERR_REFUSAL)
	assert_eq(OpenAICompat.parse_response(200, _body(null, "stop", "Non posso aiutarti.")).error, ClaudeClient.ERR_REFUSAL)
	assert_eq(OpenAICompat.parse_response(200, _body("", "insufficient_system_resource")).error, ClaudeClient.ERR_OVERLOAD)


func test_parse_unreadable_shapes():
	for body in ["<html>", "[]", "{}", '{"choices":[]}', '{"choices":[1]}', '{"choices":[{"message":"x"}]}',
			_body(null), _body("non json"), _body("[1]"), _body("   "), _body('{"text":')]:
		var r := OpenAICompat.parse_response(200, body)
		assert_false(r.ok, body)
		assert_eq(r.error, ClaudeClient.ERR_UNREADABLE, body)


func test_bad_key_answered_with_400_is_an_auth_error() -> void:
	var r := OpenAICompat.parse_response(400, '[{"error":{"message":"API key not valid. Please pass a valid API key."}}]')
	assert_eq(r.error, ClaudeClient.ERR_AUTH)


func test_long_provider_error_is_cut() -> void:
	var r := OpenAICompat.parse_response(400, JSON.stringify({"error": {"message": "x".repeat(900)}}))
	assert_eq(r.error.length(), "Richiesta rifiutata: ".length() + 200)


func test_json_with_prose_around_it_is_read() -> void:
	var body := JSON.stringify({"choices": [{"finish_reason": "stop",
		"message": {"content": "Ecco:\n```json\n{\"a\": 1}\n```\nFatto."}}]})
	var r := OpenAICompat.parse_response(200, body)
	assert_true(r.ok)
	assert_eq(int(r.data.a), 1)


func test_history_goes_between_the_system_prompt_and_the_new_message() -> void:
	var p := TutorProviders.entry("openai")
	var history := [{"role": "user", "text": "D1", "images": [{"media_type": "image/jpeg", "data": "QUJD"}]},
		{"role": "assistant", "text": "{\"title\":\"R1\"}", "images": []}]
	var r := OpenAICompat.build_request(p, "k", "gpt-x", "SYS", "NUOVA", SCHEMA, [], history)
	var b: Dictionary = JSON.parse_string(r.body)
	assert_eq(b.messages.size(), 4)
	assert_eq(b.messages[0], {"role": "system", "content": "SYS"})
	assert_eq(b.messages[1].role, "user")
	assert_eq(b.messages[1].content[0], {"type": "image_url", "image_url": {"url": "data:image/jpeg;base64,QUJD"}})
	assert_eq(b.messages[1].content[1], {"type": "text", "text": "D1"})
	assert_eq(b.messages[2], {"role": "assistant", "content": "{\"title\":\"R1\"}"})
	assert_eq(b.messages[3], {"role": "user", "content": "NUOVA"})
	var plain := OpenAICompat.build_request(p, "k", "gpt-x", "SYS", "NUOVA", SCHEMA)
	assert_eq(JSON.parse_string(plain.body).messages.size(), 2, "without history: as before")


func test_openai_compat_effort():
	for id in ["openai", "gemini"]:
		var b: Dictionary = JSON.parse_string(OpenAICompat.build_request(TutorProviders.entry(id), "k", "m", "S", "U", SCHEMA, [], [], "low").body)
		assert_eq(b.reasoning_effort, "low", id)
	for id in ["deepseek", "zai"]:
		var b: Dictionary = JSON.parse_string(OpenAICompat.build_request(TutorProviders.entry(id), "k", "m", "S", "U", SCHEMA, [], [], "low").body)
		assert_false(b.has("reasoning_effort"), id)
