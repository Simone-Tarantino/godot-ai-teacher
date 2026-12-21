@tool
class_name LearnerMemory
extends RefCounted
## I concetti che la persona ha incontrato nei passi completati, in qualunque progetto: vanno al
## modello quando prepara un tutorial nuovo, che così li richiama invece di rispiegarli da capo.
## Un solo file JSON per persona, nella cartella dei dati dell'editor, mai in un progetto. Contiene
## soltanto le frasi «Cosa impari» dei passi: né richieste, né codice, né nomi di progetti (salvo
## che il modello ne abbia citato uno nella frase).
## Si rilegge a ogni uso, così due editor aperti non si cancellano i concetti a vicenda. Un file
## mancante o rovinato è una memoria vuota; una scrittura fallita non dice nulla.

const FORMAT := 1
const FILE_NAME := "godot_ai_teacher_memory.json"
## I più vecchi oltre questo numero si dimenticano: è anche quanto si manda al modello.
const MAX_CONCEPTS := 60
const MAX_CHARS := 200

var _path: String


func _init(path: String) -> void:
	_path = path


## Il file usato nell'editor; fuori dall'editor (o se la cartella non è nota) `user://`.
static func editor_path() -> String:
	var dir := ""
	if Engine.is_editor_hint():
		var paths := EditorInterface.get_editor_paths()
		if paths != null:
			dir = paths.get_data_dir()
	return (dir if dir != "" else "user://").path_join(FILE_NAME)


## Dal più vecchio al più recente.
func concepts() -> Array[String]:
	var out: Array[String] = []
	var json := JSON.new()
	if not FileAccess.file_exists(_path) or json.parse(FileAccess.get_file_as_string(_path)) != OK:
		return out
	var raw: Variant = json.data
	if not (raw is Dictionary and raw.get("version") is float and int(raw.version) == FORMAT and raw.get("concepts") is Array):
		return out
	for c in raw.concepts:
		if c is String and _clean(c) != "":
			out.append(_clean(c))
	return out.slice(-MAX_CONCEPTS)


## Un concetto già presente (a parte maiuscole e punto finale) torna tra i più recenti.
func add(concept: String) -> void:
	var text := _clean(concept)
	if text == "":
		return
	var list := concepts().filter(func(c: String) -> bool: return _same(c) != _same(text))
	list.append(text)
	_save(list.slice(-MAX_CONCEPTS))


func size() -> int:
	return concepts().size()


## *Dimentica tutto*: il file sparisce.
func clear() -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


static func _clean(text: String) -> String:
	return " ".join(text.split("\n", false)).strip_edges().left(MAX_CHARS)


static func _same(text: String) -> String:
	return text.to_lower().trim_suffix(".")


func _save(list: Array) -> void:
	if DirAccess.make_dir_recursive_absolute(_path.get_base_dir()) != OK:
		return
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"version": FORMAT, "concepts": list}, "\t"))
		f.close()
