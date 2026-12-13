class_name ChatStore
extends RefCounted
## Le chat di «Chiedi al tutor» su disco: un file JSON per chat (TutorChat.to_dict:
## testi, risposte, riepilogo, titolo e date; mai immagini né API key) nella
## cartella `.godot_ai_teacher/chats/` del progetto, accanto all'avanzamento del
## tutorial. La cartella ha un `.gitignore` che esclude tutto (le chat non finiscono
## per sbaglio in un repository) e un `.gdignore` (Godot non le importa).
## Al massimo MAX_CHATS: oltre, si elimina quella aggiornata meno di recente.
## Un file illeggibile o di una versione sconosciuta si ignora senza errori.
## Ogni funzione prende la cartella: i test ne passano una temporanea.

const DEFAULT_DIR := "res://.godot_ai_teacher/chats"
const MAX_CHATS := 50
const GITIGNORE := "*\n"

## Quante chat sono state lette e analizzate (per i test: salvare non deve rileggerle tutte).
static var reads := 0


## Solo lettere, cifre, - e _: un id non può uscire dalla cartella.
static func valid_id(id: String) -> bool:
	if id.is_empty() or id.length() > 64:
		return false
	for ch in id:
		if not (ch == "-" or ch == "_" or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9")):
			return false
	return true


static func path_of(id: String, dir := DEFAULT_DIR) -> String:
	return dir.path_join(id + ".json")


## Scrive `chat` (OK o l'errore). Come ProgressStore: prima un file temporaneo, poi si toglie il
## vecchio e si rinomina, così il file non resta mai scritto a metà. Poi si rispetta MAX_CHATS.
static func save(chat: TutorChat, dir := DEFAULT_DIR) -> Error:
	if chat == null or not valid_id(chat.id):
		return ERR_INVALID_PARAMETER
	var err := _ensure_dir(dir)
	if err != OK:
		return err
	var path := path_of(chat.id, dir)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(chat.to_dict(), "\t"))
	err = f.get_error()
	f.close()
	if err != OK:
		DirAccess.remove_absolute(tmp)
		return err
	if FileAccess.file_exists(path):
		err = DirAccess.remove_absolute(path)
		if err != OK:
			DirAccess.remove_absolute(tmp)
			return err
	err = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		err = DirAccess.copy_absolute(tmp, path)
		DirAccess.remove_absolute(tmp)
		if err != OK:
			return err
	_prune(dir, chat.id)
	return OK


## La chat `id`, o null (manca, illeggibile, versione sconosciuta, id non valido). Se manca il
## file ma c'è il temporaneo (salvataggio interrotto tra la rimozione e la rinomina), quello è la
## versione più recente: se è completo torna al suo posto.
static func load_chat(id: String, dir := DEFAULT_DIR) -> TutorChat:
	if not valid_id(id):
		return null
	var path := path_of(id, dir)
	if not FileAccess.file_exists(path):
		var c := _parse(path + ".tmp", id)
		if c != null and DirAccess.rename_absolute(path + ".tmp", path) != OK:
			DirAccess.copy_absolute(path + ".tmp", path)
			DirAccess.remove_absolute(path + ".tmp")
		return c
	return _parse(path, id)


static func _parse(path: String, id: String) -> TutorChat:
	if not FileAccess.file_exists(path):
		return null
	reads += 1
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	var c := TutorChat.from_dict(j.data)
	if c == null or c.id != id:
		return null
	return c


## Le chat leggibili, dalla più recente: [{"id", "title", "updated"}].
static func list(dir := DEFAULT_DIR) -> Array:
	var out: Array = []
	for id in _ids(dir):
		var c := load_chat(id, dir)
		if c != null:
			out.append({"id": c.id, "title": c.title, "updated": c.updated})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.updated > b.updated or (a.updated == b.updated and a.id > b.id))
	return out


## La chat aggiornata più di recente, o null.
static func latest(dir := DEFAULT_DIR) -> TutorChat:
	var all := list(dir)
	return load_chat(all[0].id, dir) if not all.is_empty() else null


static func remove(id: String, dir := DEFAULT_DIR) -> void:
	if not valid_id(id):
		return
	for p in [path_of(id, dir), path_of(id, dir) + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


static func _ensure_dir(dir: String) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		return err
	for pair in [[".gitignore", GITIGNORE], [".gdignore", ""]]:
		var p: String = dir.path_join(pair[0])
		if not FileAccess.file_exists(p):
			var g := FileAccess.open(p, FileAccess.WRITE)
			if g != null:
				g.store_string(pair[1])
				g.close()
	return OK


## Gli id dei file di chat della cartella (anche quelli rimasti solo come temporaneo).
static func _ids(dir: String) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		var id := ""
		if f.ends_with(".json"):
			id = f.get_basename()
		elif f.ends_with(".json.tmp") and not FileAccess.file_exists(dir.path_join(f.trim_suffix(".tmp"))):
			id = f.trim_suffix(".json.tmp")
		if valid_id(id) and not out.has(id):
			out.append(id)
	return out


## Oltre MAX_CHATS file si tolgono quelli scritti meno di recente (data del file, poi nome:
## gli id cominciano dalla data), mai `keep`. Sotto il limite non si legge nessuna chat.
static func _prune(dir: String, keep: String) -> void:
	var ids := _ids(dir)
	if ids.size() <= MAX_CHATS:
		return
	var aged: Array = []
	for id in ids:
		aged.append([FileAccess.get_modified_time(path_of(id, dir)), id])
	aged.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var extra := ids.size() - MAX_CHATS
	for e in aged:
		if extra <= 0:
			break
		if e[1] != keep:
			remove(e[1], dir)
			extra -= 1
