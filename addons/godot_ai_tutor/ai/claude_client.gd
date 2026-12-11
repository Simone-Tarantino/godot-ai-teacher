@tool
class_name ClaudeClient
extends Node
## One-shot client for the Claude Messages API with JSON-schema structured output.
## Never logs or prints the API key, headers or body.

const URL := "https://api.anthropic.com/v1/messages"
const API_VERSION := "2026-10-21"
const BETA_FALLBACK := "server-side-fallback-2026-07-01"
const FALLBACK_MODELS := ["claude-opus-5-5", "claude-sonnet-5-5"]

const ERR_NO_KEY := "Manca la API key. Aprila da Impostazioni nel pannello Tutor."
const ERR_NO_CONSENT := "Serve il tuo consenso all'invio del progetto ad Anthropic."
const ERR_NETWORK := "Non riesco a contattare Claude. Controlla la connessione e riprova."
const ERR_AUTH := "La API key non è valida o non ha i permessi."
const ERR_RATE := "Troppe richieste o credito esaurito. Riprova tra poco."
const ERR_OVERLOAD := "Claude è momentaneamente sovraccarico. Riprova tra poco."
const ERR_REFUSAL := "Claude ha rifiutato questa richiesta."
const ERR_TOO_LONG := "La risposta era troppo lunga ed è stata interrotta. Riprova."
const ERR_UNREADABLE := "Risposta di Claude non leggibile. Riprova."


static func build_request(api_key: String, model: String, system: String, user: String, schema: Dictionary) -> Dictionary:
	var headers := PackedStringArray([
		"content-type: application/json",
		"x-api-key: " + api_key,
		"anthropic-version: " + API_VERSION,
	])
	var body := {
		"model": model,
		"max_tokens": 16000,
		"system": [{"type": "text", "text": system, "cache_control": {"type": "ephemeral"}}],
		"messages": [{"role": "user", "content": user}],
		"output_config": {"effort": "medium", "format": {"type": "json_schema", "schema": schema}},
	}
	if model in FALLBACK_MODELS:
		body["fallbacks"] = "default"
		headers.append("anthropic-beta: " + BETA_FALLBACK)
	return {"url": URL, "headers": headers, "body": JSON.stringify(body)}


static func _json(text: String) -> Variant:
	var j := JSON.new()  # instance parse() reports errors silently, unlike parse_string()
	if j.parse(text) != OK:
		return null
	return j.data


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "data": {}, "error": msg}


static func parse_response(http_code: int, body_text: String) -> Dictionary:
	if http_code == 0:
		return _fail(ERR_NETWORK)
	var parsed: Variant = _json(body_text)
	if http_code != 200:
		if http_code == 401 or http_code == 403:
			return _fail(ERR_AUTH)
		if http_code == 429:
			return _fail(ERR_RATE)
		if http_code >= 500:
			return _fail(ERR_OVERLOAD)
		var msg := ""
		if parsed is Dictionary and parsed.get("error") is Dictionary:
			var m: Variant = parsed["error"].get("message", "")
			msg = m if m is String else ""
		return _fail("Richiesta rifiutata: " + msg)
	if not (parsed is Dictionary):
		return _fail(ERR_UNREADABLE)
	var stop := str(parsed.get("stop_reason", ""))
	if stop == "refusal":
		return _fail(ERR_REFUSAL)
	if stop == "max_tokens":
		return _fail(ERR_TOO_LONG)
	var content: Variant = parsed.get("content")
	if not (content is Array):
		return _fail(ERR_UNREADABLE)
	for block in content:
		if block is Dictionary and block.get("type") == "text":
			var data: Variant = _json(str(block.get("text", "")))
			if data is Dictionary:
				return {"ok": true, "data": data, "error": ""}
			return _fail(ERR_UNREADABLE)
	return _fail(ERR_UNREADABLE)


## Returns {"api_key", "model", "consent"}; replaceable so tests never touch real settings.
var settings_reader: Callable = _read_tutor_settings


static func _read_tutor_settings() -> Dictionary:
	return {"api_key": TutorSettings.api_key(), "model": TutorSettings.model(), "consent": TutorSettings.consent()}


func ask(system: String, user: String, schema: Dictionary) -> Dictionary:
	var cfg: Dictionary = settings_reader.call()
	var key := str(cfg.get("api_key", "")).strip_edges()
	if key.is_empty():
		return _fail(ERR_NO_KEY)
	if not bool(cfg.get("consent", false)):
		return _fail(ERR_NO_CONSENT)
	if not is_inside_tree():
		return _fail(ERR_NETWORK)
	var req := build_request(key, str(cfg.get("model", TutorSettings.model())), system, user, schema)
	var http := HTTPRequest.new()
	http.timeout = 180
	add_child(http)
	var err := http.request(req["url"], req["headers"], HTTPClient.METHOD_POST, req["body"])
	if err != OK:
		http.queue_free()
		return _fail(ERR_NETWORK)
	var res: Array = await http.request_completed
	http.queue_free()
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
		return _fail(ERR_NETWORK)
	return parse_response(int(res[1]), (res[3] as PackedByteArray).get_string_from_utf8())
