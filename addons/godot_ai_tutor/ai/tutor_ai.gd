class_name TutorAI
extends RefCounted
## Typed calls to Claude for the tutor. Every method is awaitable and returns {"ok", "data", "error"}.
## Outline and step answers are validated against the catalogs, with one retry that reports the errors.
## Client errors pass through untouched; malformed answers never crash, they become readable errors.
## Cache: the outline and its revision always ask anew (repeating a request means "try again");
## an answer rejected here is forgotten by the client, so a retry never gets it back.

const ERR_INVALID := "Claude ha prodotto un passo non valido. Riprova."

var _client


## client: any object with an awaitable ask(system, user, schema, use_cache) -> {"ok", "data", "error"}
## (plus "key" on success) and, optionally, forget(key).
func _init(client) -> void:
	_client = client


func outline(request: String, snap: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.outline_user(request, snap), StepSchema.outline_schema(), _outline_errors, false, false)


func step_detail(tutorial_outline: Dictionary, step_id: String, statuses: Dictionary, snap: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.step_detail_user(tutorial_outline, step_id, statuses, snap), StepSchema.step_schema(), _step_errors, true, true)


func code_review(step: Dictionary, snap_full: Dictionary) -> Dictionary:
	return await _typed(TutorPrompts.code_review_user(step, snap_full), StepSchema.review_schema(),
		func(d: Dictionary) -> bool: return d.get("passed") is bool and d.get("feedback") is String)


func hint(step: Dictionary, level: int, snap_full: Dictionary) -> Dictionary:
	return await _typed(TutorPrompts.hint_user(step, level, snap_full), StepSchema.hint_schema(), _has_text)


func solution(step: Dictionary, snap_ext: Dictionary) -> Dictionary:
	return await _typed(TutorPrompts.solution_user(step, snap_ext), StepSchema.solution_schema(), _is_solution)


func judge_different(step: Dictionary, description: String, snap_full: Dictionary) -> Dictionary:
	return await _typed(TutorPrompts.judge_different_user(step, description, snap_full), StepSchema.judge_schema(),
		func(d: Dictionary) -> bool: return d.get("achieved") is bool and d.get("feedback") is String)


func revise_outline(tutorial_outline: Dictionary, statuses: Dictionary, snap: Dictionary) -> Dictionary:
	var closed := {}
	for id in statuses:
		if statuses[id] != "pending":
			closed[id] = true
	return await _typed(TutorPrompts.revise_outline_user(tutorial_outline, statuses, snap), StepSchema.revise_schema(),
		func(d: Dictionary) -> bool: return _are_new_steps(d.get("steps"), closed), false)


func explain(info: Dictionary, deep: bool) -> Dictionary:
	return await _typed(TutorPrompts.explain_user(info, deep), StepSchema.explain_schema(), _has_text)


## A new explanation of the control `info` (what `explain` got; with "id" for a catalog control),
## given the `previous` one and the learner's comment. Never served from the cache (it must be new);
## once accepted it replaces the remembered one: the answer of the original request (`explain(info,
## deep)`) or, for a catalog control's built-in description, its override (`explanation_override`).
func regenerate_explanation(info: Dictionary, deep: bool, previous: String, comment: String) -> Dictionary:
	var r := await _typed(TutorPrompts.regenerate_explain_user(info, deep, previous, comment),
		StepSchema.explain_schema(), _has_text, false)
	if r.ok and _client.has_method("remember"):
		_client.remember(_remembered_key(info, deep), {"text": (r.data.text as String).strip_edges()})
	return r


## The regenerated description that replaces a catalog control's built-in one, or "".
func explanation_override(id: String) -> String:
	var d: Variant = _client.recall(explain_override_key(id, TutorSettings.level())) \
		if _client.has_method("recall") else null
	return str(d.get("text", "")).strip_edges() if d is Dictionary else ""


static func explain_override_key(id: String, level: String) -> String:
	return ("explain-override|%s|%s|%d" % [id, level, ClaudeClient.CACHE_VERSION]).sha256_text()


## The step's explanation and instructions in clearer words; nothing else of the step is asked for.
## Never read from nor written to the cache: it must be new, and the step lives in the progress file.
func rephrase_step(tutorial_outline: Dictionary, step: Dictionary, comment: String, snap: Dictionary) -> Dictionary:
	return await _validated(TutorPrompts.rephrase_step_user(tutorial_outline, step, comment, snap),
		StepSchema.rephrase_schema(), _wording_errors, false, false)


# --- Call plumbing ---


static func _ok(data: Dictionary) -> Dictionary:
	return {"ok": true, "data": data, "error": ""}


static func _fail(msg: String) -> Dictionary:
	return {"ok": false, "data": {}, "error": msg}


## One call. A successful answer always comes back with Dictionary data ({} if it was anything else)
## and the client's cache "key" ("" if none), which `_reject` uses and `_done` removes.
func _ask(user: String, schema: Dictionary, use_cache: bool) -> Dictionary:
	var r: Variant = await _client.ask(TutorPrompts.system_prompt(TutorSettings.level()), user, schema, use_cache)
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
	var r := await _ask(user, schema, use_cache)
	if r.ok and not is_well_formed.call(r.data):
		_reject(r)
		return _fail(ClaudeClient.ERR_UNREADABLE)
	return _done(r)


func _validated(user: String, schema: Dictionary, errors_of: Callable, is_step: bool, use_cache: bool) -> Dictionary:
	var r := await _ask(user, schema, use_cache)
	if not r.ok:
		return r
	var errors: Array[String] = errors_of.call(r.data)
	if errors.is_empty():
		return _done(r)
	_reject(r)
	r = await _ask(TutorPrompts.retry_user(user, r.data, errors), schema, use_cache)
	if not r.ok:
		return r
	errors = errors_of.call(r.data)
	if errors.is_empty():
		return _done(r)
	_reject(r)
	if is_step and errors.all(func(e: String) -> bool: return e.begins_with("target:")):
		return _ok(StepSchema.strip_invalid_highlights(r.data))
	return _fail(ERR_INVALID)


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


func _remembered_key(info: Dictionary, deep: bool) -> String:
	if not deep and TutorIds.TARGETS.has(str(info.get("id", ""))):
		return explain_override_key(str(info.id), TutorSettings.level())
	if not _client.has_method("key_for"):
		return ""
	return _client.key_for(TutorPrompts.system_prompt(TutorSettings.level()), TutorPrompts.explain_user(info, deep),
		StepSchema.explain_schema())


## An empty hint or explanation says nothing: it is an unreadable answer, not one to keep.
static func _has_text(d: Dictionary) -> bool:
	return d.get("text") is String and not (d.text as String).strip_edges().is_empty()


static func _is_solution(d: Dictionary) -> bool:
	var files: Variant = d.get("files")
	if not (files is Array and d.get("notes") is String):
		return false
	for f in files:
		if not f is Dictionary:
			return false
		for key in ["path", "action", "content", "why"]:
			if not f.get(key) is String:
				return false
	return true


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
