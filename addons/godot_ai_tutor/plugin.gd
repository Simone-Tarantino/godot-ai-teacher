@tool
extends EditorPlugin

# Voce temporanea per la verifica manuale della maschera (docs/manual-test.md).
const PROBE_MENU := "Tutor: prova maschera"
const PROBE_TEXT_ADD := "Clicca + per aggiungere un nodo alla scena."
const PROBE_TEXT_SEARCH := "Scrivi qui il nome del nodo da creare, per esempio Sprite2D."
const PROBE_DIALOG_WAIT_FRAMES := 180

var _overlay: TutorOverlay
var _probe_step := 0


func _enter_tree() -> void:
	add_tool_menu_item(PROBE_MENU, _start_probe)


func _exit_tree() -> void:
	remove_tool_menu_item(PROBE_MENU)
	_probe_step = 0
	if is_instance_valid(_overlay):
		_overlay.clear()
		_overlay.free()
	_overlay = null


func _get_overlay() -> TutorOverlay:
	# La maschera viene liberata insieme alla finestra che la contiene se quella
	# finestra viene distrutta: in quel caso se ne crea una nuova.
	if not is_instance_valid(_overlay):
		_overlay = TutorOverlay.new()
		_overlay.target_clicked.connect(_on_probe_target_clicked)
		_overlay.target_lost.connect(_on_probe_target_lost)
	return _overlay


func _start_probe() -> void:
	var add := _find_add_node_button(_find_scene_dock())
	if add == null:
		push_warning("Tutor: pulsante + del pannello Scene non trovato.")
		return
	_probe_step = 1
	_get_overlay().show_target(add, Rect2(), PROBE_TEXT_ADD, [])


func _on_probe_target_clicked() -> void:
	if _probe_step != 1:
		return
	_probe_step = 2
	_overlay.clear()
	var dialog := _find_create_dialog(_find_scene_dock())
	if dialog == null:
		push_warning("Tutor: finestra Create New Node non trovata.")
		_probe_step = 0
		return
	for i in PROBE_DIALOG_WAIT_FRAMES:
		if dialog.visible or _probe_step != 2:
			break
		await get_tree().process_frame
	if _probe_step != 2 or not is_instance_valid(dialog) or not dialog.visible:
		_probe_step = 0
		return
	# Un frame in più perché la finestra abbia dimensioni e layout definitivi.
	await get_tree().process_frame
	var field := _find_search_field(dialog)
	if field == null:
		push_warning("Tutor: campo di ricerca della finestra Create New Node non trovato.")
		_probe_step = 0
		return
	_probe_step = 3
	_get_overlay().show_target(field, Rect2(), PROBE_TEXT_SEARCH, [])


func _on_probe_target_lost() -> void:
	_probe_step = 0


static func _find_scene_dock() -> Node:
	var docks := EditorInterface.get_base_control().find_children("*", "SceneTreeDock", true, false)
	return docks[0] if docks.size() == 1 else null


## Il pulsante "+" del pannello Scene: l'unico pulsante visibile con l'icona
## "Add" nelle barre in cima al pannello (non dipende dalla lingua).
static func _find_add_node_button(dock: Node) -> Button:
	if dock == null:
		return null
	var icon := (dock as Control).get_theme_icon("Add", "EditorIcons")
	var found: Array[Button] = []
	for bar in dock.get_children():
		if not bar is HBoxContainer:
			continue
		for b in bar.get_children():
			if b is Button and (b as Button).icon == icon and (b as Button).is_visible_in_tree():
				found.append(b)
	return found[0] if found.size() == 1 else null


## La finestra Create New Node del pannello Scene (figlia diretta del pannello;
## quella dentro ScriptCreateDialog è un'altra).
static func _find_create_dialog(dock: Node) -> Window:
	if dock == null:
		return null
	for c in dock.get_children(true):
		if c.is_class("CreateDialog"):
			return c
	return null


## Il campo di ricerca: l'unico LineEdit che sta direttamente nella finestra
## (gli altri sono nei popup di modifica degli alberi).
static func _find_search_field(dialog: Window) -> LineEdit:
	var found: Array[LineEdit] = []
	for le in dialog.find_children("*", "LineEdit", true, false):
		if (le as LineEdit).get_window() == dialog:
			found.append(le)
	return found[0] if found.size() == 1 else null
