extends GutTest
const D := "user://snap_test"


func before_each():
	DirAccess.make_dir_recursive_absolute(D + "/addons/x")
	DirAccess.make_dir_recursive_absolute(D + "/scenes")
	_w("/player.gd", "extends Node")
	_w("/scenes/main.tscn", "[gd_scene]")
	_w("/addons/x/a.gd", "x")
	_w("/icon.png", "bin")
	_w("/big.gd", "a".repeat(50))


func after_each():
	_rm(ProjectSettings.globalize_path(D))


func _w(p, t):
	var f := FileAccess.open(D + p, FileAccess.WRITE)
	f.store_string(t)
	f.close()


func _rm(abs_path: String) -> void:
	for sub in DirAccess.get_directories_at(abs_path):
		_rm(abs_path + "/" + sub)
	for fn in DirAccess.get_files_at(abs_path):
		DirAccess.remove_absolute(abs_path + "/" + fn)
	DirAccess.remove_absolute(abs_path)


func test_list_files_excludes_addons_and_is_res_relative():
	var files := ProjectSnapshot.list_files(D)
	assert_has(files, "res://player.gd")
	assert_has(files, "res://scenes/main.tscn")
	assert_has(files, "res://icon.png")
	assert_does_not_have(files, "res://addons/x/a.gd")


func test_collect_only_text_ext_and_omits_large_whole():
	var r := ProjectSnapshot.collect_files(D, 40, 1000)
	assert_eq(r.contents["res://player.gd"], "extends Node")
	assert_false(r.contents.has("res://icon.png"))
	assert_false(r.contents.has("res://big.gd"))
	assert_eq(r.omitted, [{"path": "res://big.gd", "reason": "too_large"}])


func test_collect_total_limit_reports_omitted():
	var r := ProjectSnapshot.collect_files(D, 1000, 20)
	assert_true(r.omitted.any(func(o): return o.reason == "total_limit"))


func test_node_to_dict_shape_and_ownership():
	var root := Node2D.new()
	root.name = "Main"
	var p := CharacterBody2D.new()
	p.name = "Player"
	root.add_child(p)
	p.owner = root
	var foreign := Node.new()
	root.add_child(foreign)
	var d := ProjectSnapshot.node_to_dict(root, root)
	assert_eq(d.type, "Node2D")
	assert_eq(d.children.size(), 1)
	assert_eq(d.children[0].name, "Player")
	root.free()


func test_node_to_dict_lists_persistent_groups_and_connections():
	var root := Node2D.new()
	root.name = "Main"
	var area := Area2D.new()
	area.name = "Area"
	root.add_child(area)
	area.owner = root
	var player := Node2D.new()
	player.name = "Player"
	var scr := GDScript.new()
	scr.source_code = "extends Node2D\nfunc _on_area_body_entered(_b): pass\nfunc _other(_b): pass\n"
	scr.reload()
	player.set_script(scr)
	root.add_child(player)
	player.owner = root
	area.add_to_group("enemies", true)
	area.add_to_group("_internal", true)
	area.body_entered.connect(Callable(player, "_on_area_body_entered"), CONNECT_PERSIST)
	area.body_exited.connect(Callable(player, "_other"))
	var d := ProjectSnapshot.node_to_dict(root, root)
	var area_dict: Dictionary = d.children[0]
	var player_dict: Dictionary = d.children[1]
	assert_eq(area_dict.groups, ["enemies"])
	assert_eq(area_dict.connections, [{"signal": "body_entered", "target": "Player", "method": "_on_area_body_entered"}])
	assert_false(player_dict.has("groups"))
	assert_false(player_dict.has("connections"))
	root.free()


func test_light_outside_editor_is_valid():
	var s := ProjectSnapshot.new()
	var l := s.light()
	assert_null(l.scene.root)
	assert_eq(l.scene.path, "")
	assert_false(l.game_ran)
	assert_null(s.read_property("Main", "position"))


func _playing_snapshot(playing: Array) -> ProjectSnapshot:
	var s := ProjectSnapshot.new()
	s.is_playing = func() -> bool: return playing[0]
	return s


func test_game_ran_needs_a_start_after_the_step_opens():
	var playing := [false]
	var s := _playing_snapshot(playing)
	s.reset_game_ran()
	s.observe_game()
	assert_false(s.light().game_ran)
	playing[0] = true
	s.observe_game()
	assert_true(s.light().game_ran, "not playing -> playing: the game was started")
	playing[0] = false
	s.observe_game()
	assert_true(s.light().game_ran, "stays true for the step once seen")
	s.reset_game_ran()
	assert_false(s.light().game_ran)


func test_game_already_running_when_step_opens_does_not_count():
	var playing := [true]
	var s := _playing_snapshot(playing)
	s.observe_game()
	s.reset_game_ran()
	for i in 3:
		s.observe_game()
	assert_false(s.light().game_ran, "a game left running from an earlier step does not close this one")
	playing[0] = false
	s.observe_game()
	assert_false(s.light().game_ran)
	playing[0] = true
	s.observe_game()
	assert_true(s.light().game_ran, "stopped and started again: counts")


func test_game_running_at_reset_without_prior_observation_does_not_count():
	var playing := [true]
	var s := _playing_snapshot(playing)
	s.reset_game_ran()
	s.observe_game()
	assert_false(s.light().game_ran)


func test_settings_defaults_outside_editor():
	assert_eq(TutorSettings.model(), "claude-opus-5-5")
	assert_eq(TutorSettings.level(), "beginner")
	assert_false(TutorSettings.consent())
	assert_eq(TutorSettings.api_key(), "")
	TutorSettings.set_model("x")
	assert_eq(TutorSettings.model(), "claude-opus-5-5")


# --- I6: what is sent ---

func test_generated_files_are_not_listed():
	_w("/player.gd.uid", "uid://x")
	_w("/icon.png.import", "[remap]")
	_w("/progress.json.tmp", "{}")
	var files := ProjectSnapshot.list_files(D)
	assert_has(files, "res://player.gd")
	assert_has(files, "res://icon.png", "binary files keep their name in the list")
	for p in ["res://player.gd.uid", "res://icon.png.import", "res://progress.json.tmp"]:
		assert_does_not_have(files, p)


func test_excluded_folders_are_never_listed():
	for d in ["/.godot/imported", "/.godot_ai_teacher", "/.godot_ai_tutor", "/addons/gut"]:
		DirAccess.make_dir_recursive_absolute(D + d)
		_w(d + "/f.gd", "x")
	var files := ProjectSnapshot.list_files(D)
	for p in files:
		assert_false(p.begins_with("res://.godot") or p.begins_with("res://addons"), p)


func _snap_at_d() -> ProjectSnapshot:
	var s := ProjectSnapshot.new()
	s.root_dir = D
	return s


func test_full_sends_scripts_only_with_caps_and_reports_omissions():
	_w("/huge.gd", "a".repeat(ProjectSnapshot.MAX_FILE_BYTES + 1))
	var f := _snap_at_d().full()
	assert_eq(f.scripts["res://player.gd"], "extends Node")
	assert_false(f.scripts.has("res://scenes/main.tscn"))
	assert_false(f.scripts.has("res://huge.gd"))
	assert_has(f.omitted, {"path": "res://huge.gd", "reason": "too_large"})


func test_full_respects_the_scripts_total_and_keeps_the_step_script_first():
	var chunk := "b".repeat(ProjectSnapshot.MAX_FILE_BYTES - 10)
	for i in 3:
		_w("/a%d.gd" % i, chunk)
	_w("/zz_step.gd", chunk)
	var f := _snap_at_d().full("res://zz_step.gd")
	assert_true(f.scripts.has("res://zz_step.gd"), "the step's script is never the one left out")
	var total := 0
	for t in f.scripts.values():
		total += t.length()
	assert_lte(total, ProjectSnapshot.MAX_SCRIPTS_BYTES)
	assert_true(f.omitted.any(func(o): return o.reason == "total_limit"))


func test_extended_never_sends_scripts_twice_and_respects_the_total():
	var e := _snap_at_d().extended()
	assert_true(e.scripts.has("res://player.gd"))
	assert_true(e.file_contents.has("res://scenes/main.tscn"))
	for p in e.file_contents:
		assert_ne(p.get_extension(), "gd", "scripts only in 'scripts'")
	assert_false(e.file_contents.has("res://icon.png"))
	var total := 0
	for t in e.scripts.values() + e.file_contents.values():
		total += t.to_utf8_buffer().size()
	assert_lte(total, ProjectSnapshot.MAX_TOTAL_BYTES)


func test_limits_match_the_readme():
	var english := FileAccess.get_file_as_string("res://docs/guide.md")
	var italian := FileAccess.get_file_as_string("res://docs/guide.it.md")
	for n in [ProjectSnapshot.MAX_FILE_BYTES, ProjectSnapshot.MAX_SCRIPTS_BYTES, ProjectSnapshot.MAX_TOTAL_BYTES]:
		var dotted := str(n).reverse()
		var groups := []
		for i in range(0, dotted.length(), 3):
			groups.append(dotted.substr(i, 3).reverse())
		groups.reverse()
		assert_string_contains(english, ",".join(groups) + " bytes", "guide.md states %d" % n)
		assert_string_contains(italian, ".".join(groups) + " byte", "guide.it.md states %d" % n)
