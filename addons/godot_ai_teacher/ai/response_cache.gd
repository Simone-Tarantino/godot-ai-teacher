@tool
class_name ResponseCache
extends RefCounted
## Claude's answers kept in one JSON file, so the same request is not paid for twice.
## Each entry holds only the key (a SHA-256 hex digest of the request, computed by ClaudeClient),
## the answer's `data` and a use counter: never the request text, the project or the API key.
## Bounded (entries and bytes), least recently used evicted first. A missing, corrupt or
## wrong-shape file is an empty cache. Write failures are silent: the cache is an optimization.

const FORMAT := 1
const FILE_NAME := "godot_ai_teacher_responses.json"
const MAX_ENTRIES := 400
const MAX_BYTES := 4_000_000
const MAX_ENTRY_BYTES := 200_000
## Per-entry bytes in the file besides the data: key, use counter, punctuation.
const _ENTRY_OVERHEAD := 110
const _HEADER_BYTES := 64

var _path: String
var _max_entries: int
var _max_bytes: int
## key -> {"data": Dictionary, "use": int, "bytes": int}
var _entries := {}
var _counter := 0
var _loaded := false
var _dirty := false
## The directory could not be created once: do not try again (the engine prints each failure).
var _no_dir := false


func _init(path: String, max_entries := MAX_ENTRIES, max_bytes := MAX_BYTES) -> void:
	_path = path
	_max_entries = max_entries
	_max_bytes = max_bytes


## The file used in the editor: in the editor-wide cache directory, shared by all projects and
## never inside one. Outside the editor (or if that directory is unknown) `user://`.
static func editor_path() -> String:
	var dir := ""
	if Engine.is_editor_hint():
		var paths := EditorInterface.get_editor_paths()
		if paths != null:
			dir = paths.get_cache_dir()
	return (dir if dir != "" else "user://").path_join(FILE_NAME)


## The cached data for `key` (a copy), or null. A hit makes the entry the most recently used;
## the new counter is written with the next `put`, `erase` or `flush`.
func get_entry(key: String) -> Variant:
	_load()
	var e: Variant = _entries.get(key)
	if e == null:
		return null
	_counter += 1
	e.use = _counter
	_dirty = true
	return (e.data as Dictionary).duplicate(true)


func put(key: String, data: Dictionary) -> void:
	_load()
	var bytes := JSON.stringify(data).to_utf8_buffer().size()
	if bytes > MAX_ENTRY_BYTES or not _is_key(key):
		return
	_counter += 1
	_entries[key] = {"data": data.duplicate(true), "use": _counter, "bytes": bytes + _ENTRY_OVERHEAD}
	_evict()
	_save()


func erase(key: String) -> void:
	_load()
	if _entries.erase(key):
		_save()


func clear() -> void:
	_entries = {}
	_counter = 0
	_loaded = true
	_dirty = false
	for p in [_path, _path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func size() -> int:
	_load()
	return _entries.size()


## Writes the use counters refreshed by hits, if any. The plugin calls it when it is unloaded.
func flush() -> void:
	if _dirty:
		_save()


# --- Internals ---


static func _is_key(key: String) -> bool:
	return key.length() == 64 and key.is_valid_hex_number()


func _total_bytes() -> int:
	var total := _HEADER_BYTES
	for k in _entries:
		total += int(_entries[k].bytes)
	return total


func _evict() -> void:
	var total := _total_bytes()
	while not _entries.is_empty() and (_entries.size() > _max_entries or total > _max_bytes):
		var oldest := ""
		var oldest_use := 0
		for k in _entries:
			if oldest == "" or int(_entries[k].use) < oldest_use:
				oldest = k
				oldest_use = int(_entries[k].use)
		total -= int(_entries[oldest].bytes)
		_entries.erase(oldest)


func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var raw: Variant = _read(_path)
	if raw == null:
		raw = _read(_path + ".tmp")  # A save stopped between removing the file and the rename.
	if not (raw is Dictionary and raw.get("version") is float and int(raw.version) == FORMAT \
			and raw.get("entries") is Array):
		return
	for e in raw.entries:
		if not (e is Dictionary and e.get("key") is String and _is_key(e.key) and e.get("data") is Dictionary \
				and (e.get("use") is float or e.get("use") is int)):
			continue
		var bytes := JSON.stringify(e.data).to_utf8_buffer().size()
		if bytes > MAX_ENTRY_BYTES:
			continue
		var use := int(e.use)
		_entries[e.key] = {"data": e.data, "use": use, "bytes": bytes + _ENTRY_OVERHEAD}
		_counter = maxi(_counter, use)
	_evict()


static func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var j := JSON.new()
	return j.data if j.parse(text) == OK else null


## Same atomic approach as ProgressStore.save: temp file, remove the old one, rename (copy if
## the rename fails). Any failure leaves things as they were and says nothing.
func _save() -> void:
	_dirty = false
	var list := []
	for k in _entries:
		list.append({"key": k, "data": _entries[k].data, "use": _entries[k].use})
	var text := JSON.stringify({"version": FORMAT, "entries": list})
	var dir := _path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		if _no_dir or DirAccess.make_dir_recursive_absolute(dir) != OK:
			_no_dir = true
			return
	var tmp := _path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(text)
	var err := f.get_error()
	f.close()
	if err != OK or (FileAccess.file_exists(_path) and DirAccess.remove_absolute(_path) != OK):
		DirAccess.remove_absolute(tmp)
		return
	if DirAccess.rename_absolute(tmp, _path) != OK and DirAccess.copy_absolute(tmp, _path) == OK:
		DirAccess.remove_absolute(tmp)
