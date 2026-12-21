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
const CACHE_VERSION := 2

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
const ERR_CANCELLED := "Richiesta annullata."


## `images`: {"media_type", "data" (base64)} sent before the text, in order (TutorAttachments.images).
## Without images the user content stays a plain string, as before images existed.
## `history`: earlier turns of a chat ({"role": "user"/"assistant", "text", "images"}, alternating, the
## first a user turn, the last an assistant one: TutorChat.history), sent before the new user message,
## which is always the last one (no assistant prefill). `effort`: low/medium/high, anything else is medium.
static func build_request(api_key: String, model: String, system: String, user: String, schema: Dictionary,
		images: Array = [], history: Array = [], effort := "medium") -> Dictionary:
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
		"output_config": {"effort": TutorProviders.normalize_effort(effort), "format": {"type": "json_schema", "schema": schema}},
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


static func _cancelled() -> Dictionary:
	return {"ok": false, "data": {}, "error": TutorLang.t(ERR_CANCELLED), "cancelled": true}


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
## Test seam: if valid, `transport.call(request, handle)` -> [result, http_code, body_text] replaces HTTPRequest
## (`handle` may be null).
var transport := Callable()


static func _read_tutor_settings() -> Dictionary:
	return {"provider": TutorSettings.provider(), "api_key": TutorSettings.api_key(), "model": TutorSettings.model(),
		"consent": TutorSettings.consent()}


## SHA-256 hex of the canonical request (before any per-provider adaptation). The system prompt states
## the language of the answer, so each language has its own answers. Neither the provider
## nor the model is part of it (the effort is): a saved answer is shared by all of them. JSON.stringify sorts
## dictionary keys, so equal schemas give the same key whatever their key order.
static func cache_key(system: String, user: String, schema: Dictionary, effort := "medium", version := CACHE_VERSION) -> String:
	return JSON.stringify([version, system, user, schema, TutorProviders.normalize_effort(effort)]).sha256_text()


## Successful answers carry "key" (pass it to `forget` if the caller rejects the answer) and, when
## served from the cache, "cached": true. `use_cache` false: neither read nor write the cache.
## `images` ({"media_type", "data"}, see build_request) go before the text; a request with images
## never touches the cache (its answer has no "key"), and the images are never stored anywhere.
## `history` (see build_request): the earlier turns of a chat; a request with history never touches
## the cache either (only the first message of a chat does).
## `handle`: optional, see `cancel`; a cancelled ask answers {"ok": false, "error": TutorLang.t(ERR_CANCELLED),
## "cancelled": true} and never touches the cache. Without a handle nothing can be cancelled.
func ask(system: String, user: String, schema: Dictionary, use_cache := true, images: Array = [],
		history: Array = [], effort := "medium", handle: ClaudeRequest = null) -> Dictionary:
	var r: Dictionary = await _ask(system, user, schema, use_cache, images, history, effort, handle)
	if handle != null:
		handle._finished = true
	return r


## Cancels the request of `handle` if `ask` has not returned yet: aborts the HTTP call in flight and
## makes `ask` answer ERR_CANCELLED, from the next idle moment (never before `cancel` returns). No effect on a request that already finished.
func cancel(handle: ClaudeRequest) -> void:
	if handle == null or handle._finished or handle.cancelled:
		return
	handle.cancelled = true
	if handle._http != null and is_instance_valid(handle._http):
		handle._http.cancel_request()
	# Deferred: the caller's code after `await ask(...)` must not run inside `cancel` (a button handler).
	handle._done.emit.call_deferred([HTTPRequest.RESULT_CANT_CONNECT, 0, ""])


func _ask(system: String, user: String, schema: Dictionary, use_cache: bool, images: Array,
		history: Array, effort: String, handle: ClaudeRequest) -> Dictionary:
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
	var ckey := cache_key(system, user, schema, effort)  # Same as key_for().
	var hit: Variant = cache.get_entry(ckey) if use_cache and cache != null else null
	if hit is Dictionary:
		# Callers expect a call to take at least a frame (the UI may rebuild on the answer).
		await get_tree().process_frame
		if handle != null and handle.cancelled:  # Cancelled in that frame: the cancel wins over the hit.
			return _cancelled()
		return {"ok": true, "data": hit, "error": "", "cached": true, "key": ckey}
	var compat: bool = p.kind == "openai_compat"
	var req := OpenAICompat.build_request(p, key, model, system, user, schema, images, history, effort) if compat \
		else build_request(key, model, system, user, schema, images, history, effort)
	# Without a schema enforced by the provider, unreadable JSON is asked for once more. Answers
	# that parse but break the shape are TutorAI's job (validation and its own retry).
	var tries := 2 if compat and p.json_mode == "json_object" else 1
	var r := {}
	var announce := true
	var effort_sent := TutorProviders.supports_effort(provider)
	var i := 0
	while i < tries:
		if handle != null:
			if handle.cancelled:
				return _cancelled()
			if announce:
				handle.attempt_started.emit(i + 1)
		announce = false
		var res: Array
		if transport.is_valid():
			res = await transport.call(req, handle)
		else:
			res = await _send(req, handle)
		if handle != null:
			_report_usage(handle, res)
			if handle.cancelled:
				return _cancelled()
		if int(res[0]) != HTTPRequest.RESULT_SUCCESS:
			return _fail(ERR_NETWORK)
		if int(res[1]) == 400 and effort_sent:
			# The model may not accept the effort parameter: resend once without it (not a new attempt).
			effort_sent = false
			req = _without_effort(req, str(p.effort))
			continue
		i += 1
		announce = true
		r = OpenAICompat.parse_response(int(res[1]), str(res[2])) if compat else parse_response(int(res[1]), str(res[2]))
		if r.ok or r.error != TutorLang.t(ERR_UNREADABLE):
			break
	if r.ok:
		r["key"] = ckey if plain else ""
		if use_cache and cache != null:
			cache.put(ckey, r.data)
	return r


## Tells the caller what a send cost. A refused request (HTTP error) and one that never got through
## cost nothing; a cancelled or timed-out one may have been charged, nobody says how much.
static func _report_usage(handle: ClaudeRequest, res: Array) -> void:
	if handle.cancelled or int(res[0]) == HTTPRequest.RESULT_TIMEOUT:
		handle.used.emit({})
	elif int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
		handle.used.emit(TokenUsage.read(_json(str(res[2]))))


## `req` with the effort parameter removed from its body (`param`: "a.b" is a nested key).
static func _without_effort(req: Dictionary, param: String) -> Dictionary:
	var body: Dictionary = _json(str(req.body))
	var path := param.split(".")
	var node: Dictionary = body
	for k in path.size() - 1:
		node = node[path[k]]
	node.erase(path[path.size() - 1])
	var out := req.duplicate()
	out["body"] = JSON.stringify(body)
	return out


## Drops an answer the caller rejected after `ask` returned it, so a retry asks the model again.
func forget(ckey: String) -> void:
	if cache != null and ckey != "":
		cache.erase(ckey)


## The key `ask` would use for this request, whatever the provider and model (the effort counts).
func key_for(system: String, user: String, schema: Dictionary, effort := "medium") -> String:
	return cache_key(system, user, schema, effort)


## Stores `data` under `ckey`: a regenerated answer replaces the one served for the original
## request (its `key_for`). Callers pass only answers they accepted.
func remember(ckey: String, data: Dictionary) -> void:
	if cache != null and ckey != "":
		cache.put(ckey, data)


## The data stored under `ckey` (a copy), or null. Local only: no key or consent needed.
func recall(ckey: String) -> Variant:
	return cache.get_entry(ckey) if cache != null and ckey != "" else null


func _send(req: Dictionary, handle: ClaudeRequest = null) -> Array:
	var h := handle if handle != null else ClaudeRequest.new()
	var http := HTTPRequest.new()
	http.timeout = 300
	add_child(http)
	h._http = http
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		h._done.emit([result, code, body.get_string_from_utf8()]))
	var err := http.request(req["url"], req["headers"], HTTPClient.METHOD_POST, req["body"])
	if err != OK:
		h._http = null
		http.queue_free()
		return [HTTPRequest.RESULT_CANT_CONNECT, 0, ""]
	var res: Array = await h._done
	h._http = null
	http.queue_free()
	return res
