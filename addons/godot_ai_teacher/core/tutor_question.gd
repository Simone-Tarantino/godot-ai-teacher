class_name TutorQuestion
extends RefCounted
## «Chiedi al tutor»: una conversazione (TutorChat) con il modello. Ogni domanda
## (con o senza allegati) porta con sé la cronologia della chat corrente; la
## risposta entra nella chat, che si salva (ChatStore) in `store_dir`.
##
## Passa dal cancello di API key e consenso di TutorFlow (`TutorFlow.ask`), ma
## non dal motore: non dipende da un tutorial in corso né lo cambia, e il
## motore occupato non la blocca. Una richiesta alla volta (domanda o
## compattazione). La fotografia del progetto e il passo corrente si leggono
## quando la domanda parte davvero e vanno solo nel messaggio nuovo.
## Gli allegati restano in memoria: qui se ne tiene solo una copia dell'elenco
## per la durata della richiesta, e la chat ne tiene le immagini finché il loro
## turno non è compattato (mai su disco).
##
## Compattazione: dopo una risposta, se la cronologia passa la soglia di
## TutorChat, una chiamata riassume i turni vecchi (TutorChat.KEEP_EXCHANGES
## restano interi); a mano con `compact_now` (ne resta intero uno). Se fallisce la
## chat continua con la cronologia intera e `notice` lo dice.

signal busy_changed(busy: bool)
## La risposta, nella forma di StepSchema.question_schema() (è già nella chat).
signal answered(data: Dictionary)
## L'errore da mostrare (anche il rifiuto del cancello).
signal failed(message: String)
## La chat corrente è un'altra (nuova, riaperta, ripresa all'avvio, dopo l'eliminazione).
signal chat_changed(chat: TutorChat)
## Una compattazione comincia (true) o finisce (false).
signal compacting_changed(on: bool)
## La chat ha un riepilogo nuovo (TutorChat.compacted dice fin dove).
signal compacted()
## Un avviso che non è un errore della domanda (compattazione non riuscita, salvataggio).
signal notice(message: String)
## La richiesta in volo è stata annullata (domanda o compattazione): niente errore, niente avviso.
signal cancelled()
## Inoltrato dall'AI: parte un (nuovo) tentativo della richiesta in volo.
signal attempt_started(n: int)
## I token spesi per la chat corrente sono cambiati.
signal usage_changed(usage: TokenUsage)

const COMPACT_FAILED := "Non sono riuscito a compattare la conversazione: continuo con la cronologia intera."
const NOTHING_TO_COMPACT := "La conversazione è ancora corta: non c'è niente da compattare."
const SAVE_FAILED := "Non riesco a salvare la chat su disco: resta disponibile finché l'editor è aperto."
const CHAT_MISSING := "Questa chat non si riesce più a leggere: forse è stata eliminata."

var busy := false
## image_check() -> "" se il modello attivo può ricevere immagini, altrimenti il
## messaggio da mostrare. Si guarda quando la domanda parte davvero (anche dopo il
## cancello, se nel frattempo la persona ha cambiato modello); solo con allegati.
var image_check := Callable()
## La chat in corso (quella che la finestra mostra).
var chat: TutorChat = TutorChat.create()
## Dove si salvano le chat: "" = da nessuna parte (i test; il plugin mette ChatStore.DEFAULT_DIR).
var store_dir := ""

var _ai
var _gate: Callable
var _snapshot: Callable
var _step: Callable


## `ai`: oggetto con question(text, step, snap, attachments, history) e compact_chat(previous, turns)
## awaitable (TutorAI). `gate(intent, on_refused)`: TutorFlow.ask (non valida: si chiama subito).
## `snapshot()` -> Dictionary; `current_step()` -> Dictionary ({} senza tutorial).
func setup(ai, gate: Callable, snapshot: Callable, current_step: Callable) -> void:
	_ai = ai
	_gate = gate
	_snapshot = snapshot
	_step = current_step
	if ai != null and ai.has_signal("attempt_started") and not ai.is_connected("attempt_started", _on_attempt_started):
		ai.connect("attempt_started", _on_attempt_started)
	if ai != null and ai.has_signal("used") and not ai.is_connected("used", _on_used):
		ai.connect("used", _on_used)


## false se non parte niente: già occupata, oppure né testo né allegati.
func send(text: String, attachments: Array, effort := "medium") -> bool:
	if busy or _ai == null:
		return false
	var q := TutorPrompts.clean_question(text)
	if q == "" and attachments.is_empty():
		return false
	_through_gate(_run.bind(q, attachments.duplicate(), effort))
	return true


## Annulla la richiesta in volo (domanda o compattazione); non fa niente se non c'è.
func cancel() -> void:
	if busy and _ai != null and _ai.has_method("cancel"):
		_ai.cancel()


## Compatta subito la chat (lascia intero l'ultimo scambio). false se non parte niente.
func compact_now() -> bool:
	if busy or _ai == null:
		return false
	if not chat.can_compact(TutorChat.KEEP_MANUAL):
		notice.emit(TutorLang.t(NOTHING_TO_COMPACT))
		return false
	_through_gate(_compact.bind(TutorChat.KEEP_MANUAL))
	return true


## Una chat nuova, vuota (si salva alla prima risposta). false mentre una richiesta è in volo.
func new_chat() -> bool:
	if busy:
		return false
	chat = TutorChat.create()
	chat_changed.emit(chat)
	return true


## Riapre la chat salvata `id`, che si può continuare.
func open_chat(id: String) -> bool:
	if busy:
		return false
	var c := ChatStore.load_chat(id, store_dir) if store_dir != "" else null
	if c == null:
		failed.emit(TutorLang.t(CHAT_MISSING))
		return false
	chat = c
	chat_changed.emit(chat)
	return true


## Elimina la chat salvata `id`; se è quella in corso se ne comincia una nuova.
func delete_chat(id: String) -> bool:
	if busy:
		return false
	if store_dir != "":
		ChatStore.remove(id, store_dir)
	if id == chat.id:
		chat = TutorChat.create()
		chat_changed.emit(chat)
	return true


## Le chat salvate, dalla più recente: [{"id", "title", "updated"}].
func list_chats() -> Array:
	return ChatStore.list(store_dir) if store_dir != "" else []


## All'apertura dell'editor: si riprende l'ultima chat salvata (se c'è).
func restore_last() -> void:
	var c := ChatStore.latest(store_dir) if store_dir != "" else null
	if c != null:
		chat = c
	chat_changed.emit(chat)


func _through_gate(intent: Callable) -> void:
	var refused := func(message: String) -> void: failed.emit(message)
	if _gate.is_valid():
		_gate.call(intent, refused)
	else:
		intent.call()


func _run(q: String, attachments: Array, effort := "medium") -> void:
	if busy:
		return
	if not attachments.is_empty() and image_check.is_valid():
		var refusal: Variant = image_check.call()
		if refusal is String and refusal != "":
			failed.emit(refusal)
			return
	_set_busy(true)
	var c := chat
	attachments = TutorAttachments.fit(attachments, TutorChat.MAX_IMAGES)
	var step: Variant = _step.call() if _step.is_valid() else {}
	var snap: Variant = _snapshot.call() if _snapshot.is_valid() else {}
	# Un modello senza vista rifiuterebbe l'intera richiesta: le immagini vecchie restano a casa.
	var vision := not (image_check.is_valid() and str(image_check.call()) != "")
	var history := c.history(TutorAttachments.images(attachments).size(), vision)
	var r: Variant = await _ai.question(q, step if step is Dictionary else {}, snap if snap is Dictionary else {},
		attachments, history, effort)
	_set_busy(false)
	if r is Dictionary and r.get("ok") == true and r.get("data") is Dictionary and TutorText.explain_plain(r.data) != "":
		c.add_exchange(q, attachments, r.data)
		_save(c)
		answered.emit(r.data)
		if c == chat and c.needs_compaction():
			await _compact(TutorChat.KEEP_EXCHANGES)
	elif _was_cancelled(r):
		_save_usage(c)
		cancelled.emit()
	else:
		_save_usage(c)
		var e: Variant = r.get("error") if r is Dictionary else null
		failed.emit(e if e is String and e != "" else TutorLang.t(ClaudeClient.ERR_UNREADABLE))


func _compact(keep: int) -> void:
	if busy:
		return
	var c := chat
	var until := c.compactable_until(keep)
	if until <= c.compacted:
		notice.emit(TutorLang.t(NOTHING_TO_COMPACT))
		return
	compacting_changed.emit(true)
	_set_busy(true)
	var r: Variant = await _ai.compact_chat(c.summary, c.to_compact(until), "low")
	_set_busy(false)
	compacting_changed.emit(false)
	var s: Variant = r.get("data", {}).get("summary") if r is Dictionary and r.get("ok") == true \
		and r.get("data") is Dictionary else null
	if s is String and s.strip_edges() != "":
		c.apply_summary(s, until)
		_save(c)
		if c == chat:
			compacted.emit()
	elif _was_cancelled(r):
		_save_usage(c)
		cancelled.emit()
	else:
		_save_usage(c)
		notice.emit(TutorLang.t(COMPACT_FAILED))


static func _was_cancelled(r: Variant) -> bool:
	return r is Dictionary and r.get("cancelled") == true


func _on_attempt_started(n: int) -> void:
	attempt_started.emit(n)


## Le richieste passano una alla volta e la chat non cambia mentre se ne aspetta una.
func _on_used(tokens: Dictionary) -> void:
	chat.usage.add(tokens)
	usage_changed.emit(chat.usage)


## Dopo un turno non riuscito: si salva solo il consumo. Una chat ancora vuota non va su disco.
func _save_usage(c: TutorChat) -> void:
	if not c.is_empty():
		_save(c)


func _save(c: TutorChat) -> void:
	if store_dir != "" and ChatStore.save(c, store_dir) != OK:
		notice.emit(TutorLang.t(SAVE_FAILED))


func _set_busy(value: bool) -> void:
	busy = value
	busy_changed.emit(value)
