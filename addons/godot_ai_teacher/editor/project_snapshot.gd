@tool
class_name ProjectSnapshot
extends RefCounted
## Read-only picture of the project: open scene tree, input actions, files, scripts.
## Instance methods need the editor; outside it `light()` yields an empty-scene snapshot.

const TEXT_EXT := ["gd", "tscn", "tres", "godot", "cfg", "gdshader", "json", "txt", "md"]
## Never listed nor read: editor caches, the plugin's own data (also under its former name), every addon (GUT included), git.
const EXCLUDE_DIRS := ["addons", ".godot", ".godot_ai_teacher", ".godot_ai_tutor", ".git"]
## Generated next to the real files by Godot (import settings, uids) or by a save in progress:
## no information for the tutor, so they are left out of the file list.
const EXCLUDE_EXT := ["import", "uid", "tmp"]
## A single text file above this is never sent (scripts and other files alike).
const MAX_FILE_BYTES := 100_000
## Scripts sent with code review, hints and "L'ho fatto diversamente" (full()).
const MAX_SCRIPTS_BYTES := 250_000
## Everything sent with "Mostra soluzione" (extended()): scripts plus the other text files.
const MAX_TOTAL_BYTES := 500_000

var main_screen := ""
## Project folder that is read; only tests change it.
var root_dir := "res://"
## Tests set this to a Callable returning whether the game is running; empty = ask the editor.
## (No default lambda: nothing GDScript-callable is left alive for the engine's shutdown.)
var is_playing := Callable()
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
	var d := {"name": str(n.name), "type": n.get_class(), "script": script_path, "children": children}
	var groups: Array[String] = []
	for g in n.get_groups():
		if not str(g).begins_with("_"):
			groups.append(str(g))
	if not groups.is_empty():
		d["groups"] = groups
	var connections: Array = []
	for sig in n.get_signal_list():
		for c in n.get_signal_connection_list(sig.name):
			if not (int(c.flags) & CONNECT_PERSIST):
				continue
			var target: Object = (c.callable as Callable).get_object()
			if target is Node and (target == scene_root or (target as Node).owner == scene_root):
				connections.append({"signal": str(sig.name), "target": str((target as Node).name),
					"method": str((c.callable as Callable).get_method())})
	if not connections.is_empty():
		d["connections"] = connections
	return d


## All files under root_dir (recursive, sorted, EXCLUDE_DIRS and EXCLUDE_EXT skipped) as res://
## paths relative to root_dir.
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
		if f.get_extension().to_lower() in EXCLUDE_EXT:
			continue
		out.append("res://" + (f if rel == "" else rel.path_join(f)))


## Files with an extension in `exts` (text files only); each is included whole or omitted
## ("too_large" / "total_limit"), never truncated. `first` (a res:// path) is taken before the
## others, so the step's own script is not the one left out by the total. Returns
## {"contents": {path: text}, "omitted": [{"path", "reason"}], "bytes": total sent}.
static func collect_files(root_dir: String, max_file := MAX_FILE_BYTES, max_total := MAX_TOTAL_BYTES,
		exts: Array = TEXT_EXT, first := "") -> Dictionary:
	var contents := {}
	var omitted: Array = []
	var total := 0
	var paths := list_files(root_dir)
	if paths.has(first):
		paths.erase(first)
		paths.push_front(first)
	for path in paths:
		if path.get_extension().to_lower() not in exts:
			continue
		var real := root_dir.path_join(path.trim_prefix("res://"))
		var f := FileAccess.open(real, FileAccess.READ)
		if f == null:
			continue
		var size := f.get_length()  # bytes on disk: checked before reading the file
		if size > max_file:
			omitted.append({"path": path, "reason": "too_large"})
		elif total + size > max_total:
			omitted.append({"path": path, "reason": "total_limit"})
		else:
			contents[path] = f.get_as_text()
			total += size
		f.close()
	return {"contents": contents, "omitted": omitted, "bytes": total}


## Called every second by the plugin. `game_ran` becomes true only on a not playing -> playing
## transition seen after the last `reset_game_ran()`: a game still running from an earlier step
## does not satisfy a new "avvia il gioco" step.
func observe_game() -> void:
	var playing := _playing_now()
	if playing and not _was_playing:
		_game_ran = true
	_was_playing = playing


## Called when a step's detail has arrived, just before it is shown. The current play state is the
## baseline: if the game is running now, it must be stopped and started again to count.
func reset_game_ran() -> void:
	_game_ran = false
	_was_playing = _playing_now()


func _playing_now() -> bool:
	if is_playing.is_valid():
		return bool(is_playing.call())
	return Engine.is_editor_hint() and EditorInterface.is_playing_scene()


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
		"files": list_files(root_dir),
		"main_screen": main_screen,
		"selected": selected,
		"game_ran": _game_ran,
	}


## Light snapshot plus the scripts (.gd) under MAX_FILE_BYTES / MAX_SCRIPTS_BYTES; `first_script`
## goes first. Scripts left out are listed in "omitted".
func full(first_script := "") -> Dictionary:
	var snap := light()
	var c := collect_files(root_dir, MAX_FILE_BYTES, MAX_SCRIPTS_BYTES, ["gd"], first_script)
	snap["scripts"] = c.contents
	snap["omitted"] = c.omitted
	return snap


## full() plus the other text files, within what is left of MAX_TOTAL_BYTES. Scripts are sent
## once, in "scripts" only.
func extended(first_script := "") -> Dictionary:
	var snap := full(first_script)
	var used := 0
	for text in snap.scripts.values():
		used += (text as String).to_utf8_buffer().size()
	var others: Array = TEXT_EXT.filter(func(e: String) -> bool: return e != "gd")
	var c := collect_files(root_dir, MAX_FILE_BYTES, maxi(MAX_TOTAL_BYTES - used, 0), others)
	snap["file_contents"] = c.contents
	snap["omitted"] = snap.omitted + c.omitted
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


## Source of the script attached to the node, or null when the node or script is missing or empty.
func read_script_source(node_name: String) -> Variant:
	var root := _scene_root()
	if root == null:
		return null
	var node: Node = root if str(root.name) == node_name else root.find_child(node_name, true, true)
	if node == null:
		return null
	var script: Script = node.get_script()
	if script == null or script.source_code.is_empty():
		return null
	return script.source_code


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
