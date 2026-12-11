class_name ProgressStore
extends RefCounted
## Persists TutorialState. The only file the plugin ever writes.

const DEFAULT_PATH := "res://.godot_ai_tutor/progress.json"


static func save(state: TutorialState, path := DEFAULT_PATH) -> void:
	var dir := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var ignore := dir.path_join(".gdignore")
	if not FileAccess.file_exists(ignore):
		var g := FileAccess.open(ignore, FileAccess.WRITE)
		if g != null:
			g.close()
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(state.to_dict(), "\t"))
	f.close()
	DirAccess.rename_absolute(tmp, path)


static func load_state(path := DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"state": null, "corrupt": false}
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"state": null, "corrupt": true}
	var st := TutorialState.from_dict(json.data)
	return {"state": st, "corrupt": st == null}


static func clear(path := DEFAULT_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
