class_name TutorQuestion
extends RefCounted
## «Chiedi al tutor»: porta una domanda libera (con o senza allegati) al modello.
##
## Passa dal cancello di API key e consenso di TutorFlow (`TutorFlow.ask`), ma
## non dal motore: non dipende da un tutorial in corso né lo cambia, e il
## motore occupato non la blocca. Una domanda alla volta. La fotografia del
## progetto e il passo corrente si leggono quando la domanda parte davvero.
## Gli allegati restano in memoria: qui se ne tiene solo una copia
## dell'elenco per la durata della richiesta.

signal busy_changed(busy: bool)
## La risposta, nella forma di StepSchema.question_schema().
signal answered(data: Dictionary)
## L'errore da mostrare (anche il rifiuto del cancello).
signal failed(message: String)

var busy := false
## image_check() -> "" se il modello attivo può ricevere immagini, altrimenti il
## messaggio da mostrare. Si guarda quando la domanda parte davvero (anche dopo il
## cancello, se nel frattempo la persona ha cambiato modello); solo con allegati.
var image_check := Callable()

var _ai
var _gate: Callable
var _snapshot: Callable
var _step: Callable


## `ai`: oggetto con question(text, step, snap, attachments) awaitable (TutorAI).
## `gate(intent, on_refused)`: TutorFlow.ask (non valida: si chiama subito).
## `snapshot()` -> Dictionary; `current_step()` -> Dictionary ({} senza tutorial).
func setup(ai, gate: Callable, snapshot: Callable, current_step: Callable) -> void:
	_ai = ai
	_gate = gate
	_snapshot = snapshot
	_step = current_step


## false se non parte niente: già occupata, oppure né testo né allegati.
func send(text: String, attachments: Array) -> bool:
	if busy or _ai == null:
		return false
	var q := TutorPrompts.clean_question(text)
	if q == "" and attachments.is_empty():
		return false
	var intent := _run.bind(q, attachments.duplicate())
	var refused := func(message: String) -> void: failed.emit(message)
	if _gate.is_valid():
		_gate.call(intent, refused)
	else:
		intent.call()
	return true


func _run(q: String, attachments: Array) -> void:
	if busy:
		return
	if not attachments.is_empty() and image_check.is_valid():
		var refusal: Variant = image_check.call()
		if refusal is String and refusal != "":
			failed.emit(refusal)
			return
	_set_busy(true)
	var step: Variant = _step.call() if _step.is_valid() else {}
	var snap: Variant = _snapshot.call() if _snapshot.is_valid() else {}
	var r: Variant = await _ai.question(q, step if step is Dictionary else {}, snap if snap is Dictionary else {},
		attachments)
	_set_busy(false)
	if r is Dictionary and r.get("ok") == true and r.get("data") is Dictionary and TutorText.explain_plain(r.data) != "":
		answered.emit(r.data)
	else:
		var e: Variant = r.get("error") if r is Dictionary else null
		failed.emit(e if e is String and e != "" else ClaudeClient.ERR_UNREADABLE)


func _set_busy(value: bool) -> void:
	busy = value
	busy_changed.emit(value)
