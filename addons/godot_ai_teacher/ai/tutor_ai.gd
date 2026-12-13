class_name TutorAI
extends RefCounted
## Typed calls to Claude for the tutor. Every method is awaitable and returns {"ok", "data", "error"}.
## Every answer is validated (outline and steps against the catalogs; the texts the learner reads
## against shape and length caps), with one retry that reports the errors.
## Client errors pass through untouched; malformed answers never crash, they become readable errors.
## Cache: the outline and its revision always ask anew (repeating a request means "try again");
## an answer rejected here is forgotten by the client, so a retry never gets it back.

const ERR_INVALID := "Il modello ha prodotto un passo non valido. Riprova."

var _client


## client: any object with an awaitable ask(system, user, schema, use_cache) -> {"ok", "data", "error"}
## (plus "key" on success) and, optionally, forget(key).
func _init(client) -> void:
	_client = client


func outline(request: String, snap: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.outline_user(request, snap), StepSchema.outline_schema(), _outline_errors, false, false)


func step_detail(tutorial_outline: Dictionary, step_id: String, statuses: Dictionary, snap: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.step_detail_user(tutorial_outline, step_id, statuses, snap), StepSchema.step_schema(), _step_errors, true, true)


## Texts the learner reads are validated (shape and length caps) like steps: a wall of text is
## retried once with the errors, and a second failure is an unreadable answer.
func code_review(step: Dictionary, snap_full: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.code_review_user(step, snap_full), StepSchema.review_schema(),
		_review_errors, false, true, ClaudeClient.ERR_UNREADABLE)


func hint(step: Dictionary, level: int, snap_full: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.hint_user(step, level, snap_full), StepSchema.hint_schema(),
		_hint_errors, false, true, ClaudeClient.ERR_UNREADABLE)


func solution(step: Dictionary, snap_ext: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.solution_user(step, snap_ext), StepSchema.solution_schema(),
		_solution_errors, false, true, ClaudeClient.ERR_UNREADABLE)


func judge_different(step: Dictionary, description: String, snap_full: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.judge_different_user(step, description, snap_full), StepSchema.judge_schema(),
		_judge_errors, false, true, ClaudeClient.ERR_UNREADABLE)


func revise_outline(tutorial_outline: Dictionary, statuses: Dictionary, snap: Dictionary) -> Dictionary:
	var closed := {}
	for id in statuses:
		if statuses[id] != "pending":
			closed[id] = true
	return await _typed(TutorPrompts.revise_outline_user(tutorial_outline, statuses, snap), StepSchema.revise_schema(),
		func(d: Dictionary) -> bool: return _are_new_steps(d.get("steps"), closed), false)


## Structured: {title, summary, points, try_it} (see StepSchema.explain_schema).
func explain(info: Dictionary, deep: bool) -> Dictionary:
	return await _validated(TutorPrompts.explain_user(info, deep), StepSchema.explain_schema(),
		_explain_errors(deep), false, true, ClaudeClient.ERR_UNREADABLE)


## A new explanation of the control `info` (what `explain` got; with "id" for a catalog control),
## given the `previous` one and the learner's comment. Never served from the cache (it must be new);
## once accepted it replaces the remembered one: the answer of the original request (`explain(info,
## deep)`) or, for a catalog control's built-in description, its override (`explanation_override`).
func regenerate_explanation(info: Dictionary, deep: bool, previous: String, comment: String) -> Dictionary:
	# Adesso: se durante l'attesa la lingua cambia, la risposta resta di quella di partenza.
	var key := _remembered_key(info, deep)
	var r := await _validated(TutorPrompts.regenerate_explain_user(info, deep, previous, comment),
		StepSchema.explain_schema(), _explain_errors(deep), false, false, ClaudeClient.ERR_UNREADABLE)
	if r.ok and _client.has_method("remember"):
		_client.remember(key, r.data)
	return r


## The regenerated explanation (explain shape) that replaces a catalog control's built-in
## description, or {} if there is none.
func explanation_override(id: String) -> Dictionary:
	var d: Variant = _client.recall(explain_override_key(id, TutorSettings.level())) \
		if _client.has_method("recall") else null
	return d if d is Dictionary and TutorText.explain_plain(d) != "" else {}


static func explain_override_key(id: String, level: String) -> String:
	var key := "explain-override|%s|%s|%d" % [id, level, ClaudeClient.CACHE_VERSION]
	# Ogni lingua ha le sue; l'italiano tiene la chiave senza suffisso.
	return (key if TutorLang.current == TutorLang.SOURCE else key + "|" + TutorLang.current).sha256_text()


## The step's explanation and instructions in clearer words; nothing else of the step is asked for.
## Never read from nor written to the cache: it must be new, and the step lives in the progress file.
func rephrase_step(tutorial_outline: Dictionary, step: Dictionary, comment: String, snap: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.rephrase_step_user(tutorial_outline, step, comment, snap),
		StepSchema.rephrase_schema(), _wording_errors, false, false)


## «Chiedi al tutor»: a free question (may be empty when there are attachments), the current step
## ({} without a tutorial), the full snapshot and the attachments (TutorAttachments). Structured like
## `explain`. Without attachments it goes through the cache like the other calls; with attachments
## the images go to the client and the cache is neither read nor written.
## `history` (TutorChat.history): the earlier turns when the question continues a chat. Then the
## message says so, and neither the cache nor the plain call is used; the first question of a chat is
## the same request as before chats existed.
func question(text: String, step: Dictionary, snap: Dictionary, attachments: Array, history: Array = []) -> Dictionary:
	var user := TutorPrompts.question_user(text, step, snap, TutorAttachments.describe(attachments),
		TutorPrompts.native_menu_bar(), not history.is_empty())
	var images := TutorAttachments.images(attachments)
	return await _validated(user, StepSchema.question_schema(), StepSchema.validate_question, false,
		images.is_empty() and history.is_empty(), ClaudeClient.ERR_UNREADABLE, images, history)


## «Chiedi al tutor»: one summary of the chat's older `turns` (TutorChat messages) that also covers the
## `previous` summary. Never cached: {"ok", "data": {"summary"}, "error"}.
func compact_chat(previous: String, turns: Array) -> Dictionary:
	return await _validated(TutorPrompts.chat_summary_user(previous, turns), StepSchema.chat_summary_schema(),
		StepSchema.validate_chat_summary, false, false, ClaudeClient.ERR_UNREADABLE)


# --- Call plumbing ---


static func _ok(data: Dictionary) -> Dictionary:
	return {"ok": true, "data": data, "error": ""}


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "data": {}, "error": TutorLang.t(msg)}


## One call. A successful answer always comes back with Dictionary data ({} if it was anything else)
## and the client's cache "key" ("" if none), which `_reject` uses and `_done` removes.
## `images` (TutorAttachments.images) reach the client only when there are some, so clients that
## know nothing about images keep working.
## `system` is built once per call, with `user`: a retry keeps the language the call started in.
func _ask(system: String, user: String, schema: Dictionary, use_cache: bool, images: Array = [], history: Array = []) -> Dictionary:
	var r: Variant
	if not history.is_empty():
		r = await _client.ask(system, user, schema, false, images, history)
	elif images.is_empty():
		r = await _client.ask(system, user, schema, use_cache)
	else:
		r = await _client.ask(system, user, schema, false, images)
	if not r is Dictionary:
		return _fail(ClaudeClient.ERR_UNREADABLE)
	if r.get("ok") != true:
		return r if r.get("error") is String and not r.get("error").is_empty() else _fail(ClaudeClient.ERR_UNREADABLE)
	var data: Variant = r.get("data")
	var ok := _ok(data if data is Dictionary else {})
	ok["key"] = str(r.get("key", ""))
	return ok


## The answer was well formed for the client but not for us: the client must not serve it again.
func _reject(r: Dictionary) -> void:
	var key := str(r.get("key", ""))
	if key != "" and _client.has_method("forget"):
		_client.forget(key)


static func _done(r: Dictionary) -> Dictionary:
	r.erase("key")
	return r


func _typed(user: String, schema: Dictionary, is_well_formed: Callable, use_cache := true) -> Dictionary:
	var r := await _ask(TutorPrompts.system_prompt(TutorSettings.level()), user, schema, use_cache)
	if r.ok and not is_well_formed.call(r.data):
		_reject(r)
		return _fail(ClaudeClient.ERR_UNREADABLE)
	return _done(r)


func _validated(user: String, schema: Dictionary, errors_of: Callable, is_step: bool, use_cache: bool,
		fail_message := ERR_INVALID, images: Array = [], history: Array = []) -> Dictionary:
	var system := TutorPrompts.system_prompt(TutorSettings.level())
	var r := await _ask(system, user, schema, use_cache, images, history)
	if not r.ok:
		return r
	var errors: Array[String] = errors_of.call(r.data)
	if errors.is_empty():
		return _done(r)
	_reject(r)
	r = await _ask(system, TutorPrompts.retry_user(user, r.data, errors), schema, use_cache, images, history)
	if not r.ok:
		return r
	errors = errors_of.call(r.data)
	if errors.is_empty():
		return _done(r)
	_reject(r)
	if is_step and errors.all(func(e: String) -> bool: return e.begins_with("target:")):
		return _ok(StepSchema.strip_invalid_highlights(r.data))
	return _fail(fail_message)


# --- Shape checks ---


static func _outline_errors(d: Dictionary) -> Array[String]:
	var errors := StepSchema.validate_outline(d)
	if not d.get("title") is String:
		errors.append("title must be a string")
	var steps: Variant = d.get("steps")
	if steps is Array:
		for i in steps.size():
			var s: Variant = steps[i]
			if s is Dictionary and not (s.get("title") is String and s.get("learn") is String):
				errors.append("step %d needs string title and learn" % i)
	return errors


static func _step_errors(d: Dictionary) -> Array[String]:
	var errors := StepSchema.validate_step(d)
	if not d.get("code") is Dictionary:
		errors.append("code must be an object")
	return errors


static func _wording_errors(d: Dictionary) -> Array[String]:
	return StepSchema.validate_wording(d)


static func _review_errors(d: Dictionary) -> Array[String]:
	return StepSchema.validate_review(d)


static func _hint_errors(d: Dictionary) -> Array[String]:
	return StepSchema.validate_hint(d)


static func _solution_errors(d: Dictionary) -> Array[String]:
	return StepSchema.validate_solution(d)


static func _judge_errors(d: Dictionary) -> Array[String]:
	return StepSchema.validate_judge(d)


static func _explain_errors(deep: bool) -> Callable:
	return func(d: Dictionary) -> Array[String]: return StepSchema.validate_explain(d, deep)


func _remembered_key(info: Dictionary, deep: bool) -> String:
	if not deep and TutorIds.TARGETS.has(str(info.get("id", ""))):
		return explain_override_key(str(info.id), TutorSettings.level())
	if not _client.has_method("key_for"):
		return ""
	return _client.key_for(TutorPrompts.system_prompt(TutorSettings.level()), TutorPrompts.explain_user(info, deep),
		StepSchema.explain_schema())


## Revised steps: objects with string id/title/learn, ids non-empty, unique and not those of closed steps.
static func _are_new_steps(steps: Variant, closed: Dictionary) -> bool:
	if not steps is Array:
		return false
	var seen := {}
	for s in steps:
		if not (s is Dictionary and s.get("id") is String and s.get("title") is String and s.get("learn") is String):
			return false
		var id: String = s["id"]
		if id.strip_edges().is_empty() or seen.has(id) or closed.has(id):
			return false
		seen[id] = true
	return true
