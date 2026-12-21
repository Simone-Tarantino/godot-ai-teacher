@tool
class_name OpenAICompat
extends RefCounted
## Request and answer of the OpenAI-compatible `/chat/completions` endpoints (OpenAI, DeepSeek,
## Gemini, Z.ai), with the same contract as ClaudeClient: {"ok", "data", "error"}.
## Never logs or prints the API key, headers or body.

const SCHEMA_NAME := "tutor_answer"
## Appended to the system prompt sent in json_object mode (never to the one used for the cache key).
const JSON_INSTRUCTION := "Formato della risposta: rispondi solo con un oggetto JSON valido, senza altro testo prima o dopo e senza recinti di codice. L'oggetto deve rispettare questo JSON Schema:\n%s"
const REFUSAL_REASONS := ["content_filter", "sensitive"]
const OVERLOAD_REASONS := ["insufficient_system_resource"]


## `provider`: an entry of TutorProviders with kind "openai_compat". `images` ({"media_type", "data"}
## in base64) go before the text as `image_url` parts with a data URL; without images the user content
## stays a plain string. `history`: the earlier turns of a chat (see ClaudeClient.build_request), between
## the system message and the new user message. `effort` goes in the provider's effort parameter, if it has one.
static func build_request(provider: Dictionary, api_key: String, model: String, system: String, user: String,
		schema: Dictionary, images: Array = [], history: Array = [], effort := "medium") -> Dictionary:
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + api_key,
	])
	var sys := system
	var format: Dictionary
	if provider.get("json_mode") == "json_schema":
		format = {"type": "json_schema", "json_schema": {"name": SCHEMA_NAME, "strict": true, "schema": schema}}
	else:
		format = {"type": "json_object"}
		sys += "\n\n" + JSON_INSTRUCTION % JSON.stringify(schema)
	var body := {
		"model": model,
		"messages": [{"role": "system", "content": sys}] + ClaudeClient.turns(history, user, images, OpenAICompat._content),
		"response_format": format,
	}
	body[str(provider.get("max_tokens_param", "max_tokens"))] = int(provider.get("max_tokens", 16000))
	var effort_param := str(provider.get("effort", ""))
	if not effort_param.is_empty():
		body[effort_param] = TutorProviders.normalize_effort(effort)
	return {"url": str(provider.url), "headers": headers, "body": JSON.stringify(body)}


static func _content(user: String, images: Array) -> Array:
	var parts: Array = []
	for img in images:
		parts.append({"type": "image_url", "image_url": {"url": "data:%s;base64,%s" % [str(img.media_type), str(img.data)]}})
	parts.append({"type": "text", "text": user})
	return parts


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "data": {}, "error": TutorLang.t(msg)}


static func _json(text: String) -> Variant:
	var j := JSON.new()  # instance parse() reports errors silently, unlike parse_string()
	if j.parse(text) != OK:
		return null
	return j.data


## The text without the ```json … ``` fence some models wrap around JSON.
static func strip_fence(text: String) -> String:
	var t := text.strip_edges()
	if not t.begins_with("```"):
		return t
	var nl := t.find("\n")
	t = t.substr(nl + 1) if nl >= 0 else t.substr(3)
	if t.ends_with("```"):
		t = t.substr(0, t.length() - 3)
	return t.strip_edges()


static func parse_response(http_code: int, body_text: String) -> Dictionary:
	if http_code == 0:
		return _fail(ClaudeClient.ERR_NETWORK)
	var parsed: Variant = _json(body_text)
	if http_code != 200:
		if http_code == 401 or http_code == 403:
			return _fail(ClaudeClient.ERR_AUTH)
		if http_code == 429:
			return _fail(ClaudeClient.ERR_RATE)
		if http_code >= 500:
			return _fail(ClaudeClient.ERR_OVERLOAD)
		if parsed is Array and not parsed.is_empty():
			parsed = parsed[0]  # Gemini may wrap the error in a list.
		var msg := ""
		if parsed is Dictionary and parsed.get("error") is Dictionary:
			var m: Variant = parsed["error"].get("message", "")
			msg = m if m is String else ""
		if msg.to_lower().contains("api key"):
			return _fail(ClaudeClient.ERR_AUTH)  # Gemini answers 400, not 401, to a bad key.
		return _fail(TutorLang.message(ClaudeClient.ERR_REJECTED, [msg.left(200)]))
	if not (parsed is Dictionary and parsed.get("choices") is Array and not parsed.choices.is_empty() \
			and parsed.choices[0] is Dictionary):
		return _fail(ClaudeClient.ERR_UNREADABLE)
	var choice: Dictionary = parsed.choices[0]
	var finish := str(choice.get("finish_reason", ""))
	if finish == "length":
		return _fail(ClaudeClient.ERR_TOO_LONG)
	if finish in REFUSAL_REASONS:
		return _fail(ClaudeClient.ERR_REFUSAL)
	if finish in OVERLOAD_REASONS:
		return _fail(ClaudeClient.ERR_OVERLOAD)
	var message: Variant = choice.get("message")
	if not message is Dictionary:
		return _fail(ClaudeClient.ERR_UNREADABLE)
	var refusal: Variant = message.get("refusal")
	if refusal is String and not refusal.strip_edges().is_empty():
		return _fail(ClaudeClient.ERR_REFUSAL)
	var content: Variant = message.get("content")
	if not content is String:
		return _fail(ClaudeClient.ERR_UNREADABLE)
	var data: Variant = _json(strip_fence(content))
	if not data is Dictionary:
		# Prose around the JSON ("Ecco: {...}"): keep what lies between the outer braces.
		var a: int = content.find("{")
		var b: int = content.rfind("}")
		if a >= 0 and b > a:
			data = _json(content.substr(a, b - a + 1))
	if data is Dictionary:
		return {"ok": true, "data": data, "error": ""}
	return _fail(ClaudeClient.ERR_UNREADABLE)
