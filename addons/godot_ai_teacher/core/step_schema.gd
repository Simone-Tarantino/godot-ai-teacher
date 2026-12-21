class_name StepSchema
extends RefCounted
## JSON schemas for structured AI output, plus validation of the AI's answers.

const KINDS := ["action", "code", "observe"]
const MIN_STEPS := 3
const MAX_STEPS := 20
const NON_DETERMINISTIC_CHECKS := ["ai_code", "manual_seen"]
## How many actions a step's `instructions` may list. Enforced here, not in the JSON schema:
## structured outputs do not accept minItems/maxItems.
const MIN_INSTRUCTIONS := 1
const MAX_INSTRUCTIONS := 6
## Hard caps against walls of text (generous: the prompt asks for much less). An answer over
## them is invalid: it is retried with the errors and forgotten from the cache.
const MAX_EXPLANATION_CHARS := 400
const MAX_EXPLANATION_LINES := 3
const MAX_INSTRUCTION_CHARS := 140
const MAX_TITLE_CHARS := 60
const MAX_SUMMARY_CHARS := 200
const MAX_POINT_CHARS := 160
const MIN_POINTS := 2
const MAX_POINTS := 4
const MAX_POINTS_DEEP := 6
const MAX_HINT_CHARS := 1200
const MAX_FEEDBACK_CHARS := 600
const MAX_BULLETS := 3
const MAX_WHY_CHARS := 400
const MAX_NOTES_CHARS := 1200
const MAX_CHAT_SUMMARY_CHARS := 2000
const MAX_GOAL_CHARS := 300
const MAX_CRITERIA := 3


static func _obj(props: Dictionary) -> Dictionary:
	return {"type": "object", "properties": props, "required": props.keys(), "additionalProperties": false}


static func _str() -> Dictionary:
	return {"type": "string"}


static func _arr(items: Dictionary) -> Dictionary:
	return {"type": "array", "items": items}


static func _outline_step() -> Dictionary:
	return _obj({"id": _str(), "title": _str(), "learn": _str()})


static func outline_schema() -> Dictionary:
	return _obj({"title": _str(), "steps": _arr(_outline_step())})


static func step_schema() -> Dictionary:
	return _obj({
		"explanation": _str(),
		"instructions": _arr(_str()),
		"kind": {"type": "string", "enum": KINDS},
		"highlights": _arr(_obj({"target": _str(), "arg": _str(), "text": _str()})),
		"check": _obj({
			"type": _str(), "node_type": _str(), "node_name": _str(), "parent_type": _str(),
			"action": _str(), "property": _str(), "value": _str(), "path": _str(),
			"signal": _str(), "target_name": _str(), "method": _str(), "group": _str(),
			"parent_name": _str(), "value_type": _str(),
		}),
		"code": _obj({"script_path": _str(), "goal": _str(), "concepts": _arr(_str())}),
	})


## Riformulazione di un passo: solo le parole (explanation e instructions), con gli stessi tipi
## del passo; kind, highlights, check e code non si chiedono e non cambiano.
static func rephrase_schema() -> Dictionary:
	var props: Dictionary = step_schema().properties
	return _obj({"explanation": props.explanation, "instructions": props.instructions})


static func review_schema() -> Dictionary:
	return _obj({"passed": {"type": "boolean"}, "feedback": _str()})


static func hint_schema() -> Dictionary:
	return _obj({"text": _str()})


static func solution_schema() -> Dictionary:
	return _obj({
		"files": _arr(_obj({
			"path": _str(),
			"action": {"type": "string", "enum": ["create", "modify"]},
			"content": _str(),
			"why": _str(),
		})),
		"notes": _str(),
	})


static func judge_schema() -> Dictionary:
	return _obj({"achieved": {"type": "boolean"}, "feedback": _str()})


static func revise_schema() -> Dictionary:
	return _obj({"steps": _arr(_outline_step())})


## Spiegazione di un controllo, fatta per essere scorsa: cos'è (title), a cosa serve in una
## frase (summary), 2-4 punti (fino a 6 con *Approfondisci*), una cosa da provare o "".
static func explain_schema() -> Dictionary:
	return _obj({"title": _str(), "summary": _str(), "points": _arr(_str()), "try_it": _str()})


## Risposta a «Chiedi al tutor»: la stessa forma della spiegazione di un controllo.
static func question_schema() -> Dictionary:
	return explain_schema()


## Riepilogo di compattazione di una chat di «Chiedi al tutor».
static func chat_summary_schema() -> Dictionary:
	return _obj({"summary": _str()})


## La sfida a fine tutorial: cosa ottenere e come si riconosce che è fatta, mai come arrivarci.
static func challenge_schema() -> Dictionary:
	return _obj({"title": _str(), "goal": _str(), "done_when": _arr(_str())})


static func validate_challenge(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for f in [["title", MAX_TITLE_CHARS], ["goal", MAX_GOAL_CHARS]]:
		if not _is_filled(d.get(f[0])):
			errors.append("%s must be a non-empty string" % f[0])
		else:
			_cap(errors, f[0], d[f[0]], f[1])
	var criteria: Variant = d.get("done_when")
	if not criteria is Array or criteria.is_empty() or criteria.size() > MAX_CRITERIA:
		errors.append("done_when must be an array of 1 to %d strings" % MAX_CRITERIA)
		return errors
	for i in criteria.size():
		if not _is_filled(criteria[i]):
			errors.append("done_when[%d] must be a non-empty string" % i)
		else:
			_cap(errors, "done_when[%d]" % i, criteria[i], MAX_POINT_CHARS)
	return errors


static func validate_chat_summary(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if not _is_filled(d.get("summary")):
		errors.append("summary must be a non-empty string")
	else:
		_cap(errors, "summary", d.summary, MAX_CHAT_SUMMARY_CHARS)
	return errors


static func validate_outline(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var steps = d.get("steps")
	if not steps is Array:
		errors.append("steps must be an array")
		return errors
	if steps.size() < MIN_STEPS or steps.size() > MAX_STEPS:
		errors.append("steps must contain between %d and %d items, got %d" % [MIN_STEPS, MAX_STEPS, steps.size()])
	var seen := {}
	for i in steps.size():
		var s = steps[i]
		var id = s.get("id") if s is Dictionary else null
		if not _is_filled(id):
			errors.append("step %d needs a non-empty string id" % i)
		elif seen.has(id):
			errors.append("duplicate step id '%s'" % id)
		seen[id] = true
	return errors


static func validate_step(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var kind = d.get("kind")
	if not (kind is String and kind in KINDS):
		errors.append("kind must be one of: %s" % ", ".join(KINDS))
	var check = d.get("check")
	var check_d: Dictionary = check if check is Dictionary else {}
	var check_type = check_d.get("type") if check_d.get("type") is String else ""
	match kind:
		"action":
			if check_type in NON_DETERMINISTIC_CHECKS or not TutorIds.CHECKS.has(check_type):
				errors.append("action steps need a deterministic check.type, got '%s'" % check_type)
			else:
				for field in TutorIds.CHECKS[check_type]:
					if not _is_filled(check_d.get(field)):
						errors.append("check.%s must be a non-empty string for check.type '%s'" % [field, check_type])
				# Un valore che non si legge non corrisponderebbe mai: il passo resterebbe bloccato.
				if check_type == "property_equals" and _is_filled(check_d.get("value")) \
						and not TutorChecks.parse_value(check_d.value).ok:
					errors.append("check.value must be a Godot literal (null, true, 300, 1.5, \"text\" in double quotes, Vector2(10, 20), Color(1, 0, 0, 1)), got '%s'" % check_d.value)
		"code":
			if check_type != "ai_code":
				errors.append("code steps need check.type 'ai_code'")
			elif _is_filled(check_d.get("node_name")) != _is_filled(check_d.get("method")):
				errors.append("ai_code needs both node_name and method, or neither")
			var code = d.get("code")
			var code_d: Dictionary = code if code is Dictionary else {}
			var path = code_d.get("script_path")
			if not (path is String and path.begins_with("res://") and path.ends_with(".gd")):
				errors.append("code.script_path must start with 'res://' and end with '.gd'")
			if not _is_filled(code_d.get("goal")):
				errors.append("code.goal must be a non-empty string")
		"observe":
			if check_type != "manual_seen":
				errors.append("observe steps need check.type 'manual_seen'")
	errors.append_array(validate_wording(d))
	var highlights = d.get("highlights", [])
	if highlights is Array:
		for h in highlights:
			var err := _highlight_error(h)
			if not err.is_empty():
				errors.append(err)
	else:
		errors.append("highlights must be an array")
	return errors


## The wording of a step, checked the same way in a detailed step and in a rephrased one:
## `explanation` a non-empty string of at most 3 lines, `instructions` 1 to 6 short actions.
static func validate_wording(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var e: Variant = d.get("explanation")
	if not _is_filled(e):
		errors.append("explanation must be a non-empty string")
	else:
		_cap(errors, "explanation", e, MAX_EXPLANATION_CHARS)
		var lines := Array((e as String).strip_edges().split("\n")).filter(func(l: String) -> bool: return l.strip_edges() != "")
		if lines.size() > MAX_EXPLANATION_LINES:
			errors.append("explanation must have at most %d short sentences, one per line, got %d lines" % [MAX_EXPLANATION_LINES, lines.size()])
	errors.append_array(_instructions_errors(d.get("instructions")))
	return errors


static func validate_explain(d: Dictionary, deep: bool) -> Array[String]:
	var errors: Array[String] = []
	for field in [["title", MAX_TITLE_CHARS], ["summary", MAX_SUMMARY_CHARS]]:
		if not _is_filled(d.get(field[0])):
			errors.append("%s must be a non-empty string" % field[0])
		else:
			_cap(errors, field[0], d.get(field[0]), field[1])
	var points: Variant = d.get("points")
	var most := MAX_POINTS_DEEP if deep else MAX_POINTS
	if not (points is Array and points.size() >= MIN_POINTS and points.size() <= most):
		errors.append("points must be an array of %d to %d short sentences" % [MIN_POINTS, most])
	else:
		for i in points.size():
			if not _is_filled(points[i]):
				errors.append("points[%d] must be a non-empty string" % i)
			else:
				_cap(errors, "points[%d]" % i, points[i], MAX_POINT_CHARS)
	if not d.get("try_it") is String:
		errors.append("try_it must be a string (\"\" when there is nothing safe to try)")
	else:
		_cap(errors, "try_it", d.try_it, MAX_POINT_CHARS)
	return errors


## Come una spiegazione ampia (fino a MAX_POINTS_DEEP punti). I limiti di lunghezza
## contano il testo che la persona legge: ogni riferimento `[[id|testo]]` vale il suo testo.
static func validate_question(d: Dictionary) -> Array[String]:
	var visible := d.duplicate(true)
	for key in ["title", "summary", "try_it"]:
		if visible.get(key) is String:
			visible[key] = TutorText.strip_links(visible[key])
	var points: Variant = visible.get("points")
	if points is Array:
		for i in points.size():
			if points[i] is String:
				points[i] = TutorText.strip_links(points[i])
	return validate_explain(visible, true)


static func validate_hint(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if not _is_filled(d.get("text")):
		errors.append("text must be a non-empty string")
	else:
		_cap(errors, "text", d.text, MAX_HINT_CHARS)
	return errors


static func validate_review(d: Dictionary) -> Array[String]:
	return _verdict_errors(d, "passed")


static func validate_judge(d: Dictionary) -> Array[String]:
	return _verdict_errors(d, "achieved")


## The code in `content` has no cap: only the explanation around it is kept short.
static func validate_solution(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var files: Variant = d.get("files")
	if not (files is Array and d.get("notes") is String):
		errors.append("solution needs a files array and a notes string")
		return errors
	_cap(errors, "notes", d.notes, MAX_NOTES_CHARS)
	for i in files.size():
		var f: Variant = files[i]
		if not (f is Dictionary and ["path", "action", "content", "why"].all(func(k: String) -> bool: return f.get(k) is String)):
			errors.append("files[%d] needs string path, action, content and why" % i)
			continue
		_cap(errors, "files[%d].why" % i, f.why, MAX_WHY_CHARS)
	return errors


static func _verdict_errors(d: Dictionary, flag: String) -> Array[String]:
	var errors: Array[String] = []
	if not d.get(flag) is bool:
		errors.append("%s must be a boolean" % flag)
	var fb: Variant = d.get("feedback")
	if not fb is String:
		errors.append("feedback must be a string")
		return errors
	_cap(errors, "feedback", fb, MAX_FEEDBACK_CHARS)
	var bullets := Array((fb as String).split("\n")).filter(func(l: String) -> bool: return l.strip_edges().begins_with("- "))
	if bullets.size() > MAX_BULLETS:
		errors.append("feedback must have at most %d bullets, got %d" % [MAX_BULLETS, bullets.size()])
	return errors


static func _cap(errors: Array[String], field: String, value: String, most: int) -> void:
	if value.strip_edges().length() > most:
		errors.append("%s must be at most %d characters, got %d: write less, in short sentences" % [field, most, value.strip_edges().length()])


## `instructions`: the learner's actions, in order, one per item. Only fresh answers are checked:
## a detail saved before this field existed has none and is still shown (see TutorDock).
static func _instructions_errors(items) -> Array[String]:
	var errors: Array[String] = []
	if not items is Array:
		errors.append("instructions must be an array of %d to %d strings" % [MIN_INSTRUCTIONS, MAX_INSTRUCTIONS])
		return errors
	if items.size() < MIN_INSTRUCTIONS or items.size() > MAX_INSTRUCTIONS:
		errors.append("instructions must contain between %d and %d actions, got %d" % [MIN_INSTRUCTIONS, MAX_INSTRUCTIONS, items.size()])
	for i in items.size():
		if not _is_filled(items[i]):
			errors.append("instructions[%d] must be a non-empty string" % i)
		else:
			_cap(errors, "instructions[%d]" % i, items[i], MAX_INSTRUCTION_CHARS)
	return errors


static func strip_invalid_highlights(step: Dictionary) -> Dictionary:
	var copy := step.duplicate(true)
	var kept := []
	var highlights = copy.get("highlights", [])
	if highlights is Array:
		for h in highlights:
			if _highlight_error(h).is_empty():
				kept.append(h)
	copy["highlights"] = kept
	return copy


## Returns an error string ("" when valid). Errors start with "target:".
static func _highlight_error(h) -> String:
	if not h is Dictionary:
		return "target: highlight must be an object"
	var target = h.get("target")
	if not (target is String and TutorIds.TARGETS.has(target)):
		return "target: unknown target '%s'" % str(target)
	var arg = h.get("arg", "")
	if not arg is String:
		return "target: arg of '%s' must be a string" % target
	var needs_arg: bool = TutorIds.TARGETS[target]["arg"]
	var has_arg: bool = not arg.is_empty()
	if needs_arg and not has_arg:
		return "target: '%s' requires a non-empty arg" % target
	if has_arg and not needs_arg:
		return "target: '%s' takes no arg, leave it empty" % target
	return ""


## True when v is a String with some non-whitespace content.
static func _is_filled(v) -> bool:
	return v is String and not v.strip_edges().is_empty()
