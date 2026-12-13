@tool
class_name TutorEscWatcher
extends Node
## `Esc` su un riferimento di «Chiedi al tutor», da qualunque finestra
## dell'editor: dopo il clic sul link il focus è nella chat, mentre la maschera
## (TutorOverlay) sente solo i tasti della finestra dell'elemento.
##
## Finché `takes` è vero mette un orecchio (un nodo senza aspetto) in ogni
## finestra aperta: un evento di tastiera arriva solo alla finestra con il focus,
## e il primo che prende `Esc` lo consuma, quindi non chiude altro (né il passo
## sotto, né una finestra di dialogo, né il testo della chat). Senza riferimento
## non c'è nessun orecchio e `Esc` passa intatto. I menu aperti restano fuori:
## lì `Esc` chiude il menu, come sempre.

signal escape_pressed()

## Meta di una finestra che tiene `Esc` per sé (la scelta di una parte dell'immagine).
const SKIP_META := "tutor_own_escape"
const HOLD_META := "tutor_escape_hold"

## () -> bool: un riferimento è mostrato adesso (TutorHighlights.link_shown).
var takes := Callable()

var _ears: Array[Ear] = []


class Ear extends Node:
	var watcher: TutorEscWatcher
	var dialog: AcceptDialog = null

	func _input(event: InputEvent) -> void:
		var key := event as InputEventKey
		if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE \
				and is_instance_valid(watcher) and watcher.is_taking():
			get_viewport().set_input_as_handled()
			watcher.escape_pressed.emit()

	func _exit_tree() -> void:
		if dialog != null:
			TutorEscWatcher.release(dialog)
			dialog = null


func is_taking() -> bool:
	return takes.is_valid() and bool(takes.call())


func _process(_delta: float) -> void:
	sync()


func _exit_tree() -> void:
	_drop_all()


## Un orecchio in ogni finestra aperta se c'è un riferimento, nessuno altrimenti.
func sync() -> void:
	if not is_taking():
		_drop_all()
		return
	var heard := {}
	for i in range(_ears.size() - 1, -1, -1):
		if not is_instance_valid(_ears[i]) or not _ears[i].is_inside_tree():
			_drop(_ears[i])  # La sua finestra è uscita dall'albero: al rientro ne riceve uno nuovo.
			_ears.remove_at(i)
			continue
		heard[_ears[i].get_parent()] = true
	for win in _open_windows():
		if not heard.has(win):
			_listen(win)


func _listen(win: Window) -> void:
	var ear := Ear.new()
	ear.name = "TutorEscEar"
	ear.watcher = self
	if win is AcceptDialog:
		ear.dialog = win
		hold(win)
	# Ultimo tra i figli: `_input` arriva prima a lui che alla finestra.
	win.add_child(ear, false, Node.INTERNAL_MODE_BACK)
	_ears.append(ear)


func _drop_all() -> void:
	for ear in _ears:
		_drop(ear)
	_ears.clear()


## `ear` non è tipizzato: può essere già stato liberato con la sua finestra.
static func _drop(ear) -> void:
	if not is_instance_valid(ear):
		return
	if ear.get_parent() != null:
		ear.get_parent().remove_child(ear)
	ear.queue_free()


## Le finestre visibili: la principale, quelle del sistema e quelle incorporate (Single
## Window Mode). Senza percorrere l'albero dell'editor, che ha migliaia di nodi.
func _open_windows() -> Array[Window]:
	var out: Array[Window] = []
	if not is_inside_tree():
		return out
	var found: Array = [get_tree().root]
	for id in DisplayServer.get_window_list():
		found.append(instance_from_id(DisplayServer.window_get_attached_instance_id(id)))
	var i := 0
	while i < found.size():
		var win := found[i] as Window
		i += 1
		if win == null or out.has(win) or not win.visible or not win.is_inside_tree():
			continue
		found.append_array(win.get_embedded_subwindows())
		if not win is Popup and not win.has_meta(SKIP_META):
			out.append(win)
	return out


## AcceptDialog si chiude con `Esc` prima che l'evento arrivi a qualunque `_input`:
## finché qualcuno lo tiene (la maschera, un orecchio, anche entrambi) la chiusura è
## sospesa; l'ultimo che lascia rimette il valore di prima.
static func hold(dialog: AcceptDialog) -> void:
	var h: Dictionary = dialog.get_meta(HOLD_META, {"count": 0, "before": dialog.dialog_close_on_escape})
	h.count += 1
	dialog.set_meta(HOLD_META, h)
	dialog.dialog_close_on_escape = false


static func release(dialog: AcceptDialog) -> void:
	var h: Dictionary = dialog.get_meta(HOLD_META, {})
	if h.is_empty():
		return
	h.count -= 1
	if h.count <= 0:
		dialog.dialog_close_on_escape = h.before
		dialog.remove_meta(HOLD_META)
