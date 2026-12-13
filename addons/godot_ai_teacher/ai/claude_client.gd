@tool
class_name ClaudeClient
extends Node
## One-shot client for the tutor's model calls with structured JSON output. Anthropic (the
## default) goes through the native Messages API below; the other providers of TutorProviders
## through OpenAICompat. Never logs or prints the API key, headers or body.

const URL := "https://api.anthropic.com/v1/messages"
const API_VERSION := "2026-10-21"
const BETA_FALLBACK := "server-side-fallback-2026-07-01"
const FALLBACK_MODELS := ["claude-opus-5-5", "claude-sonnet-5-5"]
## Bump when the request or answer format changes: older cached answers are then never matched.
const CACHE_VERSION := 1

const ERR_NO_KEY := "Manca la API key. Aprila da Impostazioni nel pannello Tutor."
const ERR_NO_CONSENT := "Serve il tuo consenso all'invio del progetto al fornitore del modello."
const ERR_NETWORK := "Non riesco a contattare il modello. Controlla la connessione e riprova."
const ERR_AUTH := "La API key non è valida o non ha i permessi."
const ERR_RATE := "Troppe richieste o credito esaurito. Riprova tra poco."
const ERR_OVERLOAD := "Il modello è momentaneamente sovraccarico. Riprova tra poco."
const ERR_REFUSAL := "Il modello ha rifiutato questa richiesta."
const ERR_TOO_LONG := "La risposta era troppo lunga ed è stata interrotta. Riprova."
const ERR_REJECTED := "Richiesta rifiutata: %s"
const ERR_UNREADABLE := "Risposta del modello non leggibile. Riprova."


## `images`: {"media_type", "data" (base64)} sent before the text, in order (TutorAttachments.images).
## Without images the user content stays a plain string, as before images existed.
## `history`: earlier turns of a chat ({"role": "user"/"assistant", "text", "images"}, alternating, the
## first a user turn, the last an assistant one: TutorChat.history), sent before the new user message,
## which is always the last one (no assistant prefill).
static func build_request(api_key: String, model: String, system: String, user: String, schema: Dictionary,
		images: Array = [], history: Array = []) -> Dictionary:
	var headers := PackedStringArray([
		"content-type: application/json",
		"x-api-key: " + api_key,
		"anthropic-version: " + API_VERSION,
	])
	var body := {
		"model": model,
		"max_tokens": 16000,
		"system": [{"type": "text", "text": system, "cache_control": {"type": "ephemeral"}}],
		"messages": turns(history, user, images, ClaudeClient._content),
		"output_config": {"effort": "medium", "format": {"type": "json_schema", "schema": schema}},
	}
	if model in FALLBACK_MODELS:
		body["fallbacks"] = "default"
		headers.append("anthropic-beta: " + BETA_FALLBACK)
	return {"url": URL, "headers": headers, "body": JSON.stringify(body)}


## The `messages` list shared by both formats: `history`, then the new user message. A message with
## images gets `content_of(text, images)`; one without keeps a plain string.
static func turns(history: Array, user: String, images: Array, content_of: Callable) -> Array:
	var out: Array = []
	for m in history:
		var imgs: Array = m.get("images", []) if m is Dictionary else []
		var text := str(m.get("text", "")) if m is Dictionary else ""
		out.append({"role": "assistant" if m is Dictionary and m.get("role") == "assistant" else "user",
			"content": text if imgs.is_empty() else content_of.call(text, imgs)})
	out.append({"role": "user", "content": user if images.is_empty() else content_of.call(user, images)})
	return out


static func _content(user: String, images: Array) -> Array:
	var parts: Array = []
	for img in images:
		parts.append({"type": "image", "source": {"type": "base64", "media_type": str(img.media_type),
			"data": str(img.data)}})
	parts.append({"type": "text", "text": user})
	return parts


static func _json(text: String) -> Variant:
	var j := JSON.new()  # instance parse() reports errors silently, unlike parse_string()
	if j.parse(text) != OK:
		return null
	return j.data


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "data": {}, "error": TutorLang.t(msg)}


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
		return _fail(TutorLang.message(ERR_REJECTED, [msg]))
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


## Returns {"provider", "api_key", "model", "consent"} of the active provider ("provider" missing or
## unknown: Anthropic); replaceable so tests never touch real settings.
var settings_reader: Callable = _read_tutor_settings
## Optional ResponseCache: null means every ask is a request, as before the cache existed.
var cache: ResponseCache = null
## Test seam: if valid, `transport.call(request)` -> [result, http_code, body_text] replaces HTTPRequest.
var transport := Callable()


static func _read_tutor_settings() -> Dictionary:
	return {"provider": TutorSettings.provider(), "api_key": TutorSettings.api_key(), "model": TutorSettings.model(),
		"consent": TutorSettings.consent()}


## SHA-256 hex of the canonical request (before any per-provider adaptation). The system prompt states
## the language of the answer, so each language has its own answers. Neither the provider
## nor the model is part of it: a saved answer is shared by all of them. JSON.stringify sorts
## dictionary keys, so equal schemas give the same key whatever their key order.
static func cache_key(system: String, user: String, schema: Dictionary, version := CACHE_VERSION) -> String:
	return JSON.stringify([version, system, user, schema]).sha256_text()


## Successful answers carry "key" (pass it to `forget` if the caller rejects the answer) and, when
## served from the cache, "cached": true. `use_cache` false: neither read nor write the cache.
## `images` ({"media_type", "data"}, see build_request) go before the text; a request with images
## never touches the cache (its answer has no "key"), and the images are never stored anywhere.
## `history` (see build_request): the earlier turns of a chat; a request with history never touches
## the cache either (only the first message of a chat does).
func ask(system: String, user: String, schema: Dictionary, use_cache := true, images: Array = [],
		history: Array = []) -> Dictionary:
	var plain := images.is_empty() and history.is_empty()
	if not plain:
		use_cache = false
	var cfg: Dictionary = settings_reader.call()
	var key := str(cfg.get("api_key", "")).strip_edges()
	if key.is_empty():
		return _fail(ERR_NO_KEY)
	if not bool(cfg.get("consent", false)):
		return _fail(ERR_NO_CONSENT)
	if not is_inside_tree():
		return _fail(ERR_NETWORK)
	var provider := str(cfg.get("provider", TutorProviders.DEFAULT))
	var p := TutorProviders.entry(provider)  # Anthropic's for an unknown id.
	var model := str(cfg.get("model", "")).strip_edges()
	if model.is_empty():
		model = str(p.models[0])
	var ckey := cache_key(system, user, schema)  # Same as key_for().
	var hit: Variant = cache.get_entry(ckey) if use_cache and cache != null else null
	if hit is Dictionary:
		# Callers expect a call to take at least a frame (the UI may rebuild on the answer).
		await get_tree().process_frame
		return {"ok": true, "data": hit, "error": "", "cached": true, "key": ckey}
	var compat: bool = p.kind == "openai_compat"
	var req := OpenAICompat.build_request(p, key, model, system, user, schema, images, history) if compat \
		else build_request(key, model, system, user, schema, images, history)
	# Without a schema enforced by the provider, unreadable JSON is asked for once more. Answers
	# that parse but break the shape are TutorAI's job (validation and its own retry).
	var tries := 2 if compat and p.json_mode == "json_object" else 1
	var r := {}
	for i in tries:
		var res: Array
		if transport.is_valid():
			res = await transport.call(req)
		else:
			res = await _send(req)
		if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
			return _fail(ERR_NETWORK)
		r = OpenAICompat.parse_response(int(res[1]), str(res[2])) if compat else parse_response(int(res[1]), str(res[2]))
		if r.ok or r.error != TutorLang.t(ERR_UNREADABLE):
			break
	if r.ok:
		r["key"] = ckey if plain else ""
		if use_cache and cache != null:
			cache.put(ckey, r.data)
	return r


## Drops an answer the caller rejected after `ask` returned it, so a retry asks the model again.
func forget(ckey: String) -> void:
	if cache != null and ckey != "":
		cache.erase(ckey)


## The key `ask` would use for this request, whatever the provider and model.
func key_for(system: String, user: String, schema: Dictionary) -> String:
	return cache_key(system, user, schema)


## Stores `data` under `ckey`: a regenerated answer replaces the one served for the original
## request (its `key_for`). Callers pass only answers they accepted.
func remember(ckey: String, data: Dictionary) -> void:
	if cache != null and ckey != "":
		cache.put(ckey, data)


## The data stored under `ckey` (a copy), or null. Local only: no key or consent needed.
func recall(ckey: String) -> Variant:
	return cache.get_entry(ckey) if cache != null and ckey != "" else null


func _send(req: Dictionary) -> Array:
	var http := HTTPRequest.new()
	http.timeout = 300
	add_child(http)
	var err := http.request(req["url"], req["headers"], HTTPClient.METHOD_POST, req["body"])
	if err != OK:
		http.queue_free()
		return [HTTPRequest.RESULT_CANT_CONNECT, 0, ""]
	var res: Array = await http.request_completed
	http.queue_free()
	return [res[0], res[1], (res[3] as PackedByteArray).get_string_from_utf8()]
