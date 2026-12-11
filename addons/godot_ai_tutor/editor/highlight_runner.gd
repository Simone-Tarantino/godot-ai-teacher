@tool
class_name HighlightRunner
extends Node
## Mostra in sequenza le evidenziazioni di un passo sulla maschera.
##
## Si mostra l'evidenziazione corrente; un click sul bersaglio passa alla
## successiva. Se il bersaglio corrente non si trova (per esempio la persona
## ha chiuso una finestra) si mostra la prima evidenziazione precedente che si
## trova; se non se ne trova nessuna si toglie la maschera e si emette
## `text_only`. Finite le evidenziazioni la maschera resta spenta: il passo lo
## chiude il motore.

## L'evidenziazione corrente non si può mostrare: solo il testo.
signal text_only(text: String)

const POLL_SECONDS := 0.3

var _catalog = null
var _overlay = null
var _keep: Array[Control] = []
var _list: Array = []
var _index := 0
var _running := false
var _shown_index := -1
var _shown_control: Control = null
var _text_only_sent := false
var _timer := Timer.new()


func _init() -> void:
	_timer.wait_time = POLL_SECONDS
	_timer.one_shot = false
	_timer.autostart = false
	_timer.timeout.connect(poll)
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


## Riparte da capo con `highlights` (ognuno `{"target", "arg", "text"}`).
func run(highlights: Array) -> void:
	_reset()
	_list = highlights.duplicate()
	if _list.is_empty():
		_overlay.clear()
		return
	_running = true
	_timer.start()
	poll()


func stop() -> void:
	var was_running := _running or not _list.is_empty()
	_reset()
	_list = []
	if was_running and _overlay != null:
		_overlay.clear()


## Vero se il Timer interno è attivo (c'è qualcosa da evidenziare).
func is_polling() -> bool:
	return not _timer.is_stopped()


## Rivaluta che cosa mostrare. Chiamato dal Timer, da `target_lost` e dai test.
func poll() -> void:
	if not _running:
		return
	if _index >= _list.size():
		_finish()
		return
	for i in range(_index, -1, -1):
		var found: Dictionary = _resolve(_list[i])
		if found.is_empty():
			continue
		var control: Control = found.control
		if i != _shown_index or control != _shown_control:
			_shown_index = i
			_shown_control = control
			_text_only_sent = false
			_overlay.show_target(control, found.get("rect", Rect2()), str(_list[i].get("text", "")), _keep)
		return
	if _shown_index != -1 or not _text_only_sent:
		_shown_index = -1
		_shown_control = null
		_text_only_sent = true
		_overlay.clear()
		text_only.emit(str(_list[_index].get("text", "")))


func _on_target_clicked() -> void:
	if not _running:
		return
	# Si avanza da quello mostrato: se era un ripiego si torna al successivo.
	_index = (_shown_index if _shown_index >= 0 else _index) + 1
	_shown_index = -1
	_shown_control = null
	_text_only_sent = false
	poll()


## La maschera ha perso il bersaglio: non è più mostrato nulla, si rivaluta.
func _on_target_lost() -> void:
	_shown_index = -1
	_shown_control = null
	poll()


## La persona ha tolto l'evidenziazione con Esc: non la si rimostra, resta
## solo il testo dell'evidenziazione corrente.
func _on_dismissed() -> void:
	if not _running:
		return
	var i := _shown_index if _shown_index >= 0 else _index
	var text := str(_list[i].get("text", "")) if i < _list.size() else ""
	stop()
	text_only.emit(text)


func _finish() -> void:
	_running = false
	_timer.stop()
	_shown_index = -1
	_shown_control = null
	_overlay.clear()


func _reset() -> void:
	_running = false
	_timer.stop()
	_index = 0
	_shown_index = -1
	_shown_control = null
	_text_only_sent = false


func _resolve(h) -> Dictionary:
	if not h is Dictionary or _catalog == null:
		return {}
	var r = _catalog.resolve(str(h.get("target", "")), str(h.get("arg", "")))
	if not r is Dictionary or not is_instance_valid(r.get("control")):
		return {}
	return r
