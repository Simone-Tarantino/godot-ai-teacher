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


static func explain_schema() -> Dictionary:
	return _obj({"text": _str()})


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
## `explanation` a non-empty string, `instructions` 1 to 6 non-empty actions.
static func validate_wording(d: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if not _is_filled(d.get("explanation")):
		errors.append("explanation must be a non-empty string")
	errors.append_array(_instructions_errors(d.get("instructions")))
	return errors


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
