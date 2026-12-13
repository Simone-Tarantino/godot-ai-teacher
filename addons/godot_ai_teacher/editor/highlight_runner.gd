@tool
class_name HighlightRunner
extends Node
## Mostra in sequenza le evidenziazioni di un passo sulla maschera.
##
## Si mostra l'evidenziazione corrente; un click sul bersaglio passa alla
## successiva (a fine frame, così il click arriva al controllo). Se il bersaglio corrente non si trova (per esempio la persona
## ha chiuso una finestra) si mostra la prima evidenziazione precedente che si
## trova, altrimenti la prima successiva che si trova (dando il testo di quelle
## saltate); se non se ne trova nessuna si toglie la maschera e si emette
## `text_only`. Finite le evidenziazioni la maschera resta spenta: il passo lo
## chiude il motore.

## L'evidenziazione corrente non si può mostrare: solo il testo.
signal text_only(text: String)
## La persona ha tolto l'evidenziazione con Esc; `text` è quello dell'evidenziazione tolta.
signal dismissed(text: String)
## La persona ha cliccato il bersaglio dell'ultima evidenziazione: la sequenza è finita.
signal finished()

const POLL_SECONDS := 0.3
## Un secondo click entro questo intervallo dall'avanzamento precedente (doppio
## click: la maschera emette `target_clicked` a ogni pressione) è ignorato.
const CLICK_DEBOUNCE_MSEC := 400

var click_debounce_msec := CLICK_DEBOUNCE_MSEC

var _catalog = null
var _overlay = null
var _keep: Array[Control] = []
var _list: Array = []
var _index := 0
var _running := false
var _shown_index := -1
var _shown_control: Control = null
var _shown_rect := Rect2()
var _text_only_sent := false
# Rientranza: la maschera può emettere `target_lost` dentro `show_target`.
var _showing := false
var _lost_while_showing := false
# Indici che la maschera ha rifiutato: non si riprovano fino al prossimo tick.
var _rejected := {}
var _last_advance_msec := -1000000
var _timer := Timer.new()


func _init() -> void:
	_timer.wait_time = POLL_SECONDS
	_timer.one_shot = false
	_timer.autostart = false
	_timer.timeout.connect(_on_tick)
	add_child(_timer, false, Node.INTERNAL_MODE_BACK)


## `catalog` ha `resolve(id, arg)`; `overlay` ha `show_target`, `clear` e i
## segnali `target_clicked` e `target_lost` (e, se c'è, `dismissed`).
func setup(catalog, overlay, keep_clickable: Array[Control]) -> void:
	stop()
	if _overlay != null and _overlay != overlay and is_instance_valid(_overlay):
		_overlay.target_clicked.disconnect(_on_target_clicked)
		_overlay.target_lost.disconnect(_on_target_lost)
		if _overlay.has_signal("dismissed") and _overlay.is_connected("dismissed", _on_dismissed):
			_overlay.disconnect("dismissed", _on_dismissed)
	_catalog = catalog
	_overlay = overlay
	_keep = keep_clickable.duplicate()
	if not _overlay.target_clicked.is_connected(_on_target_clicked):
		_overlay.target_clicked.connect(_on_target_clicked)
	if not _overlay.target_lost.is_connected(_on_target_lost):
		_overlay.target_lost.connect(_on_target_lost)
	if _overlay.has_signal("dismissed") and not _overlay.is_connected("dismissed", _on_dismissed):
		_overlay.connect("dismissed", _on_dismissed)


## Riparte con `highlights` (ognuno `{"target", "arg", "text"}`), dalla
## posizione `start` (0 = dalla prima). La protezione dal doppio click resta:
## un click subito dopo l'ultimo avanzamento, anche della sequenza di prima, non conta.
func run(highlights: Array, start := 0) -> void:
	var last_advance := _last_advance_msec
	_reset()
	_last_advance_msec = last_advance
	if not _has_overlay():
		return  # setup() non ancora chiamato o maschera liberata: niente da mostrare.
	_list = highlights.duplicate()
	if _list.is_empty():
		_overlay.clear()
		return
	_index = clampi(start, 0, _list.size())
	_running = true
	_timer.start()
	poll()


func stop() -> void:
	var was_running := _running or not _list.is_empty()
	_reset()
	_list = []
	if was_running and _has_overlay():
		_overlay.clear()


## L'evidenziazione a cui è arrivata la sequenza (quante ne sono state cliccate).
func position() -> int:
	return _index


## Vero se il Timer interno è attivo (c'è qualcosa da evidenziare).
func is_polling() -> bool:
	return not _timer.is_stopped()


## Rivaluta che cosa mostrare. Chiamato dal Timer, da `target_lost` e dai test.
func poll() -> void:
	if not _running or _showing:
		return
	if not _has_overlay():
		_finish()
		return
	if _index >= _list.size():
		_finish()
		finished.emit()
		return
	for i in range(mini(_index, _list.size() - 1), -1, -1):
		if _rejected.has(i):
			continue
		var found: Dictionary = _resolve(_list[i])
		if found.is_empty():
			continue
		var control: Control = found.control
		var rect: Rect2 = found.get("rect", Rect2())
		if i == _shown_index and control == _shown_control and rect == _shown_rect:
			return
		if _show(i, control, rect):
			return
	if _skip_forward():
		return
	if _shown_index != -1 or not _text_only_sent:
		_forget_shown()
		_text_only_sent = true
		_overlay.clear()
		text_only.emit(str(_list[_index].get("text", "")))


## Nulla dalla corrente in giù si può mostrare: se un'evidenziazione successiva
## si trova (la persona ha fatto a mano quelle prima, o il loro controllo non
## esiste su questa piattaforma, come i menu con la barra di sistema di macOS) si
## salta lì e si dà il testo di quelle saltate. Vero se ne ha mostrata una.
func _skip_forward() -> bool:
	for j in range(_index + 1, _list.size()):
		if _rejected.has(j):
			continue
		var found: Dictionary = _resolve(_list[j])
		if found.is_empty():
			continue
		if not _show(j, found.control, found.get("rect", Rect2())):
			continue
		if not _running:
			return true
		var skipped: Array[String] = []
		for k in range(_index, j):
			skipped.append(str(_list[k].get("text", "")) if _list[k] is Dictionary else "")
		_index = j
		text_only.emit("\n".join(skipped))
		return true
	return false


## Mostra l'evidenziazione `i`; false se la maschera l'ha rifiutata subito
## (emettendo `target_lost` dentro `show_target`).
func _show(i: int, control: Control, rect: Rect2) -> bool:
	_shown_index = i
	_shown_control = control
	_shown_rect = rect
	_showing = true
	_lost_while_showing = false
	_overlay.show_target(control, rect, str(_list[i].get("text", "")), _keep)
	_showing = false
	if _lost_while_showing or not _running:
		_rejected[i] = true
		_forget_shown()
		return not _running
	_text_only_sent = false
	return true


func _forget_shown() -> void:
	_shown_index = -1
	_shown_control = null
	_shown_rect = Rect2()


func _on_tick() -> void:
	_rejected.clear()
	poll()


func _on_target_clicked() -> void:
	if not _running or _shown_index < 0:
		return
	var now := Time.get_ticks_msec()
	if now - _last_advance_msec < click_debounce_msec:
		return
	_last_advance_msec = now
	# Si avanza da quello mostrato: se era un ripiego si torna al successivo.
	_index = _shown_index + 1
	_forget_shown()
	_rejected.clear()
	_text_only_sent = false
	# La maschera segnala la pressione da `_input`, prima che la finestra scelga
	# il controllo sotto il mouse: spostare ora il ritaglio farebbe cadere la
	# pressione sulla maschera e il controllo non riceverebbe mai il click.
	# Si rivaluta a fine frame; il rilascio va comunque al controllo premuto.
	poll.call_deferred()


## La maschera ha perso il bersaglio: non è più mostrato nulla, si rivaluta.
## Se succede dentro `show_target` (rifiuto immediato) non si riprova subito:
## `_show` lo segna e quell'indice si salta fino al prossimo tick del Timer.
func _on_target_lost() -> void:
	if _showing:
		_lost_while_showing = true
		return
	_forget_shown()
	poll()


## La persona ha tolto l'evidenziazione con Esc: non la si rimostra da sola;
## il pannello lo dice e offre *Mostra evidenziazione*.
func _on_dismissed() -> void:
	if not _running:
		return
	var i := _shown_index if _shown_index >= 0 else _index
	var text := str(_list[i].get("text", "")) if i < _list.size() else ""
	stop()
	dismissed.emit(text)


func _finish() -> void:
	_running = false
	_timer.stop()
	_forget_shown()
	if _has_overlay():
		_overlay.clear()


## La maschera può essere liberata insieme alla finestra che la ospita.
func _has_overlay() -> bool:
	return _overlay != null and is_instance_valid(_overlay)


func _reset() -> void:
	_running = false
	_timer.stop()
	_index = 0
	_forget_shown()
	_rejected.clear()
	_text_only_sent = false
	_last_advance_msec = -1000000


func _resolve(h) -> Dictionary:
	if not h is Dictionary or _catalog == null:
		return {}
	var r = _catalog.resolve(str(h.get("target", "")), str(h.get("arg", "")))
	if not r is Dictionary or not is_instance_valid(r.get("control")):
		return {}
	return r
