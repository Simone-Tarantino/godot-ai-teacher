@tool
extends EditorPlugin
## Radice di composizione: crea le parti e collega i segnali. Le decisioni su
## consenso, API key e *Riprova* stanno in TutorFlow. Non scrive scene, script
## né impostazioni del progetto: nel progetto scrive solo l'avanzamento, tramite
## il motore; le preferenze vanno nelle impostazioni dell'editor (TutorSettings),
## le risposte di Claude nella cache dell'editor, fuori dal progetto (ResponseCache).

const SUPPORTED_VERSION := "4.5"
const MAIN_SCREEN_IDS := {"main_screen.2d": "2D", "main_screen.3d": "3D", "main_screen.script": "Script"}

var _catalog := TargetCatalog.new()
var _snapshot := ProjectSnapshot.new()
var _dev_tools: TutorDevTools
var _client: ClaudeClient
var _cache: ResponseCache
var _engine: TutorialEngine
var _flow: TutorFlow
var _runner: HighlightRunner
var _tutor_overlay: TutorOverlay
var _dock: TutorDock
var _settings_dialog: TutorSettingsDialog
var _consent_dialog: TutorConsentDialog
var _timer: Timer
var _highlights: Array = []
var _explore: ExploreMode
# Evidenziazioni fermate da "Cos'è questo?": si riprendono quando si spegne.
var _paused := false


func _enter_tree() -> void:
	_dev_tools = TutorDevTools.new()
	add_child(_dev_tools)
	_dev_tools.setup(self, _catalog)
	_build_tutor()
	if TutorDevTools.doctor_requested():
		_dev_tools.doctor_and_quit.call_deferred()
	else:
		_seed_main_screen.call_deferred()
		_flow.resume.call_deferred()


func _exit_tree() -> void:
	if is_instance_valid(_dev_tools):
		_dev_tools.teardown()
		_dev_tools.free()
	_dev_tools = null
	_free_tutor()


func _build_tutor() -> void:
	_cache = ResponseCache.new(ResponseCache.editor_path())
	_client = ClaudeClient.new()
	_client.cache = _cache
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
	_flow = TutorFlow.new()
	_flow.setup(_engine, _dock, _read_settings, func(v: bool) -> void: TutorSettings.set_consent(v),
		func() -> void: _consent_dialog.popup_centered(), _open_settings, _load_saved)
	_explore = ExploreMode.new()
	add_child(_explore)
	var keep: Array[Control] = [_dock]
	_explore.setup(_catalog, TutorAI.new(_client), _tutor_overlay, keep, _flow.ask, _pause_highlights,
		_resume_highlights)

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
	_runner.dismissed.connect(_on_highlight_dismissed)

	_dock.create_requested.connect(_flow.create)
	_dock.verify_requested.connect(_flow.request.bind(_engine.verify))
	_dock.observed_requested.connect(_flow.request.bind(_engine.observed))
	_dock.skip_requested.connect(_flow.request.bind(_engine.skip))
	_dock.hint_requested.connect(_flow.request.bind(_engine.hint))
	_dock.solution_requested.connect(_flow.request.bind(_engine.solution))
	_dock.different_requested.connect(func(d: String) -> void: _flow.request(_engine.did_differently.bind(d)))
	_dock.retry_requested.connect(_flow.retry)
	_dock.settings_requested.connect(_open_settings)
	_dock.hide_highlight_requested.connect(_on_hide_highlight)
	_dock.show_highlight_requested.connect(_on_show_highlight)
	_dock.explore_toggled.connect(_set_explore)
	_dock.visibility_changed.connect(func() -> void: _set_explore(_explore_on() and _dock.is_visible_in_tree()))
	_explore.deactivated.connect(_dock.set_explore.bind(false))
	_flow.starting.connect(_runner.stop)
	_flow.start_failed.connect(_on_start_failed)
	_settings_dialog.saved.connect(_on_settings_saved)
	_settings_dialog.canceled.connect(_flow.settings_canceled)
	_settings_dialog.clear_cache_requested.connect(func() -> void: _cache.clear(); _settings_dialog.set_cache_count(0))
	_consent_dialog.answered.connect(_flow.consent_answered)
	main_screen_changed.connect(_on_main_screen_changed)

	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_on_tick)
	add_child(_timer)
	_timer.start()


func _free_tutor() -> void:
	if main_screen_changed.is_connected(_on_main_screen_changed):
		main_screen_changed.disconnect(_on_main_screen_changed)
	if is_instance_valid(_explore):
		_explore.free()  # Spegne la modalità e libera l'intercettatore.
	_explore = null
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
	_flow = null
	if _cache != null:
		_cache.flush()
	_cache = null


## La maschera viene liberata con la finestra che la contiene se quella
## finestra viene distrutta: in quel caso se ne crea un'altra per il runner.
func _ensure_tutor_overlay() -> void:
	if is_instance_valid(_tutor_overlay) or not is_instance_valid(_runner):
		return
	_tutor_overlay = TutorOverlay.new()
	_tutor_overlay.tree_exited.connect(_ensure_tutor_overlay, CONNECT_DEFERRED)
	var keep: Array[Control] = [_dock]
	_runner.setup(_catalog, _tutor_overlay, keep)
	if is_instance_valid(_explore):
		_explore.set_overlay(_tutor_overlay)


static func _version_ok() -> bool:
	var v := Engine.get_version_info()
	return "%d.%d" % [v.major, v.minor] == SUPPORTED_VERSION


## La lingua in cui l'editor gira davvero (la stessa che stampa il doctor).
static func _language_ok() -> bool:
	return TranslationServer.get_tool_locale().begins_with("en")


static func _read_settings() -> Dictionary:
	return {"api_key": TutorSettings.api_key(), "consent": TutorSettings.consent()}


static func _load_saved() -> TutorialState:
	return ProgressStore.load_state(ProgressStore.DEFAULT_PATH).state


func _open_settings() -> void:
	_settings_dialog.open_with({"api_key": TutorSettings.api_key(), "model": TutorSettings.model(),
		"level": TutorSettings.level(), "consent": TutorSettings.consent(), "cache_size": _cache.size()})


func _on_settings_saved(values: Dictionary) -> void:
	TutorSettings.set_api_key(values.api_key)
	TutorSettings.set_model(values.model)
	TutorSettings.set_level(values.level)
	TutorSettings.set_consent(values.consent)
	_flow.settings_saved()


func _on_hide_highlight() -> void:
	_paused = false  # Nascosta dalla persona: resta nascosta anche dopo "Cos'è questo?".
	_runner.stop()
	_dock.show_highlight_hidden()


## Esc sulla maschera: come "Nascondi evidenziazione", con il testo di quella tolta.
func _on_highlight_dismissed(text: String) -> void:
	_paused = false
	_dock.show_highlight_hidden(text)


func _on_show_highlight() -> void:
	_ensure_tutor_overlay()
	if _explore_on():
		_paused = not _highlights.is_empty()
		return
	_runner.run(_highlights)


## Il pannello nascosto (altra scheda, chiuso) spegne "Cos'è questo?": il suo
## interruttore non sarebbe più raggiungibile.
func _set_explore(on: bool) -> void:
	if is_instance_valid(_explore):
		_explore.active = on


func _explore_on() -> bool:
	return is_instance_valid(_explore) and _explore.active


func _pause_highlights() -> void:
	_paused = _runner.is_polling()
	_runner.stop()


func _resume_highlights() -> void:
	if _paused:
		_paused = false
		_on_show_highlight()


## *Crea tutorial* è fallito prima della scaletta: il tutorial di prima resta,
## e con lui le sue evidenziazioni, fermate quando la richiesta è partita.
func _on_start_failed() -> void:
	if not _highlights.is_empty() and not _runner.is_polling():
		_on_show_highlight()


func _on_outline_changed(state: TutorialState) -> void:
	if state == null:
		_highlights = []
		_runner.stop()
	_dock.show_outline(state)


func _on_step_ready(step: Dictionary) -> void:
	_dock.show_step(step)
	var highlights: Variant = step.get("detail", {}).get("highlights", [])
	_highlights = (highlights as Array).duplicate(true) if highlights is Array else []
	_on_show_highlight()


## Il passo chiuso non deve restare con i suoi pulsanti: la scaletta si
## aggiorna e, finché il passo nuovo non arriva, il pannello lo dice.
func _on_step_closed(_status: String) -> void:
	_highlights = []
	_runner.stop()
	_dock.show_outline(_engine.state)


func _on_finished() -> void:
	_highlights = []
	_runner.stop()
	_dock.show_finished()


## Godot 4.5 non espone la schermata principale corrente: la si ricava dal
## pulsante premuto nella barra delle schermate (2D, 3D, Script).
func _seed_main_screen() -> void:
	for id in MAIN_SCREEN_IDS:
		var hit := _catalog.resolve(id, "")
		if not hit.is_empty() and hit.control is BaseButton and (hit.control as BaseButton).button_pressed:
			_snapshot.main_screen = MAIN_SCREEN_IDS[id]
			return


func _on_main_screen_changed(screen_name: String) -> void:
	_snapshot.main_screen = screen_name


func _on_tick() -> void:
	_snapshot.observe_game()
	_flow.tick()
