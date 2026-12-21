@tool
extends EditorPlugin
## Radice di composizione: crea le parti e collega i segnali. Le decisioni su
## consenso, API key e *Riprova* stanno in TutorFlow. I documenti esportati vanno dove
## sceglie la persona (TutorExporter). Non scrive scene né script: nel progetto scrive l'avanzamento, tramite il motore, le chat di
## «Chiedi al tutor» in `.godot_ai_teacher/chats/` (ChatStore, mai immagini), e la riga
## dell'autoload TutorGameProbe in project.godot (aggiunta se manca, tolta
## quando il plugin viene disattivato: serve a catturare il gioco per gli
## allegati di «Chiedi al tutor»). Le preferenze vanno nelle impostazioni
## dell'editor (TutorSettings), le risposte del modello nella cache
## dell'editor, fuori dal progetto (ResponseCache), come i concetti imparati (LearnerMemory). Gli allegati restano in memoria.

## Le versioni di Godot su cui il plugin è stato provato (docs/guide.md, «Godot versions»).
const SUPPORTED_VERSIONS := ["4.5", "4.6", "4.7", "4.8"]
const MAIN_SCREENS := ["2D", "3D", "Script"]

var _catalog := TargetCatalog.new()
var _snapshot := ProjectSnapshot.new()
var _dev_tools: TutorDevTools
var _client: ClaudeClient
var _cache: ResponseCache
## I concetti imparati, di tutti i progetti (fuori da ognuno).
var _memory: LearnerMemory
var _engine: TutorialEngine
var _flow: TutorFlow
var _runner: HighlightRunner
var _tutor_overlay: TutorOverlay
var _dock: TutorDock
var _dock_title: TutorDockTitle
## «Chiedi al tutor», in una finestra propria non bloccante (figlia del controllo base dell'editor).
var _ask_window: TutorAskWindow
var _settings_dialog: TutorSettingsDialog
var _consent_dialog: TutorConsentDialog
var _timer: Timer
var _highlights: TutorHighlights
## `Esc` su un riferimento di «Chiedi al tutor» da qualunque finestra.
var _esc_watcher: TutorEscWatcher
var _explore: ExploreMode
var _question: TutorQuestion
var _capture: TutorCapture
## «Parte dell'editor…» / «Parte del gioco…»: la scelta della parte da allegare.
var _crop_window: TutorCropWindow
var _debugger: TutorDebugger
var _file_dialog: EditorFileDialog
## «Esporta»: la finestra di salvataggio e chi scrive il documento.
var _export_dialog: EditorFileDialog
var _exporter: TutorExporter


func _enter_tree() -> void:
	TutorLang.use(TutorSettings.language())  # Prima di creare qualunque vista.
	_dev_tools = TutorDevTools.new()
	add_child(_dev_tools)
	_dev_tools.setup(self, _catalog)
	_build_tutor()
	if TutorDevTools.doctor_requested():
		_dev_tools.doctor_and_quit.call_deferred()
	else:
		_seed_main_screen.call_deferred()
		_flow.resume.call_deferred()
		if TutorProbeSetup.ensure(self) == TutorProbeSetup.TAKEN:
			_ask_window.ask_box.set_game_unavailable(TutorLang.t(TutorProbeSetup.MSG_TAKEN))


func _disable_plugin() -> void:
	TutorProbeSetup.remove(self)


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
	_memory = LearnerMemory.new(LearnerMemory.editor_path())
	_engine.memory = _memory
	add_child(_engine)
	_dock = TutorDock.new()
	_runner = HighlightRunner.new()
	add_child(_runner)
	_highlights = TutorHighlights.new()
	_highlights.setup(_runner, _dock, _explore_on, _ensure_tutor_overlay)
	_highlights.catalog = _catalog
	_highlights.native_menu = TutorPrompts.native_menu_bar()
	_ensure_tutor_overlay()
	_settings_dialog = TutorSettingsDialog.new()
	_consent_dialog = TutorConsentDialog.new()
	var base := EditorInterface.get_base_control()
	base.add_child(_settings_dialog)
	base.add_child(_consent_dialog)
	_ask_window = TutorAskWindow.new()
	base.add_child(_ask_window)
	_ask_window.restore(TutorSettings.ask_window_rect(), TutorSettings.ask_window_compact())
	_dock_title = TutorDockTitle.new()
	_dock_title.add(self, _dock, DOCK_SLOT_RIGHT_BL)
	_dock.show_warnings(_version_ok(), _language_ok())
	_flow = TutorFlow.new()
	_flow.setup(_engine, _dock, _read_settings, func(v: bool) -> void: TutorSettings.set_consent(v),
		_open_consent, _open_settings, _load_saved)
	_explore = ExploreMode.new()
	add_child(_explore)
	var keep: Array[Control] = [_dock]
	_explore.setup(_catalog, TutorAI.new(_client), _tutor_overlay, keep, _flow.ask, _highlights.pause,
		_highlights.resume)
	_build_question()
	_build_export()
	_set_dialog_texts()

	_engine.busy_changed.connect(_dock.set_busy)
	_engine.outline_changed.connect(_on_outline_changed)
	_engine.step_ready.connect(_on_step_ready)
	_engine.step_closed.connect(_on_step_closed)
	_engine.step_reworded.connect(_dock.show_wording)
	_engine.finished.connect(_on_finished)
	_engine.feedback.connect(_dock.show_feedback)
	_engine.notice.connect(_dock.show_notice)
	_engine.error.connect(_dock.show_error)
	_engine.hint_ready.connect(_dock.show_hint)
	_engine.solution_ready.connect(_dock.show_solution)
	_runner.text_only.connect(_highlights.text_only)
	_runner.dismissed.connect(_highlights.dismissed)
	_runner.finished.connect(_highlights.finished)

	_dock.create_requested.connect(_flow.create)
	_dock.cancel_requested.connect(_engine.cancel)
	_engine.cancelled.connect(_dock.show_cancelled)
	_engine.attempt_started.connect(_dock.wait_row.set_attempt)
	_engine.usage_changed.connect(_dock.show_usage)
	_dock.verify_requested.connect(_flow.request.bind(_engine.verify))
	_dock.observed_requested.connect(_flow.request.bind(_engine.observed))
	_dock.skip_requested.connect(_flow.request.bind(_engine.skip))
	_dock.hint_requested.connect(_flow.request.bind(_engine.hint))
	_dock.solution_requested.connect(_flow.request.bind(_engine.solution))
	_dock.different_requested.connect(func(d: String) -> void: _flow.request(_engine.did_differently.bind(d)))
	_dock.rephrase_requested.connect(func(c: String) -> void: _flow.request(_engine.rephrase.bind(c)))
	_dock.retry_requested.connect(_flow.retry)
	_dock.challenge_requested.connect(_flow.request.bind(_engine.propose_challenge))
	_dock.challenge_verify_requested.connect(_flow.request.bind(_engine.verify_challenge))
	_engine.challenge_ready.connect(_dock.recap.show_challenge)
	_engine.challenge_judged.connect(_dock.recap.show_feedback)
	_dock.settings_requested.connect(_open_settings)
	_dock.hide_highlight_requested.connect(_highlights.hide)
	_dock.show_highlight_requested.connect(_highlights.show)
	_dock.review_changed.connect(_highlights.set_reviewing)
	_dock.explore_toggled.connect(_set_explore)
	_dock.ask_window_requested.connect(_ask_window.open)
	_ask_window.news_changed.connect(_dock.set_ask_news)
	_ask_window.geometry_changed.connect(_save_ask_window)
	_dock.visibility_changed.connect(_on_dock_visibility)
	_explore.deactivated.connect(_dock.set_explore.bind(false))
	_flow.starting.connect(_highlights.stop)
	_flow.start_failed.connect(_highlights.start_failed)
	_settings_dialog.saved.connect(_on_settings_saved)
	_settings_dialog.canceled.connect(_flow.settings_canceled)
	_settings_dialog.clear_cache_requested.connect(func() -> void: _cache.clear(); _settings_dialog.set_cache_count(0))
	_settings_dialog.forget_requested.connect(func() -> void: _memory.clear(); _settings_dialog.set_memory_count(_memory.size()))
	_consent_dialog.answered.connect(_flow.consent_answered)
	main_screen_changed.connect(_on_main_screen_changed)

	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_on_tick)
	add_child(_timer)
	_timer.start()


## *Esporta* del passo o del tutorial: nessuna chiamata al modello.
func _build_export() -> void:
	_export_dialog = EditorFileDialog.new()
	_export_dialog.file_mode = EditorFileDialog.FILE_MODE_SAVE_FILE
	_export_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	_export_dialog.transient_to_focused = true  # Il pannello può essere staccato in una sua finestra.
	EditorInterface.get_base_control().add_child(_export_dialog)
	_exporter = TutorExporter.new()
	_exporter.setup(_export_dialog)
	_export_dialog.file_selected.connect(_exporter.save)
	_exporter.exported.connect(_dock.show_exported)
	_exporter.failed.connect(_dock.show_export_error)
	_dock.export_requested.connect(_exporter.open)


## «Chiedi al tutor»: una chat (TutorQuestion); ogni domanda passa dal cancello
## di TutorFlow ma non dal motore; le catture arrivano da TutorCapture (editor) e, per il gioco, dal
## canale del debugger (TutorDebugger e l'autoload TutorGameProbe). Durante una
## cattura dell'editor la finestra si nasconde; lo stop del video è nella barra del pannello.
func _build_question() -> void:
	var box := _ask_window.ask_box
	_question = TutorQuestion.new()
	_question.setup(TutorAI.new(_client), _flow.ask, _question_snapshot, _current_step)
	_question.image_check = _image_refusal
	_capture = TutorCapture.new()
	add_child(_capture)
	_crop_window = TutorCropWindow.new()
	EditorInterface.get_base_control().add_child(_crop_window)
	_capture.region_requested.connect(_crop_window.open)
	_crop_window.region_selected.connect(_capture.choose_region)
	_crop_window.canceled.connect(_capture.cancel_region)
	_debugger = TutorDebugger.new()
	_debugger.capture = _capture
	_capture.send_to_game = _debugger.send
	add_debugger_plugin(_debugger)
	_file_dialog = EditorFileDialog.new()
	_file_dialog.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.access = EditorFileDialog.ACCESS_FILESYSTEM
	_file_dialog.transient_to_focused = true  # Sopra la finestra di «Chiedi al tutor», da cui parte.
	_file_dialog.file_selected.connect(_capture.add_file)
	EditorInterface.get_base_control().add_child(_file_dialog)
	box.ask_requested.connect(func(text: String, attachments: Array, effort: String) -> void:
		_question.send(text, attachments, effort))
	_ask_window.cancel_requested.connect(_question.cancel)
	_question.cancelled.connect(_ask_window.show_cancelled)
	_question.attempt_started.connect(box.wait_row.set_attempt)
	_question.usage_changed.connect(box.show_usage)
	box.attach_requested.connect(_on_attach_requested)
	box.stop_requested.connect(_capture.stop_recording)
	_dock.stop_recording_requested.connect(_capture.stop_recording)
	_capture.captured.connect(box.add_attachment)
	_capture.failed.connect(box.show_error)
	_capture.recording_changed.connect(box.set_recording)
	_capture.recording_changed.connect(_dock.set_recording)
	_capture.editor_capturing.connect(_ask_window.hide_for_capture)
	_capture.game_changed.connect(box.set_game_ready)
	_question.busy_changed.connect(_ask_window.set_busy)
	_question.answered.connect(_ask_window.show_answer)
	_question.failed.connect(_ask_window.show_question_error)
	_question.chat_changed.connect(_ask_window.show_chat)
	_question.compacting_changed.connect(_ask_window.set_compacting)
	_question.compacted.connect(_ask_window.show_compacted)
	_question.notice.connect(_ask_window.show_notice)
	_ask_window.list_chats = _question.list_chats
	_ask_window.new_chat_requested.connect(_question.new_chat)
	_ask_window.chat_open_requested.connect(_question.open_chat)
	_ask_window.chat_delete_requested.connect(_question.delete_chat)
	_ask_window.compact_requested.connect(_question.compact_now)
	box.link_clicked.connect(_on_answer_link)
	box.links_dropped.connect(_highlights.cancel_link)
	_highlights.link_note.connect(box.show_link_note)
	_esc_watcher = TutorEscWatcher.new()
	_esc_watcher.takes = _highlights.link_shown
	_esc_watcher.escape_pressed.connect(_highlights.escape_link)
	add_child(_esc_watcher)
	_refresh_vision()
	_refresh_effort()
	# Le chat si salvano nel progetto; all'apertura dell'editor si ritrova l'ultima.
	_question.store_dir = ChatStore.DEFAULT_DIR
	_question.restore_last()


## Un riferimento della risposta: lo si evidenzia come nei passi; "Cos'è questo?"
## si spegne (fermerebbe l'evidenziazione); se non si può, la scheda dice perché.
func _on_answer_link(id: String) -> void:
	if _explore_on():
		_set_explore(false)
	_ask_window.ask_box.show_link_note(_highlights.show_link(id))


func _on_attach_requested(kind: String) -> void:
	match kind:
		"editor_shot":
			_capture.editor_shot()
		"editor_part":
			_capture.editor_part()
		"editor_video":
			_capture.start_editor_video()
		"game_shot":
			_capture.game_shot()
		"game_part":
			_capture.game_part()
		"game_video":
			_capture.start_game_video()
		"file":
			_file_dialog.popup_file_dialog()


## Il pulsante «allega» segue il modello attivo (TutorProviders.reads_images).
func _refresh_vision() -> void:
	var model := _active_model()
	_ask_window.ask_box.set_vision(TutorProviders.reads_images(TutorSettings.provider(), model), model)


## Il menu dell'effort segue il fornitore attivo (TutorProviders.supports_effort).
func _refresh_effort() -> void:
	var on := TutorProviders.supports_effort(TutorSettings.provider())
	_dock.effort_picker.set_supported(on)
	_ask_window.ask_box.effort_picker.set_supported(on)


static func _active_model() -> String:
	var model := TutorSettings.model().strip_edges()
	return model if not model.is_empty() else TutorProviders.default_model(TutorSettings.provider())


## Per una domanda con allegati che parte (anche dopo il cancello): "" se il modello
## attivo può leggerli, altrimenti il messaggio del pannello.
static func _image_refusal() -> String:
	var model := _active_model()
	if TutorProviders.reads_images(TutorSettings.provider(), model) == TutorProviders.VISION_NO:
		return TutorLang.message(TutorAskBox.NO_VISION_SEND, [model])
	return ""


## Il passo corrente (copia) se c'è un tutorial in corso, altrimenti {}.
func _current_step() -> Dictionary:
	var st: TutorialState = _engine.state if is_instance_valid(_engine) else null
	if st == null or st.is_finished():
		return {}
	return st.current_step().duplicate(true)


## La fotografia con gli script, quello del passo corrente per primo.
func _question_snapshot() -> Dictionary:
	var detail: Variant = _current_step().get("detail", {})
	var code: Variant = detail.get("code", {}) if detail is Dictionary else {}
	return _snapshot.full(str(code.get("script_path", "")) if code is Dictionary else "")


func _free_tutor() -> void:
	if main_screen_changed.is_connected(_on_main_screen_changed):
		main_screen_changed.disconnect(_on_main_screen_changed)
	if is_instance_valid(_esc_watcher):
		_esc_watcher.free()
	_esc_watcher = null
	if is_instance_valid(_explore):
		_explore.free()  # Spegne la modalità e libera l'intercettatore.
	_explore = null
	if _debugger != null:
		remove_debugger_plugin(_debugger)
		_debugger.capture = null
	_debugger = null
	for n in [_crop_window, _capture, _file_dialog, _export_dialog]:
		if is_instance_valid(n):
			n.free()
	_crop_window = null
	_capture = null
	_file_dialog = null
	_export_dialog = null
	_exporter = null
	_question = null
	for n in [_timer, _runner]:
		if is_instance_valid(n):
			n.stop()
	if is_instance_valid(_tutor_overlay):
		_tutor_overlay.clear()
		_tutor_overlay.free()
	if is_instance_valid(_ask_window):
		_save_ask_window()
		_ask_window.free()
	_ask_window = null
	if is_instance_valid(_dock):
		remove_control_from_docks(_dock)
		_dock.free()
	for n in [_timer, _runner, _engine, _client, _settings_dialog, _consent_dialog]:
		if is_instance_valid(n):
			n.free()
	_timer = null
	_runner = null
	_highlights = null
	_engine = null
	_client = null
	_settings_dialog = null
	_consent_dialog = null
	_tutor_overlay = null
	_dock = null
	_dock_title = null
	_flow = null
	if _cache != null:
		_cache.flush()
	_cache = null
	_memory = null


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


## Posizione, dimensione e stato compatto nelle impostazioni dell'editor (solo se cambiati).
func _save_ask_window() -> void:
	if is_instance_valid(_ask_window):
		var g := _ask_window.geometry()
		TutorSettings.set_ask_window(g.rect, g.compact)


static func _version_ok() -> bool:
	var v := Engine.get_version_info()
	return "%d.%d" % [v.major, v.minor] in SUPPORTED_VERSIONS


## La lingua in cui l'editor gira davvero (la stessa che stampa il doctor).
static func _language_ok() -> bool:
	return TranslationServer.get_tool_locale().begins_with("en")


static func _read_settings() -> Dictionary:
	return {"api_key": TutorSettings.api_key(), "consent": TutorSettings.consent()}


## La finestra del consenso nomina l'azienda del fornitore attivo.
func _open_consent() -> void:
	_consent_dialog.set_provider(TutorSettings.provider())
	_consent_dialog.popup_centered()


static func _load_saved() -> TutorialState:
	return ProgressStore.load_state(ProgressStore.DEFAULT_PATH).state


func _open_settings() -> void:
	var providers := {}
	for id in TutorProviders.ids():
		providers[id] = {"api_key": TutorSettings.api_key_of(id), "model": TutorSettings.model_of(id),
			"consent": TutorSettings.consent_of(id)}
	_settings_dialog.open_with({"provider": TutorSettings.provider(), "providers": providers,
		"level": TutorSettings.level(), "language": TutorSettings.language(), "cache_size": _cache.size(),
		"memory_size": _memory.size()})


func _on_settings_saved(values: Dictionary) -> void:
	if str(values.provider) != TutorSettings.provider():
		TutorSettings.set_provider(values.provider)
	for id in values.providers:
		if TutorProviders.has(id):
			TutorSettings.save_provider(id, values.providers[id])
	TutorSettings.set_level(values.level)
	TutorSettings.set_language(values.language)
	if TutorLang.use(TutorSettings.language()):
		_retranslate()
	_refresh_vision()
	_refresh_effort()
	_flow.settings_saved()


## La lingua è cambiata: ogni vista riscrive ciò che mostra. Il motore, la chat e il tutorial in
## corso non si toccano; le prossime risposte del modello arrivano nella lingua nuova.
func _retranslate() -> void:
	for view in [_dev_tools, _dock, _ask_window, _settings_dialog, _consent_dialog, _crop_window, _explore, _highlights]:
		view.retranslate()
	_set_dialog_texts()
	_dock_title.update()
	queue_save_layout()  # L'editor ricorda il posto del pannello per nome, e il nome è cambiato.


## Le finestre dei file sono dell'editor (e nella sua lingua): nostri solo titolo e filtro.
func _set_dialog_texts() -> void:
	_file_dialog.title = TutorLang.t("Allega un'immagine")
	_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg ; " + TutorLang.t("Immagini PNG o JPG")])
	_export_dialog.title = TutorLang.again(_export_dialog.title)


## Il pannello nascosto (altra scheda, chiuso) spegne "Cos'è questo?": il suo
## interruttore non sarebbe più raggiungibile.
func _on_dock_visibility() -> void:
	if not _dock_title.moving:
		_set_explore(_explore_on() and _dock.is_visible_in_tree())


func _set_explore(on: bool) -> void:
	if is_instance_valid(_explore):
		_explore.active = on


func _explore_on() -> bool:
	return is_instance_valid(_explore) and _explore.active


func _on_outline_changed(state: TutorialState) -> void:
	if state == null:
		_highlights.clear()
	_dock.show_outline(state)
	_dock.show_effort(state.effort if state != null else "")


func _on_step_ready(step: Dictionary) -> void:
	_dock.show_step(step)
	_highlights.set_step(step)


## Il passo chiuso non deve restare con i suoi pulsanti: la scaletta si
## aggiorna e, finché il passo nuovo non arriva, il pannello lo dice.
func _on_step_closed(_status: String) -> void:
	_highlights.clear()
	_dock.show_outline(_engine.state)


func _on_finished() -> void:
	_highlights.clear()
	_dock.show_finished()
	_dock.show_effort("")


## Godot non espone la schermata principale corrente: la si ricava dalla barra
## delle schermate (2D, 3D, Script).
func _seed_main_screen() -> void:
	var screen := TargetCatalog.current_main_screen(MAIN_SCREENS)
	if screen != "":
		_snapshot.main_screen = screen


func _on_main_screen_changed(screen_name: String) -> void:
	_snapshot.main_screen = screen_name


func _on_tick() -> void:
	_snapshot.observe_game()
	_flow.tick()
	if _dock_title.update():  # Era staccato o chiuso quando la lingua è cambiata.
		queue_save_layout()
	_save_ask_window()  # Spostata o ridimensionata: la finestra non lo segnala.
