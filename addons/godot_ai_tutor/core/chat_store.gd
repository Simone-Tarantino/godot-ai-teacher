class_name ChatStore
extends RefCounted
## Le chat di «Chiedi al tutor» su disco: un file JSON per chat (TutorChat.to_dict:
## testi, risposte, riepilogo, titolo e date; mai immagini né API key) nella
## cartella `.godot_ai_tutor/chats/` del progetto, accanto all'avanzamento del
## tutorial. La cartella ha un `.gitignore` che esclude tutto (le chat non finiscono
## per sbaglio in un repository) e un `.gdignore` (Godot non le importa).
## Al massimo MAX_CHATS: oltre, si elimina quella aggiornata meno di recente.
## Un file illeggibile o di una versione sconosciuta si ignora senza errori.
## Ogni funzione prende la cartella: i test ne passano una temporanea.

const DEFAULT_DIR := "res://.godot_ai_tutor/chats"
const MAX_CHATS := 50
const GITIGNORE := "*\n"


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


## La chat `id`, o null (manca, illeggibile, versione sconosciuta, id non valido).
static func load_chat(id: String, dir := DEFAULT_DIR) -> TutorChat:
	if not valid_id(id):
		return null
	var path := path_of(id, dir)
	if not FileAccess.file_exists(path):
		return null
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
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".json"):
			continue
		var c := load_chat(f.get_basename(), dir)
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


## Oltre MAX_CHATS si tolgono le meno recenti, mai `keep` (quella appena scritta).
static func _prune(dir: String, keep: String) -> void:
	var all := list(dir)
	var i := all.size() - 1
	while all.size() > MAX_CHATS and i >= 0:
		if all[i].id != keep:
			remove(all[i].id, dir)
			all.remove_at(i)
		i -= 1
