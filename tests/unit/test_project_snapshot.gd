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


func test_light_outside_editor_is_valid():
	var s := ProjectSnapshot.new()
	var l := s.light()
	assert_null(l.scene.root)
	assert_eq(l.scene.path, "")
	assert_false(l.game_ran)
	s.mark_game_running()
	assert_true(s.light().game_ran)
	s.reset_game_ran()
	assert_false(s.light().game_ran)
	assert_null(s.read_property("Main", "position"))


func test_settings_defaults_outside_editor():
	assert_eq(TutorSettings.model(), "claude-opus-5-5")
	assert_eq(TutorSettings.level(), "beginner")
	assert_false(TutorSettings.consent())
	assert_eq(TutorSettings.api_key(), "")
	TutorSettings.set_model("x")
	assert_eq(TutorSettings.model(), "claude-opus-5-5")
