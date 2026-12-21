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
func test_code_step_precheck_fields_both_or_neither():
	var s := _step("code", "ai_code")
	s.code = {"script_path": "res://player.gd", "goal": "muovi", "concepts": []}
	s.check.method = "_ready"
	assert_true("ai_code needs both node_name and method, or neither" in StepSchema.validate_step(s))
	s.check.method = ""
	s.check.node_name = "Player"
	assert_true("ai_code needs both node_name and method, or neither" in StepSchema.validate_step(s))
	s.check.method = "_ready"
	assert_eq(StepSchema.validate_step(s), [])
	s.check.node_name = ""
	s.check.method = ""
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


# --- Testi da scorrere: forma e limiti verificabili (un muro di testo è rifiutato) ---

func _explain() -> Dictionary:
	return {"title": "Pulsante +", "summary": "Aggiunge un nodo alla scena.", "points": ["Apre Create New Node.", "Il nodo va sotto quello selezionato."], "try_it": ""}


func test_explain_schema_is_structured():
	var sc := StepSchema.explain_schema()
	assert_eq(sc.properties.keys(), ["title", "summary", "points", "try_it"])
	assert_eq(sc.additionalProperties, false)


func test_validate_explain_counts_and_caps():
	assert_eq(StepSchema.validate_explain(_explain(), false), [])
	var six := _explain(); six.points = ["a", "b", "c", "d", "e", "f"]
	assert_ne(StepSchema.validate_explain(six, false), [], "short: at most 4 points")
	assert_eq(StepSchema.validate_explain(six, true), [], "Approfondisci: up to 6")
	var bad_cases := [
		{"title": ""}, {"summary": ""}, {"summary": "x".repeat(201)}, {"title": "x".repeat(61)},
		{"points": ["solo uno"]}, {"points": ["a", "x".repeat(161)]}, {"points": ["a", " "]}, {"points": "a"},
		{"try_it": "x".repeat(161)}, {"try_it": 3},
	]
	for change in bad_cases:
		var d := _explain()
		d.merge(change, true)
		assert_ne(StepSchema.validate_explain(d, false), [], str(change))
	assert_ne(StepSchema.validate_explain({}, false), [])
	assert_ne(StepSchema.validate_explain({"text": "vecchia forma"}, false), [])


func test_wording_rejects_walls_of_text():
	var ok := {"explanation": "Un nodo è un pezzo del gioco.\nLa scena li tiene insieme.\nOggi ne aggiungi uno.", "instructions": ["Clicca **+** nel pannello Scene."]}
	assert_eq(StepSchema.validate_wording(ok), [])
	var long := ok.duplicate(true); long.explanation = "x".repeat(401)
	assert_ne(StepSchema.validate_wording(long), [], "explanation over 400 characters")
	var lines := ok.duplicate(true); lines.explanation = "a\nb\nc\nd"
	assert_ne(StepSchema.validate_wording(lines), [], "more than 3 lines")
	var action := ok.duplicate(true); action.instructions = ["x".repeat(141)]
	assert_ne(StepSchema.validate_wording(action), [], "instruction over 140 characters")


func test_short_feedback_texts_are_capped():
	assert_eq(StepSchema.validate_hint({"text": "Pensa a Input.\n- uno"}), [])
	assert_ne(StepSchema.validate_hint({"text": " "}), [])
	assert_ne(StepSchema.validate_hint({"text": "x".repeat(1201)}), [])
	assert_eq(StepSchema.validate_review({"passed": false, "feedback": "Manca il movimento.\n- a\n- b\n- c"}), [])
	assert_ne(StepSchema.validate_review({"passed": false, "feedback": "Punto.\n- a\n- b\n- c\n- d"}), [], "at most 3 bullets")
	assert_ne(StepSchema.validate_review({"passed": "no", "feedback": ""}), [])
	assert_ne(StepSchema.validate_review({"passed": true, "feedback": "x".repeat(601)}), [])
	assert_eq(StepSchema.validate_judge({"achieved": true, "feedback": "Ok."}), [])
	assert_ne(StepSchema.validate_judge({"achieved": 1, "feedback": "Ok."}), [])
	assert_ne(StepSchema.validate_judge({"achieved": false, "feedback": "x".repeat(601)}), [])
	var sol := {"files": [{"path": "res://a.gd", "action": "create", "content": "x".repeat(5000), "why": "Muove."}], "notes": ""}
	assert_eq(StepSchema.validate_solution(sol), [], "the code itself has no cap")
	var why := sol.duplicate(true); why.files[0].why = "x".repeat(401)
	assert_ne(StepSchema.validate_solution(why), [])
	var notes := sol.duplicate(true); notes.notes = "x".repeat(1201)
	assert_ne(StepSchema.validate_solution(notes), [])
	assert_ne(StepSchema.validate_solution({"files": [{"path": 1}], "notes": ""}), [])
	assert_ne(StepSchema.validate_solution({"files": "x"}), [])


func test_step_schema_accepts_new_checks():
	var fields := {"signal_connected": ["node_name", "signal", "target_name"],
		"node_in_group": ["node_name", "group"], "node_child_of": ["node_name", "parent_name"],
		"property_set": ["node_name", "property"]}
	for type in fields:
		var s := _step("action", type)
		s.check.node_type = ""
		for f in fields[type]:
			s.check[f] = "x"
		assert_eq(StepSchema.validate_step(s), [], type)
		for f in fields[type]:
			var bad := s.duplicate(true)
			bad.check[f] = ""
			assert_eq(StepSchema.validate_step(bad), ["check.%s must be a non-empty string for check.type '%s'" % [f, type]])
