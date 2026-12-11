@tool
extends EditorPlugin
## Radice di composizione: crea le parti, collega i segnali, gestisce consenso,
## chiave e Riprova. Non scrive scene, script né impostazioni del progetto:
## l'unico file scritto è l'avanzamento, tramite il motore.

# Voce di prova della maschera, senza chiave API (docs/manual-test.md).
const PROBE_MENU := "Tutor: prova maschera"
const DOCTOR_MENU := "Tutor: doctor"
const PROBE_TEXT_ADD := "Clicca + per aggiungere un nodo alla scena."
const PROBE_TEXT_SEARCH := "Scrivi qui il nome del nodo da creare, per esempio Sprite2D."
const PROBE_DIALOG_WAIT_FRAMES := 180
# Sviluppo: con GODOT_AI_TUTOR_DOCTOR=1 l'editor (anche --headless) esegue il
# doctor appena caricato, stampa il risultato ed esce.
const DOCTOR_ENV := "GODOT_AI_TUTOR_DOCTOR"
const DOCTOR_WAIT_FRAMES := 30
const MSG_NO_KEY := "Inserisci la tua API key in Impostazioni, poi premi di nuovo Crea tutorial."
const MSG_NO_CONSENT := "Non è stato inviato nulla: senza il tuo consenso il tutor non può generare tutorial."

var _overlay: TutorOverlay
var _catalog := TargetCatalog.new()
var _probe_step := 0

var _snapshot := ProjectSnapshot.new()
var _client: ClaudeClient
var _engine: TutorialEngine
var _runner: HighlightRunner
var _tutor_overlay: TutorOverlay
var _dock: TutorDock
var _settings_dialog: TutorSettingsDialog
var _consent_dialog: TutorConsentDialog
var _timer: Timer
var _last_intent := Callable()
var _pending_request := ""


func _enter_tree() -> void:
	add_tool_menu_item(PROBE_MENU, _start_probe)
	add_tool_menu_item(DOCTOR_MENU, _print_doctor)
	_build_tutor()
	if OS.get_environment(DOCTOR_ENV) == "1":
		_doctor_and_quit.call_deferred()
	else:
		_engine.resume.call_deferred()


func _exit_tree() -> void:
	remove_tool_menu_item(PROBE_MENU)
	remove_tool_menu_item(DOCTOR_MENU)
	_probe_step = 0
	if is_instance_valid(_overlay):
		_overlay.clear()
		_overlay.free()
	_overlay = null
	_free_tutor()


# --- Tutor: creazione e collegamenti ---


func _build_tutor() -> void:
	_client = ClaudeClient.new()
	add_child(_client)
	_engine = TutorialEngine.new()
	_engine.setup(TutorAI.new(_client), _snapshot)
	add_child(_engine)
	_dock = TutorDock.new()
	_runner = HighlightRunner.new()
	add_child(_runner)
	_ensure_tutor_overlay()
	_settings_dialog = TutorSettingsDialog.new()
	_consent_dialog = TutorConsentDialog.new()
	var base := EditorInterface.get_base_control()
	base.add_child(_settings_dialog)
	base.add_child(_consent_dialog)
	add_control_to_dock(DOCK_SLOT_RIGHT_BL, _dock)
	_dock.show_warnings(_version_ok(), _language_ok())

	_engine.busy_changed.connect(_dock.set_busy)
	_engine.outline_changed.connect(_on_outline_changed)
	_engine.step_ready.connect(_on_step_ready)
	_engine.step_closed.connect(_on_step_closed)
	_engine.finished.connect(_on_finished)
	_engine.feedback.connect(_dock.show_feedback)
	_engine.notice.connect(_dock.show_notice)
	_engine.error.connect(_dock.show_error)
	_engine.hint_ready.connect(_dock.show_hint)
	_engine.solution_ready.connect(_dock.show_solution)
	_runner.text_only.connect(_dock.show_text_only)

	_dock.create_requested.connect(_on_create_requested)
	_dock.verify_requested.connect(_do.bind(_engine.verify))
	_dock.observed_requested.connect(_do.bind(_engine.observed))
	_dock.skip_requested.connect(_do.bind(_engine.skip))
	_dock.hint_requested.connect(_do.bind(_engine.hint))
	_dock.solution_requested.connect(_do.bind(_engine.solution))
	_dock.different_requested.connect(_on_different_requested)
	_dock.retry_requested.connect(_on_retry_requested)
	_dock.settings_requested.connect(_open_settings)
	_dock.hide_highlight_requested.connect(_on_hide_highlight)
	_settings_dialog.saved.connect(_on_settings_saved)
	_consent_dialog.answered.connect(_on_consent_answered)
	main_screen_changed.connect(_on_main_screen_changed)

	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_on_tick)
	add_child(_timer)
	_timer.start()


func _free_tutor() -> void:
	if main_screen_changed.is_connected(_on_main_screen_changed):
		main_screen_changed.disconnect(_on_main_screen_changed)
	for n in [_timer, _runner]:
		if is_instance_valid(n):
			n.stop()
	if is_instance_valid(_tutor_overlay):
		_tutor_overlay.clear()
		_tutor_overlay.free()
	if is_instance_valid(_dock):
		remove_control_from_docks(_dock)
		_dock.free()
	for n in [_timer, _runner, _engine, _client, _settings_dialog, _consent_dialog]:
		if is_instance_valid(n):
			n.free()
	_timer = null
	_runner = null
	_engine = null
	_client = null
	_settings_dialog = null
	_consent_dialog = null
	_tutor_overlay = null
	_dock = null
	_last_intent = Callable()


## La maschera viene liberata con la finestra che la contiene se quella
## finestra viene distrutta: in quel caso se ne crea un'altra per il runner.
func _ensure_tutor_overlay() -> void:
	if is_instance_valid(_tutor_overlay) or not is_instance_valid(_runner):
		return
	_tutor_overlay = TutorOverlay.new()
	_tutor_overlay.tree_exited.connect(_ensure_tutor_overlay, CONNECT_DEFERRED)
	var keep: Array[Control] = [_dock]
	_runner.setup(_catalog, _tutor_overlay, keep)


static func _version_ok() -> bool:
	var v := Engine.get_version_info()
	return v.major == 4 and v.minor == 5


static func _language_ok() -> bool:
	var lang := str(EditorInterface.get_editor_settings().get_setting("interface/editor/editor_language"))
	return lang.begins_with("en")


# --- Flussi ---


## Esegue un'intenzione della persona e la ricorda per Riprova.
func _do(intent: Callable) -> void:
	_last_intent = intent
	intent.call()


func _on_create_requested(text: String) -> void:
	if TutorSettings.api_key().strip_edges() == "":
		_dock.show_notice(MSG_NO_KEY)
		_open_settings()
		return
	if not TutorSettings.consent():
		_pending_request = text
		_consent_dialog.popup_centered()
		return
	_start(text)


func _on_consent_answered(accepted: bool) -> void:
	var text := _pending_request
	_pending_request = ""
	if not accepted:
		_dock.show_notice(MSG_NO_CONSENT)
		return
	TutorSettings.set_consent(true)
	if text != "":
		_start(text)


func _start(text: String) -> void:
	_runner.stop()
	_do(_engine.start.bind(text))


func _on_different_requested(description: String) -> void:
	_do(_engine.did_differently.bind(description))


## Ripete l'ultima intenzione fallita; se manca il dettaglio del passo
## corrente, lo richiede (il motore lo fa con verify()).
func _on_retry_requested() -> void:
	var state := _engine.state
	if state != null and not state.is_finished():
		var detail: Variant = state.current_step().get("detail", {})
		if not (detail is Dictionary and not detail.is_empty()):
			_engine.verify()
			return
	if _last_intent.is_valid():
		_last_intent.call()


func _open_settings() -> void:
	_settings_dialog.open_with({"api_key": TutorSettings.api_key(), "model": TutorSettings.model(),
		"level": TutorSettings.level()})


func _on_settings_saved(values: Dictionary) -> void:
	TutorSettings.set_api_key(values.api_key)
	TutorSettings.set_model(values.model)
	TutorSettings.set_level(values.level)


func _on_hide_highlight() -> void:
	_runner.stop()
	_dock.show_text_only()


func _on_outline_changed(state: TutorialState) -> void:
	if state == null:
		_runner.stop()
	_dock.show_outline(state)


func _on_step_ready(step: Dictionary) -> void:
	_dock.show_step(step)
	var highlights: Variant = step.get("detail", {}).get("highlights", [])
	_ensure_tutor_overlay()
	_runner.run(highlights if highlights is Array else [])


## Il passo chiuso non deve restare con i suoi pulsanti: la scaletta si
## aggiorna e, finché il passo nuovo non arriva, il pannello lo dice.
func _on_step_closed(_status: String) -> void:
	_runner.stop()
	_dock.show_outline(_engine.state)


func _on_finished() -> void:
	_runner.stop()
	_dock.show_finished()


func _on_main_screen_changed(screen_name: String) -> void:
	_snapshot.main_screen = screen_name


func _on_tick() -> void:
	if EditorInterface.is_playing_scene():
		_snapshot.mark_game_running()
	_engine.tick()


# --- Strumenti di sviluppo: doctor e voce di prova della maschera ---


func _print_doctor() -> void:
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


func _doctor_and_quit() -> void:
	for i in DOCTOR_WAIT_FRAMES:
		await get_tree().process_frame
	_print_doctor()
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
		push_warning("Tutor: pulsante + del pannello Scene non trovato.")
		return
	_probe_step = 1
	_get_overlay().show_target(add.control, add.rect, PROBE_TEXT_ADD, [])


func _on_probe_target_clicked() -> void:
	# Le righe [tutor-probe] nell'Output servono alla verifica manuale.
	if _probe_step == 3:
		print("[tutor-probe] click rilevato sul campo di ricerca")
	if _probe_step != 1:
		return
	print("[tutor-probe] click rilevato sul pulsante +")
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
		push_warning("Tutor: campo di ricerca della finestra Create New Node non trovato.")
		_probe_step = 0
		return
	# Un frame in più perché la finestra abbia dimensioni e layout definitivi.
	await get_tree().process_frame
	if _probe_step != 2 or not is_instance_valid(field.control):
		_probe_step = 0
		return
	_probe_step = 3
	_get_overlay().show_target(field.control, field.rect, PROBE_TEXT_SEARCH, [])


func _on_probe_target_lost() -> void:
	if _probe_step != 0:
		print("[tutor-probe] bersaglio perso")
	_probe_step = 0


func _on_probe_dismissed() -> void:
	print("[tutor-probe] evidenziazione tolta con Esc")
	_probe_step = 0
