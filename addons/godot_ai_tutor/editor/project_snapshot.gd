@tool
class_name ProjectSnapshot
extends RefCounted
## Read-only picture of the project: open scene tree, input actions, files, scripts.
## Instance methods need the editor; outside it `light()` yields an empty-scene snapshot.

const TEXT_EXT := ["gd", "tscn", "tres", "godot", "cfg", "gdshader", "json", "txt", "md"]
const EXCLUDE_DIRS := ["addons", ".godot", ".godot_ai_tutor", ".git"]
const MAX_FILE_BYTES := 200_000
const MAX_TOTAL_BYTES := 1_500_000

var main_screen := ""
## Whether the game is running now; replaceable in tests.
var is_playing: Callable = func() -> bool: return Engine.is_editor_hint() and EditorInterface.is_playing_scene()
var _game_ran := false
var _was_playing := false


static func node_to_dict(n: Node, scene_root: Node) -> Dictionary:
	var script_path := ""
	var s: Variant = n.get_script()
	if s is Script:
		script_path = (s as Script).resource_path
	var children: Array = []
	for c in n.get_children():
		if c.owner == scene_root:
			children.append(node_to_dict(c, scene_root))
	return {"name": str(n.name), "type": n.get_class(), "script": script_path, "children": children}


## All files under root_dir (recursive, sorted, EXCLUDE_DIRS skipped) as res:// paths relative to root_dir.
static func list_files(root_dir: String) -> Array[String]:
	var out: Array[String] = []
	_walk(root_dir, "", out)
	return out


static func _walk(base: String, rel: String, out: Array[String]) -> void:
	var dir_path := base if rel == "" else base.path_join(rel)
	var dirs := Array(DirAccess.get_directories_at(dir_path))
	dirs.sort()
	for d in dirs:
		if d in EXCLUDE_DIRS:
			continue
		_walk(base, d if rel == "" else rel.path_join(d), out)
	var files := Array(DirAccess.get_files_at(dir_path))
	files.sort()
	for f in files:
		out.append("res://" + (f if rel == "" else rel.path_join(f)))


## Text files only; each is included whole or omitted ("too_large" / "total_limit"), never truncated.
static func collect_files(root_dir: String, max_file := MAX_FILE_BYTES, max_total := MAX_TOTAL_BYTES) -> Dictionary:
	var contents := {}
	var omitted: Array = []
	var total := 0
	for path in list_files(root_dir):
		if path.get_extension().to_lower() not in TEXT_EXT:
			continue
		var real := root_dir.path_join(path.trim_prefix("res://"))
		var text := FileAccess.get_file_as_string(real)
		var size := text.to_utf8_buffer().size()
		if size > max_file:
			omitted.append({"path": path, "reason": "too_large"})
		elif total + size > max_total:
			omitted.append({"path": path, "reason": "total_limit"})
		else:
			contents[path] = text
			total += size
	return {"contents": contents, "omitted": omitted}


## Called every second by the plugin. `game_ran` becomes true only on a not playing -> playing
## transition seen after the last `reset_game_ran()`: a game still running from an earlier step
## does not satisfy a new "avvia il gioco" step.
func observe_game() -> void:
	var playing: bool = is_playing.call()
	if playing and not _was_playing:
		_game_ran = true
	_was_playing = playing


## Called when a step's detail has arrived, just before it is shown. The current play state is the
## baseline: if the game is running now, it must be stopped and started again to count.
func reset_game_ran() -> void:
	_game_ran = false
	_was_playing = is_playing.call()


static func _in_editor() -> bool:
	return Engine.is_editor_hint()


func _scene_root() -> Node:
	if not _in_editor():
		return null
	return EditorInterface.get_edited_scene_root()


func light() -> Dictionary:
	var root := _scene_root()
	var selected: Array[String] = []
	if _in_editor():
		for n in EditorInterface.get_selection().get_selected_nodes():
			selected.append(str(n.name))
	return {
		"scene": {
			"path": root.scene_file_path if root != null else "",
			"root": node_to_dict(root, root) if root != null else null,
		},
		"input_actions": _input_actions(),
		"files": list_files("res://"),
		"main_screen": main_screen,
		"selected": selected,
		"game_ran": _game_ran,
	}


func full() -> Dictionary:
	var snap := light()
	var scripts := {}
	for path in snap.files:
		if path.get_extension() == "gd":
			scripts[path] = FileAccess.get_file_as_string(path)
	snap["scripts"] = scripts
	return snap


func extended() -> Dictionary:
	var snap := full()
	var c := collect_files("res://")
	snap["file_contents"] = c.contents
	snap["omitted"] = c.omitted
	return snap


func read_property(node_name: String, property: String) -> Variant:
	var root := _scene_root()
	if root == null:
		return null
	var node: Node = root if str(root.name) == node_name else root.find_child(node_name, true, true)
	if node == null:
		return null
	for p in node.get_property_list():
		if p.name == property:
			return node.get(property)
	return null


func _input_actions() -> Dictionary:
	var out := {}
	for p in ProjectSettings.get_property_list():
		var pname: String = p.name
		if not pname.begins_with("input/"):
			continue
		var action := pname.trim_prefix("input/")
		if action.begins_with("ui_"):
			continue
		var v: Variant = ProjectSettings.get_setting(pname)
		out[action] = (v.get("events", []) as Array).size() if v is Dictionary else 0
	return out
