@tool
class_name TutorDevTools
extends Node
## Strumenti di sviluppo, senza chiave API: voci *Tutor: prova maschera* e
## *Tutor: doctor* nel menu Project → Tools (docs/manual-test.md) e, con
## GODOT_AI_TEACHER_DOCTOR=1, doctor stampato all'avvio dell'editor (anche
## --headless) seguito dall'uscita.

const PROBE_MENU := "Tutor: prova maschera"
const DOCTOR_MENU := "Tutor: doctor"
const PROBE_TEXT_ADD := "Clicca + per aggiungere un nodo alla scena."
const PROBE_TEXT_SEARCH := "Scrivi qui il nome del nodo da creare, per esempio Sprite2D."
const PROBE_DIALOG_WAIT_FRAMES := 180
const DOCTOR_ENV := "GODOT_AI_TEACHER_DOCTOR"
const DOCTOR_WAIT_FRAMES := 30

var _plugin: EditorPlugin
var _catalog: TargetCatalog
var _overlay: TutorOverlay
var _probe_step := 0
## Le voci di menu aggiunte, come si chiamavano: si tolgono per nome.
var _menus: Array[String] = []


static func doctor_requested() -> bool:
	return OS.get_environment(DOCTOR_ENV) == "1"


func setup(plugin: EditorPlugin, catalog: TargetCatalog) -> void:
	_plugin = plugin
	_catalog = catalog
	_add_menus()


## Toglie le voci di menu e la maschera di prova; poi il nodo si può liberare.
func teardown() -> void:
	_remove_menus()
	_plugin = null
	_probe_step = 0
	if is_instance_valid(_overlay):
		_overlay.clear()
		_overlay.free()
	_overlay = null


## Le voci di menu nella lingua in uso.
func retranslate() -> void:
	_remove_menus()
	_add_menus()


func _add_menus() -> void:
	if _plugin == null:
		return
	_menus = [TutorLang.t(PROBE_MENU), TutorLang.t(DOCTOR_MENU)]
	_plugin.add_tool_menu_item(_menus[0], _start_probe)
	_plugin.add_tool_menu_item(_menus[1], print_doctor)


func _remove_menus() -> void:
	if _plugin != null:
		for m in _menus:
			_plugin.remove_tool_menu_item(m)
	_menus = []


func print_doctor() -> void:
	print("[doctor] editor language: %s" % TranslationServer.get_tool_locale())
	for r in _catalog.doctor():
		var notes := PackedStringArray()
		if r.arg != "":
			notes.append("arg " + r.arg)
		if r.in_dialog:
			notes.append("in dialog")
		if r.text_dependent:
			notes.append("text-dependent")
		print("[doctor] %s: %s%s" % [r.id, "found" if r.found else "missing",
			" (%s)" % ", ".join(notes) if not notes.is_empty() else ""])


func doctor_and_quit() -> void:
	for i in DOCTOR_WAIT_FRAMES:
		await get_tree().process_frame
	print_doctor()
	get_tree().quit()


func _get_overlay() -> TutorOverlay:
	# La maschera viene liberata insieme alla finestra che la contiene se quella
	# finestra viene distrutta: in quel caso se ne crea una nuova.
	if not is_instance_valid(_overlay):
		_overlay = TutorOverlay.new()
		_overlay.target_clicked.connect(_on_probe_target_clicked)
		_overlay.target_lost.connect(_on_probe_target_lost)
		_overlay.dismissed.connect(_on_probe_dismissed)
	return _overlay


func _start_probe() -> void:
	var add := _catalog.resolve("scene_dock.add_node_button", "")
	if add.is_empty():
		push_warning(TutorLang.t("Tutor: pulsante + del pannello Scene non trovato."))
		return
	_probe_step = 1
	_get_overlay().show_target(add.control, add.rect, TutorLang.t(PROBE_TEXT_ADD), [])


func _on_probe_target_clicked() -> void:
	# Le righe [tutor-probe] nell'Output servono alla verifica manuale.
	if _probe_step == 3:
		print("[tutor-probe] " + TutorLang.t("click rilevato sul campo di ricerca"))
	if _probe_step != 1:
		return
	print("[tutor-probe] " + TutorLang.t("click rilevato sul pulsante +"))
	_probe_step = 2
	_overlay.clear()
	var field := {}
	for i in PROBE_DIALOG_WAIT_FRAMES:
		if _probe_step != 2:
			return
		field = _catalog.resolve("create_dialog.search", "")
		if not field.is_empty():
			break
		await get_tree().process_frame
	if _probe_step != 2 or field.is_empty():
		push_warning(TutorLang.t("Tutor: campo di ricerca della finestra Create New Node non trovato."))
		_probe_step = 0
		return
	# Un frame in più perché la finestra abbia dimensioni e layout definitivi.
	await get_tree().process_frame
	if _probe_step != 2 or not is_instance_valid(field.control):
		_probe_step = 0
		return
	_probe_step = 3
	_get_overlay().show_target(field.control, field.rect, TutorLang.t(PROBE_TEXT_SEARCH), [])


func _on_probe_target_lost() -> void:
	if _probe_step != 0:
		print("[tutor-probe] " + TutorLang.t("bersaglio perso"))
	_probe_step = 0


func _on_probe_dismissed() -> void:
	print("[tutor-probe] " + TutorLang.t("evidenziazione tolta con Esc"))
	_probe_step = 0
