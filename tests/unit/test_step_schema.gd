extends GutTest
func _step(kind := "action", check_type := "node_exists") -> Dictionary:
	return {"explanation": "x", "instructions": ["Clicca il pulsante + nel pannello Scene."], "kind": kind,
		"highlights": [{"target": "scene_dock.add_node_button", "arg": "", "text": "clicca"}],
		"check": {"type": check_type, "node_type": "CharacterBody2D", "node_name": "", "parent_type": "",
			"action": "", "property": "", "value": "", "path": ""},
		"code": {"script_path": "", "goal": "", "concepts": []}}

func test_valid_action_step():
	assert_eq(StepSchema.validate_step(_step()), [])
func test_unknown_target_is_reported_with_prefix():
	var s := _step(); s.highlights[0].target = "nope.button"
	assert_true(StepSchema.validate_step(s)[0].begins_with("target:"))
func test_arg_required_for_parametric_target():
	var s := _step(); s.highlights[0].target = "scene_tree.node"
	assert_eq(StepSchema.validate_step(s).size(), 1)
func test_action_step_cannot_use_manual_seen():
	assert_ne(StepSchema.validate_step(_step("action", "manual_seen")), [])
func test_action_check_missing_required_field():
	var s := _step(); s.check.node_type = ""
	assert_ne(StepSchema.validate_step(s), [])
func test_code_step_needs_gd_script_path_and_goal():
	var s := _step("code", "ai_code")
	assert_ne(StepSchema.validate_step(s), [])
	s.code = {"script_path": "res://player.gd", "goal": "muovi", "concepts": []}
	assert_eq(StepSchema.validate_step(s), [])
func test_missing_keys_do_not_crash():
	assert_ne(StepSchema.validate_step({}), [])
	assert_ne(StepSchema.validate_outline({}), [])
func test_outline_rejects_duplicate_ids_and_too_few_steps():
	var st := {"id": "a", "title": "t", "learn": "l"}
	assert_ne(StepSchema.validate_outline({"title": "t", "steps": [st, st, st]}), [])
	assert_ne(StepSchema.validate_outline({"title": "t", "steps": [st]}), [])
func test_strip_invalid_highlights():
	var s := _step(); s.highlights.append({"target": "nope", "arg": "", "text": ""})
	assert_eq(StepSchema.strip_invalid_highlights(s).highlights.size(), 1)
func test_every_schema_object_is_closed():
	for sc in [StepSchema.outline_schema(), StepSchema.step_schema(), StepSchema.solution_schema()]:
		assert_eq(sc.additionalProperties, false)
		assert_eq(sc.required.size(), sc.properties.size())
func test_non_string_required_check_fields_are_rejected():
	for bad in [false, 0, [], {}]:
		var s := _step(); s.check.node_type = bad
		assert_ne(StepSchema.validate_step(s), [], "node_type=%s" % str(bad))
	var p := _step("action", "property_equals")
	p.check.node_name = "N"; p.check.property = "x"; p.check.value = false
	assert_ne(StepSchema.validate_step(p), [])
	p.check.value = "false"
	assert_eq(StepSchema.validate_step(p), [])
func test_whitespace_only_required_field_is_rejected():
	var s := _step(); s.check.node_type = " "
	assert_ne(StepSchema.validate_step(s), [])
func test_wrong_container_types_do_not_crash():
	var s := _step(); s.check = "x"
	assert_ne(StepSchema.validate_step(s), [])
	s = _step(); s.highlights = 5
	assert_ne(StepSchema.validate_step(s), [])
	s = _step(); s.highlights[0].arg = 3
	assert_ne(StepSchema.validate_step(s), [])
	assert_ne(StepSchema.validate_outline({"title": "t", "steps": [1, 2, 3]}), [])
	assert_ne(StepSchema.validate_outline({"title": "t", "steps": [{"id": 1}, {"id": 2}, {"id": 3}]}), [])
func test_property_equals_value_that_can_never_match_is_rejected():
	var p := _step("action", "property_equals")
	p.check.node_name = "Label"; p.check.property = "text"
	for bad in ["Ciao", "Object(Node)", "Vector2(("]:
		p.check.value = bad
		var errors := StepSchema.validate_step(p)
		assert_eq(errors.size(), 1, bad)
		assert_false(errors[0].begins_with("target:"), "not a highlight error: the step is retried, not stripped")
	for good in ['"Ciao"', "300", "Vector2(10, 20)", "null"]:
		p.check.value = good
		assert_eq(StepSchema.validate_step(p), [], good)


# --- Istruzioni separate dal concetto ---

func test_step_schema_has_closed_instructions_array_of_strings():
	var sc := StepSchema.step_schema()
	assert_true(sc.properties.has("instructions"))
	assert_true(sc.required.has("instructions"))
	assert_eq(sc.properties.instructions, {"type": "array", "items": {"type": "string"}})
	assert_eq(sc.required.size(), sc.properties.size())
func test_instructions_are_required():
	var s := _step(); s.erase("instructions")
	assert_ne(StepSchema.validate_step(s), [])
func test_instructions_count_between_one_and_six():
	var s := _step(); s.instructions = []
	assert_ne(StepSchema.validate_step(s), [], "zero actions")
	s.instructions = ["a", "b", "c", "d", "e", "f"]
	assert_eq(StepSchema.validate_step(s), [], "six actions")
	s.instructions.append("g")
	assert_ne(StepSchema.validate_step(s), [], "seven actions")
func test_instructions_items_must_be_non_empty_strings():
	for bad in [["ok", ""], ["ok", "  "], ["ok", 3], "Apri il menu", {}]:
		var s := _step(); s.instructions = bad
		var errors := StepSchema.validate_step(s)
		assert_ne(errors, [], str(bad))
		assert_false(errors[0].begins_with("target:"), "the step is retried, not stripped")


# --- Riformulazione: solo explanation e instructions, con le stesse regole del passo ---

func test_rephrase_schema_has_only_the_wording():
	var sc := StepSchema.rephrase_schema()
	assert_eq(sc.properties.keys(), ["explanation", "instructions"])
	assert_eq(sc.additionalProperties, false)
	assert_eq(sc.required.size(), 2)
	assert_eq(sc.properties.explanation, StepSchema.step_schema().properties.explanation)
	assert_eq(sc.properties.instructions, StepSchema.step_schema().properties.instructions)


func test_validate_wording_uses_the_step_rules():
	assert_eq(StepSchema.validate_wording({"explanation": "Un nodo.", "instructions": ["Clicca +."]}), [])
	for bad in [{}, {"explanation": "x"}, {"explanation": 3, "instructions": ["a"]},
			{"explanation": "  ", "instructions": ["a"]}, {"explanation": "x", "instructions": []},
			{"explanation": "x", "instructions": ["a", "b", "c", "d", "e", "f", "g"]},
			{"explanation": "x", "instructions": ["a", " "]}]:
		assert_ne(StepSchema.validate_wording(bad), [], str(bad))


func test_validate_step_includes_the_wording_rules():
	var s := _step(); s.explanation = ""
	assert_ne(StepSchema.validate_step(s), [])
	s = _step(); s.instructions = []
	assert_ne(StepSchema.validate_step(s), [])
