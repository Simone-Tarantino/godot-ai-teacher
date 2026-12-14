@tool
class_name TutorDockTitle
extends RefCounted
## Il nome del pannello per l'editor. Godot 4.5 lo registra quando il pannello viene aggiunto e
## lo riusa per il menu *Editor → Editor Docks* e ogni volta che ridisegna la scheda: cambiare
## `name` non basta. L'unico modo pubblico di aggiornarlo è togliere e riaggiungere il pannello:
## qui lo si fa nello stesso riquadro, nella stessa posizione e con la stessa scheda in vista. Il
## nodo è sempre lo stesso, quindi contenuti e collegamenti restano.
##
## Da Godot 4.6 l'editor avvolge il pannello in un EditorDock, che ha un titolo modificabile:
## lì basta cambiare quello, e vale anche per un pannello staccato o chiuso.
##
## In Godot 4.5 un pannello staccato in una finestra, o chiuso, non si tocca (riaggiungerlo lo riaggancerebbe o
## lo riaprirebbe): resta da aggiornare, e `update` ci riesce quando torna in un riquadro.

## I riquadri dell'editor, nell'ordine di EditorPlugin.DockSlot (verificati in Godot 4.5.1).
const SLOTS := ["DockSlotLeftUL", "DockSlotLeftBL", "DockSlotLeftUR", "DockSlotLeftBR",
	"DockSlotRightUL", "DockSlotRightBL", "DockSlotRightUR", "DockSlotRightBR"]

## true mentre il pannello esce e rientra: i suoi cambi di visibilità non vengono dalla persona.
var moving := false
var _plugin
var _dock: Control
var _registered := ""


## `plugin`: EditorPlugin, o un finto con add_control_to_dock e remove_control_from_docks.
func add(plugin, dock: Control, slot: int) -> void:
	_plugin = plugin
	_dock = dock
	_registered = dock.name
	_plugin.add_control_to_dock(slot, _dock)


## Registra il nome attuale del pannello, se è cambiato. true se l'ha fatto ora.
func update() -> bool:
	if not is_instance_valid(_dock) or _registered == str(_dock.name):
		return false
	var parent := _dock.get_parent()
	if parent != null and parent.is_class("EditorDock"):
		_registered = _dock.name
		parent.set("title", _registered)
		return true
	var tabs := parent as TabContainer
	var slot := SLOTS.find(str(tabs.name)) if tabs != null else -1
	if slot < 0:
		return false
	var index := _dock.get_index()
	var shown := tabs.get_current_tab_control()
	moving = true
	_plugin.remove_control_from_docks(_dock)
	_registered = _dock.name
	_plugin.add_control_to_dock(slot, _dock)
	if _dock.get_parent() == tabs:
		tabs.move_child(_dock, index)
		if is_instance_valid(shown) and shown.get_parent() == tabs:
			tabs.current_tab = tabs.get_tab_idx_from_control(shown)
	moving = false
	return true
