class_name ProgressStore
extends RefCounted
## Persists TutorialState. The only file the plugin ever writes.

const DEFAULT_PATH := "res://.godot_ai_tutor/progress.json"


## Writes `state` to `path`; returns OK or the error. `path` is never left half-written: the JSON
## goes to `path.tmp` first, then the old file is removed and the temp renamed. Removing first
## means the code never relies on rename replacing an existing file, which differs between
## platforms. If the process dies between the removal and the rename, `path` is missing and
## `path.tmp` holds the complete new state: `load_state` reads it from there. If the rename fails
## the temp is copied instead; if that fails too the temp stays, still complete, for `load_state`.
static func save(state: TutorialState, path := DEFAULT_PATH) -> Error:
	var dir := path.get_base_dir()
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		return err
	var ignore := dir.path_join(".gdignore")
	if not FileAccess.file_exists(ignore):
		var g := FileAccess.open(ignore, FileAccess.WRITE)
		if g != null:
			g.close()
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(state.to_dict(), "\t"))
	err = f.get_error()
	f.close()
	if err != OK:
		DirAccess.remove_absolute(tmp)
		return err
	if FileAccess.file_exists(path):
		err = DirAccess.remove_absolute(path)
		if err != OK:
			# The old file cannot be removed (locked, read-only): keep it, drop the temp.
			DirAccess.remove_absolute(tmp)
			return err
	err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		err = DirAccess.copy_absolute(tmp, path)
		if err == OK:
			DirAccess.remove_absolute(tmp)
	return err


static func load_state(path := DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _load_interrupted(path + ".tmp")
	return _parse(FileAccess.get_file_as_string(path))


## `path` is missing: a save may have stopped between removing it and renaming the temp.
## A complete temp is the newest state; an incomplete one is a save that never finished.
static func _load_interrupted(tmp: String) -> Dictionary:
	if not FileAccess.file_exists(tmp):
		return {"state": null, "corrupt": false}
	var r := _parse(FileAccess.get_file_as_string(tmp))
	if r.corrupt:
		DirAccess.remove_absolute(tmp)
		return {"state": null, "corrupt": false}
	return r


static func _parse(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"state": null, "corrupt": true}
	var st := TutorialState.from_dict(json.data)
	return {"state": st, "corrupt": st == null}


static func clear(path := DEFAULT_PATH) -> void:
	for p in [path, path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
