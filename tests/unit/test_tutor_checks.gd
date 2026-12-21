extends GutTest
func _snap(root = null) -> Dictionary:
	return {"scene": {"path": "", "root": root}, "input_actions": {}, "files": [],
		"main_screen": "2D", "selected": [], "game_ran": false}
func _chk(type: String, o := {}) -> Dictionary:
	var c := {"type": type, "node_type": "", "node_name": "", "parent_type": "",
		"action": "", "property": "", "value": "", "path": "", "signal": "", "target_name": "",
		"method": "", "group": "", "parent_name": "", "value_type": ""}
	c.merge(o, true)
	return c
func _run(c, s, rp := func(_n, _p): return null) -> bool:
	return TutorChecks.run(c, s, rp).passed
func _tree() -> Dictionary:
	return {"name": "Main", "type": "Node2D", "script": "", "children": [
		{"name": "Player", "type": "CharacterBody2D", "script": "res://player.gd", "children": []}]}

func test_no_scene_open_fails_with_message():
	var r := TutorChecks.run(_chk("node_exists", {"node_type": "Node2D"}), _snap(), Callable())
	assert_false(r.passed)
	assert_ne(r.message, "")
func test_node_exists_by_type_matches_subclass():
	assert_true(_run(_chk("node_exists", {"node_type": "PhysicsBody2D"}), _snap(_tree())))
func test_node_exists_with_name_and_parent():
	assert_true(_run(_chk("node_exists", {"node_type": "CharacterBody2D", "node_name": "Player", "parent_type": "Node2D"}), _snap(_tree())))
	assert_false(_run(_chk("node_exists", {"node_type": "CharacterBody2D", "node_name": "Hero"}), _snap(_tree())))
func test_script_attached():
	assert_true(_run(_chk("script_attached", {"node_name": "Player"}), _snap(_tree())))
	assert_false(_run(_chk("script_attached", {"node_name": "Main"}), _snap(_tree())))
func test_input_action_needs_at_least_one_event():
	var s := _snap()
	s.input_actions = {"move_left": 1, "empty": 0}
	assert_true(_run(_chk("input_action_exists", {"action": "move_left"}), s))
	assert_false(_run(_chk("input_action_exists", {"action": "empty"}), s))
	assert_false(_run(_chk("input_action_exists", {"action": "jump"}), s))
func test_property_equals_uses_reader_and_str_to_var():
	var rp := func(n, p): return Vector2(10, 20) if n == "Player" and p == "position" else null
	assert_true(_run(_chk("property_equals", {"node_name": "Player", "property": "position", "value": "Vector2(10, 20)"}), _snap(_tree()), rp))
	assert_false(_run(_chk("property_equals", {"node_name": "Ghost", "property": "position", "value": "Vector2(10, 20)"}), _snap(_tree()), rp))
func test_file_exists_scene_saved_game_ran():
	var s := _snap(_tree())
	s.files = ["res://main.tscn"]
	assert_true(_run(_chk("file_exists", {"path": "res://main.tscn"}), s))
	assert_false(_run(_chk("scene_saved"), s))
	s.scene.path = "res://main.tscn"
	assert_true(_run(_chk("scene_saved"), s))
	assert_false(_run(_chk("game_ran"), s))
	s.game_ran = true
	assert_true(_run(_chk("game_ran"), s))
func test_unknown_and_non_deterministic_types_fail():
	for t in ["ai_code", "manual_seen", "bogus"]:
		assert_false(_run(_chk(t), _snap(_tree())))

# Robustness: never error, always a message.
func test_robust_to_missing_keys_and_bad_inputs():
	var rp_bad := Callable()
	for c in [{}, {"type": "node_exists"}, {"type": "property_equals"}, {"type": "script_attached"}]:
		var r := TutorChecks.run(c, {}, rp_bad)
		assert_false(r.passed)
		assert_ne(r.message, "")
	var r2 := TutorChecks.run(_chk("property_equals", {"node_name": "Player", "property": "position", "value": "Vector2(10, 20)"}), _snap(_tree()), Callable())
	assert_false(r2.passed)
	assert_ne(r2.message, "")
func test_property_equals_unparsable_value_fails():
	var rp := func(_n, _p): return 5
	var r := TutorChecks.run(_chk("property_equals", {"node_name": "Player", "property": "x", "value": "Vector2(("}), _snap(_tree()), rp)
	assert_false(r.passed)
	assert_ne(r.message, "")

func _prop(value: String, actual) -> bool:
	return _run(_chk("property_equals", {"node_name": "Player", "property": "p", "value": value}), _snap(_tree()), func(_n, _p): return actual)
func test_property_equals_int_float_tolerant():
	assert_true(_prop("100", 100.0))
	assert_true(_prop("1.0", 1))
	assert_true(_prop("0.1", float(0.1)))
	assert_true(_prop("0.1", 0.10000000149))
	assert_false(_prop("0.2", 0.1))
func test_property_equals_vector_and_string_tolerant():
	assert_true(_prop("Vector2(10, 20)", Vector2i(10, 20)))
	assert_true(_prop("Vector2i(10, 20)", Vector2(10, 20)))
	assert_false(_prop("Vector2(10, 21)", Vector2(10, 20)))
	assert_true(_prop('"Hi"', &"Hi"))
	assert_false(_prop('"Hi"', "Ho"))
func test_property_equals_reader_returns_null_with_open_scene():
	var r := TutorChecks.run(_chk("property_equals", {"node_name": "Gone", "property": "position", "value": "Vector2(1, 1)"}), _snap(_tree()), func(_n, _p): return null)
	assert_false(r.passed)
	assert_ne(r.message, "")
func test_script_attached_without_scene():
	var r := TutorChecks.run(_chk("script_attached", {"node_name": "Player"}), _snap(), Callable())
	assert_false(r.passed)
	assert_ne(r.message, "")

# --- Literal values only (I9, M16) ---
func test_parse_value_accepts_the_literal_forms_checks_need():
	var cases := {"100": 100, "-2.5": -2.5, "true": true, "false": false, "null": null,
		'"Ciao"': "Ciao", "Vector2(10, 20)": Vector2(10, 20), "Vector2i(1, -2)": Vector2i(1, -2),
		"Vector3(1, 2, 3)": Vector3(1, 2, 3), "Color(1, 0, 0, 1)": Color(1, 0, 0, 1),
		"Rect2(0, 0, 10, 5)": Rect2(0, 0, 10, 5), " 3 ": 3, "1e3": 1000.0}
	for text in cases:
		var r := TutorChecks.parse_value(text)
		assert_true(r.ok, "accepted: %s" % text)
		assert_eq(r.value, cases[text], text)
func test_parse_value_rejects_unquoted_text_and_garbage():
	for text in ["Ciao", "", "Vector2((", "Vector2(1, 2", "\"aperta", "[1, 2]", "{\"a\": 1}", "NodePath(\"x\")"]:
		assert_false(TutorChecks.parse_value(text).ok, "rejected: %s" % text)
func test_parse_value_never_constructs_objects():
	var before := Performance.get_monitor(Performance.OBJECT_COUNT)
	for text in ['Object(Node, "name": "x")', 'Object(Node,"script":null)', 'Resource("res://icon.svg")',
			'Vector2(1, 2) Object(Node)', '"x" + Object(Node)']:
		var r := TutorChecks.parse_value(text)
		assert_false(r.ok, "rejected: %s" % text)
		assert_null(r.value)
	assert_eq(Performance.get_monitor(Performance.OBJECT_COUNT), before, "no object was created")
func test_invalid_expected_value_does_not_blame_the_learner():
	var r := TutorChecks.run(_chk("property_equals", {"node_name": "Player", "property": "text", "value": "Ciao"}),
		_snap(_tree()), func(_n, _p): return "Ciao")
	assert_false(r.passed)
	assert_eq(r.message, "Questa verifica non è valida: usa «L'ho fatto diversamente» o «Salta passo».")
func test_input_map_named_in_english():
	var r := TutorChecks.run(_chk("input_action_exists", {"action": "jump"}), _snap(), Callable())
	assert_string_contains(r.message, "Input Map")
	assert_false(r.message.contains("Mappa input"))


func _tree2() -> Dictionary:
	return {"name": "Main", "type": "Node2D", "script": "", "children": [
		{"name": "Area", "type": "Area2D", "script": "", "groups": ["enemies"], "children": [],
			"connections": [{"signal": "body_entered", "target": "Player", "method": "_on_area_body_entered"}]},
		{"name": "Player", "type": "Node2D", "script": "res://player.gd", "children": [
			{"name": "Main", "type": "Node2D", "script": "", "children": []}]}]}


func _msg(c: Dictionary) -> String:
	return TutorChecks.run(c, _snap(_tree2()), func(_n, _p): return null).message


func test_signal_connected():
	var base := {"node_name": "Area", "signal": "body_entered", "target_name": "Player"}
	assert_true(_run(_chk("signal_connected", base), _snap(_tree2())))
	var m := base.duplicate()
	m["method"] = "_on_area_body_entered"
	assert_true(_run(_chk("signal_connected", m), _snap(_tree2())))
	m["method"] = "_other"
	assert_false(_run(_chk("signal_connected", m), _snap(_tree2())))
	assert_false(_run(_chk("signal_connected", {"node_name": "Area", "signal": "body_entered", "target_name": "Main"}), _snap(_tree2())))
	assert_false(_run(_chk("signal_connected", {"node_name": "Area", "signal": "area_entered", "target_name": "Player"}), _snap(_tree2())))
	var msg := _msg(_chk("signal_connected", {"node_name": "Ghost", "signal": "x", "target_name": "Player"}))
	assert_string_contains(msg, "Ghost")


func test_node_in_group():
	assert_true(_run(_chk("node_in_group", {"node_name": "Area", "group": "enemies"}), _snap(_tree2())))
	assert_false(_run(_chk("node_in_group", {"node_name": "Area", "group": "players"}), _snap(_tree2())))
	assert_false(_run(_chk("node_in_group", {"node_name": "Ghost", "group": "enemies"}), _snap(_tree2())))
	assert_string_contains(_msg(_chk("node_in_group", {"node_name": "Ghost", "group": "enemies"})), "Ghost")


func test_node_child_of():
	assert_true(_run(_chk("node_child_of", {"node_name": "Area", "parent_name": "Main"}), _snap(_tree2())))
	assert_false(_run(_chk("node_child_of", {"node_name": "Player", "parent_name": "Area"}), _snap(_tree2())))
	assert_true(_run(_chk("node_child_of", {"node_name": "Main", "parent_name": "Player"}), _snap(_tree2())))
	assert_false(_run(_chk("node_child_of", {"node_name": "Player", "parent_name": "Player"}), _snap(_tree2())))
	assert_string_contains(_msg(_chk("node_child_of", {"node_name": "Ghost", "parent_name": "Main"})), "Ghost")


func test_property_set():
	var shape := func(_n, _p): return RectangleShape2D.new()
	var base := {"node_name": "Area", "property": "shape"}
	assert_true(_run(_chk("property_set", base), _snap(_tree2()), shape))
	var t := base.duplicate()
	t["value_type"] = "Shape2D"
	assert_true(_run(_chk("property_set", t), _snap(_tree2()), shape))
	t["value_type"] = "CircleShape2D"
	assert_false(_run(_chk("property_set", t), _snap(_tree2()), shape))
	assert_false(_run(_chk("property_set", base), _snap(_tree2()), func(_n, _p): return null))
	var n := {"node_name": "Player", "property": "speed", "value_type": "int"}
	assert_true(_run(_chk("property_set", n), _snap(_tree2()), func(_n, _p): return 300))
	n["value_type"] = "float"
	assert_false(_run(_chk("property_set", n), _snap(_tree2()), func(_n, _p): return 300))
	assert_false(_run(_chk("property_set", base), _snap(_tree2()), Callable()))
	assert_eq(TutorChecks.run(_chk("property_set", base), _snap(_tree2()), Callable()).passed, false)


func test_property_set_non_object_without_value_type_fails_safe():
	# A value-type property is never null: without value_type the check could not tell "set" from default.
	var n := {"node_name": "Player", "property": "speed"}
	var r := TutorChecks.run(_chk("property_set", n), _snap(_tree2()), func(_n, _p): return 300)
	assert_false(r.passed)
	assert_eq(r.message, TutorChecks.MSG_INVALID_CHECK)


func test_property_set_missing_node_message():
	var c := _chk("property_set", {"node_name": "Ghost", "property": "shape"})
	assert_eq(_msg(c), "Nella scena non c'è nessun nodo chiamato «Ghost».")
	var c2 := _chk("property_set", {"node_name": "Area", "property": "shape"})
	assert_string_contains(_msg(c2), "non è ancora impostata")

func test_defines_method():
	assert_true(TutorChecks.defines_method("func _ready():", "_ready"))
	assert_true(TutorChecks.defines_method("static func make() -> X:", "make"))
	assert_true(TutorChecks.defines_method("extends Node\n\tfunc _process(delta):\n\tpass", "_process"))
	assert_false(TutorChecks.defines_method("# func _ready():", "_ready"))
	assert_false(TutorChecks.defines_method("func _ready_extra():", "_ready"))
	assert_false(TutorChecks.defines_method("var func_ready", "_ready"))
	assert_false(TutorChecks.defines_method("func _ready():", "_re(ady"))

func test_code_precheck():
	var c := {"type": "ai_code", "node_name": "Player", "method": "_physics_process"}
	var has := func(_n): return "func _physics_process(delta):\n\tpass"
	assert_true(TutorChecks.code_precheck(c, has).passed)
	var lacks := func(_n): return "func _ready():\n\tpass"
	var r := TutorChecks.code_precheck(c, lacks)
	assert_false(r.passed)
	assert_eq(r.message, "Nello script di Player non trovo la funzione _physics_process: scrivila e salva lo script, poi premi Verifica.")
	r = TutorChecks.code_precheck(c, func(_n): return null)
	assert_false(r.passed)
	assert_eq(r.message, "Non trovo lo script di Player: allegalo e salvalo, poi premi Verifica.")
	var called := [0]
	var spy := func(_n):
		called[0] += 1
		return null
	assert_true(TutorChecks.code_precheck({"type": "ai_code", "node_name": "", "method": ""}, spy).passed)
	assert_true(TutorChecks.code_precheck({"type": "ai_code"}, spy).passed)
	assert_eq(called[0], 0)
