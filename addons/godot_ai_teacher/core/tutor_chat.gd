class_name TutorChat
extends RefCounted
## Una chat di «Chiedi al tutor»: i messaggi in ordine (domanda della persona,
## risposta del tutor, alternati), il titolo (dalla prima risposta), le date e il
## riepilogo della compattazione.
##
## `history()` è la cronologia da mandare al modello prima del messaggio nuovo:
## ruoli user/assistant alternati, il primo è user, l'ultimo assistant. Le domande
## vecchie viaggiano senza regole, passo e fotografia (quelli li porta solo il
## messaggio nuovo); le risposte come il loro JSON. Dopo una compattazione i turni
## riassunti non si mandano più: il riepilogo apre la prima domanda rimasta.
##
## Le immagini degli allegati vivono solo in memoria (chiavi che iniziano con "_",
## che `to_dict` non scrive): una chat ricaricata da disco manda al loro posto una
## nota testuale, e così ogni turno che sfora il tetto di MAX_IMAGES.

const VERSION := 1
## Al massimo tante immagini per richiesta, messaggio nuovo compreso: le più vecchie della
## cronologia lasciano il posto; se il messaggio nuovo da solo ne ha di più, i suoi video
## tengono fotogrammi distribuiti nel tempo (TutorAttachments.fit).
const MAX_IMAGES := 20
## Compattazione automatica quando la cronologia da mandare supera tanti caratteri (stima prudente:
## circa 6-8 mila token, a cui si aggiungono le regole e la fotografia del messaggio nuovo).
const COMPACT_AT := 24000
## Scambi (domanda e risposta) che la compattazione automatica lascia interi.
const KEEP_EXCHANGES := 3
## Scambi che la compattazione chiesta a mano lascia interi.
const KEEP_MANUAL := 1

var id := ""
var title := ""
var created := 0
var updated := 0
## Riepilogo dei messaggi da 0 a `compacted` (escluso); "" se mai compattata.
var summary := ""
var compacted := 0
## I token spesi per questa chat, compattazioni comprese.
var usage := TokenUsage.new()
## {"role": "user", "text", "attachments": [tipi], "_images", "_note", "_thumbs"} oppure
## {"role": "assistant", "data": risposta nella forma di StepSchema.question_schema}.
var messages: Array[Dictionary] = []
## La soglia in uso (COMPACT_AT; i test la abbassano).
var compact_at := COMPACT_AT


## Una chat vuota, con un id che comincia dalla data (ordinabile, valido per ChatStore).
static func create(now: int = int(Time.get_unix_time_from_system())) -> TutorChat:
	var c := TutorChat.new()
	var t := Time.get_datetime_dict_from_unix_time(now)
	c.id = "chat-%04d%02d%02d-%02d%02d%02d-%04x" % [t.year, t.month, t.day, t.hour, t.minute, t.second,
		randi() % 0x10000]
	c.created = now
	c.updated = now
	return c


func is_empty() -> bool:
	return messages.is_empty()


## Quante risposte del tutor ci sono.
func exchanges() -> int:
	return messages.size() / 2


## Una domanda (testo come scritto, allegati di TutorAttachments) e la sua risposta.
func add_exchange(question: String, attachments: Array, answer: Dictionary, now: int = int(Time.get_unix_time_from_system())) -> void:
	var thumbs: Array = []
	for a in attachments:
		if a is Dictionary and a.get("thumb") is Texture2D:
			thumbs.append(a.thumb)
	messages.append({"role": "user", "text": TutorPrompts.clean_question(question),
		"attachments": TutorAttachments.kinds_of(attachments), "_images": TutorAttachments.images(attachments),
		"_note": TutorAttachments.describe(attachments), "_thumbs": thumbs})
	messages.append({"role": "assistant", "data": answer.duplicate(true)})
	if title == "":
		title = title_of(answer)
	updated = now
	_release_unsendable()


## Il titolo di una risposta in testo semplice (marcatori e `**` ridotti al testo visibile).
static func title_of(answer: Dictionary) -> String:
	var t: Variant = answer.get("title")
	return TutorText.strip_links(t).replace("**", "").strip_edges() if t is String else ""


## La cronologia da mandare prima del messaggio nuovo, che porta `current_images` immagini:
## [{"role", "text", "images"}], alternata, dalla prima domanda non compattata.
## `vision` false (il modello attivo non legge immagini): nessuna immagine, solo le note.
func history(current_images := 0, vision := true) -> Array:
	var kept := messages.slice(compacted)
	var with_images := _sendable(kept, maxi(0, MAX_IMAGES - current_images)) if vision else {}
	var out: Array = []
	for i in kept.size():
		var m: Dictionary = kept[i]
		if m.get("role") == "user":
			var note: String = m.get("_note", "") if with_images.has(i) else \
				TutorAttachments.unavailable_note(m.get("attachments", []))
			var text := TutorPrompts.history_user(str(m.get("text", "")), note)
			if out.is_empty() and summary != "":
				text = TutorPrompts.summary_block(summary) + "\n\n" + text
			out.append({"role": "user", "text": text, "images": m.get("_images", []) if with_images.has(i) else []})
		else:
			out.append({"role": "assistant", "text": JSON.stringify(m.get("data", {})), "images": []})
	return out


## Gli indici dei turni di `kept` le cui immagini stanno in `budget`, dai più recenti: il primo
## che non ci sta le perde, e con lui tutti i più vecchi.
static func _sendable(kept: Array, budget: int) -> Dictionary:
	var out := {}
	for i in range(kept.size() - 1, -1, -1):
		var imgs: Array = kept[i].get("_images", [])
		if kept[i].get("role") != "user" or imgs.is_empty():
			continue
		if imgs.size() > budget:
			break
		out[i] = true
		budget -= imgs.size()
	return out


## Le immagini che non potranno più partire (nemmeno con un messaggio nuovo senza immagini: i
## turni più recenti occupano già il posto) lasciano la memoria; le miniature restano a schermo.
func _release_unsendable() -> void:
	var kept := messages.slice(compacted)
	var ok := _sendable(kept, MAX_IMAGES)
	for i in kept.size():
		if not ok.has(i) and kept[i].has("_images"):
			kept[i].erase("_images")


## Stima di quanto pesa la cronologia: i caratteri dei testi che `history()` manda.
func history_chars() -> int:
	var n := 0
	for m in history():
		n += (m.text as String).length()
	return n


## Fin dove (indice escluso) si può compattare lasciando interi gli ultimi `keep` scambi.
func compactable_until(keep := KEEP_EXCHANGES) -> int:
	return maxi(0, messages.size() - maxi(1, keep) * 2)


func can_compact(keep := KEEP_EXCHANGES) -> bool:
	return compactable_until(keep) > compacted


## La cronologia ha passato la soglia e c'è qualcosa di vecchio da riassumere.
func needs_compaction() -> bool:
	return can_compact() and history_chars() > compact_at


## I messaggi che una compattazione fino a `until` riassume (quelli dopo il riepilogo di prima).
func to_compact(until := -1) -> Array:
	return messages.slice(compacted, compactable_until() if until < 0 else until)


## Il riepilogo nuovo copre i messaggi fino a `until` (escluso): le loro immagini si lasciano
## andare, le miniature restano a schermo per questa sessione.
func apply_summary(text: String, until: int) -> void:
	until = clampi(until, compacted, compactable_until(KEEP_MANUAL))
	for i in until:
		for k in ["_images", "_note"]:
			messages[i].erase(k)
	summary = text.strip_edges()
	compacted = until


## Quello che si salva: niente immagini né miniature (le chiavi con "_").
func to_dict() -> Dictionary:
	var out: Array = []
	for m in messages:
		var copy := {}
		for k in m:
			if not str(k).begins_with("_"):
				copy[k] = m[k]
		out.append(copy)
	return {"version": VERSION, "id": id, "title": title, "created": created, "updated": updated,
		"summary": summary, "compacted": compacted, "usage": usage.to_dict(), "messages": out}


## null se `d` non è una chat di questa versione o i messaggi non si alternano come devono.
static func from_dict(d: Variant) -> TutorChat:
	if not d is Dictionary or int(d.get("version", 0)) != VERSION or not d.get("id") is String \
			or not d.get("messages") is Array:
		return null
	var list: Array = d.messages
	if list.size() % 2 != 0:
		return null
	var c := TutorChat.new()
	for i in list.size():
		var m: Variant = list[i]
		if not m is Dictionary:
			return null
		if i % 2 == 0:
			if m.get("role") != "user" or not m.get("text") is String:
				return null
			var kinds: Array = []
			for k in (m.get("attachments") if m.get("attachments") is Array else []):
				if k is String and TutorAttachments.SHORT.has(k):
					kinds.append(k)
			c.messages.append({"role": "user", "text": m.text, "attachments": kinds})
		else:
			if m.get("role") != "assistant" or not m.get("data") is Dictionary:
				return null
			c.messages.append({"role": "assistant", "data": m.data})
	c.id = d.id
	c.title = str(d.get("title", "")) if d.get("title") is String else ""
	c.created = int(d.get("created", 0)) if d.get("created") is float or d.get("created") is int else 0
	c.updated = int(d.get("updated", 0)) if d.get("updated") is float or d.get("updated") is int else c.created
	c.summary = str(d.get("summary", "")) if d.get("summary") is String else ""
	c.usage = TokenUsage.from_dict(d.get("usage"), not c.messages.is_empty())
	var n: Variant = d.get("compacted", 0)
	c.compacted = clampi(int(n), 0, c.compactable_until(KEEP_MANUAL)) if n is float or n is int else 0
	c.compacted -= c.compacted % 2  # Un riepilogo copre scambi interi.
	if c.summary.strip_edges() == "":
		c.compacted = 0
	if c.compacted == 0:
		c.summary = ""
	return c
