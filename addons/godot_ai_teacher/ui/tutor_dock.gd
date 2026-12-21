@tool
class_name TutorDock
extends VBoxContainer
## Pannello "Tutor". In alto una barra di icone: "Cos'è questo?", «Chiedi al
## tutor» (apre la sua finestra, TutorAskWindow, e si colora se lì c'è una
## risposta non vista), l'interruttore dell'evidenziazione e le impostazioni.
## Sotto: richiesta, «Percorso» (la mappa del tutorial: titolo, avanzamento,
## passi ripiegabili) e la scheda del passo corrente (TutorStepCard), poi i messaggi.
## Un passo chiuso si rivede in una seconda scheda, al posto di quella corrente, che
## resta nascosta ma continua a ricevere gli aggiornamenti. Non tocca il motore né l'editor: emette le intenzioni della
## persona come segnali e il plugin chiama i metodi `show_*` a partire dai segnali
## del motore. Nessun pulsante copia o inserisce la soluzione: la si ricopia a mano.

## `effort`: "low", "medium" o "high" (TutorEffortPicker).
signal create_requested(text: String, effort: String)
## Annulla della riga d'attesa: il plugin ferma la richiesta in volo.
signal cancel_requested()
signal verify_requested()
signal observed_requested()
signal different_requested(description: String)
## Riformulare il passo corrente; `comment` è già ripulito (vedi TutorPrompts.clean_comment).
signal rephrase_requested(comment: String)
signal skip_requested()
signal hint_requested()
signal solution_requested()
signal retry_requested()
## A tutorial finito: chiedere una sfida (o un'altra) e farla verificare.
signal challenge_requested()
signal challenge_verify_requested()
signal settings_requested()
signal hide_highlight_requested()
signal show_highlight_requested()
signal explore_toggled(on: bool)
## L'icona «Chiedi al tutor»: aprire la finestra o portarla in primo piano.
signal ask_window_requested()
## Il pulsante di stop della barra (durante il video dell'editor la finestra è nascosta).
signal stop_recording_requested()
## Si è aperta (true) o chiusa (false) la revisione di un passo passato.
signal review_changed(on: bool)
## Salvare in un file il passo `index` di `state` (solo letto), o tutto il tutorial (-1).
signal export_requested(state: TutorialState, index: int)

## Il nome del pannello: è anche il titolo della sua scheda nell'editor.
const TITLE := "Tutor"
const VERSION_WARNING := "Plugin provato con Godot dalla 4.5 alla 4.8: con questa versione alcune evidenziazioni potrebbero mancare."
const LANGUAGE_WARNING := "L'editor non è in inglese: alcune evidenziazioni potrebbero mancare e le spiegazioni usano i nomi inglesi dell'interfaccia."
const PADDING := 10.0
const TEXT_ONLY := "Evidenziazione non disponibile per questo passo."
const SOLUTION_CONFIRM := "Vuoi davvero vedere la soluzione? Provare ancora o chiedere un suggerimento ti insegna di più."
const REPLACE_CONFIRM := "C'è un tutorial in corso. Vuoi sostituirlo con quello nuovo? L'avanzamento attuale andrà perso."
const DIFFERENT_PROMPT := "Descrivi cosa hai fatto e perché (facoltativo)."
const NOT_DETAILED := "Questo passo non è ancora pronto."
const PREPARING := "Preparo il passo…"
const HIGHLIGHT_HIDDEN := "Hai nascosto l'evidenziazione."
const FINISHED := "Tutorial completato! Puoi scrivere una nuova richiesta."
## Il passo corrente si è chiuso mentre se ne rivedeva un altro.
const CLOSED_MEANWHILE := "Intanto il passo corrente «%s» si è chiuso (%s)."
const NEXT_MEANWHILE := " Adesso sei al passo %d."
const FINISHED_MEANWHILE := " Il tutorial è completato."
const EXPORTED := "Esportato «%s» in %s"
## Quanto resta a schermo un'esportazione riuscita; un errore resta.
const EXPORTED_SECONDS := 12.0
const BUSY := TutorWaitRow.WAITING
const CANCELLED := "Richiesta annullata."
const EFFORT := "Effort: %s"
const USAGE := "Questo tutorial: %s token (%s inviati, %s ricevuti)"
const USAGE_PARTIAL := "Questo tutorial: almeno %s token (%s inviati, %s ricevuti)"
const EXPLORE_TEXT := "Cos'è questo?"
const RECORD_STOP_TEXT := "Ferma la registrazione"
## Pulsanti creati qui, per id.
const BUTTON_TEXTS := {"settings": "Impostazioni", "create": "Crea tutorial", "retry": "Riprova"}
const HINT_LEAD := "Suggerimento %d di 3:"
const REQUEST_PLACEHOLDER := "Cosa vuoi imparare a fare? Es.: un personaggio 2D che muovo con le frecce"
const KIND_BUTTONS := TutorStepCard.KIND_BUTTONS
const FILE_ACTIONS := {"create": "da creare", "modify": "da modificare"}
## Pulsanti della barra solo icona (con il testo come tooltip) quando l'icona c'è.
const TOOLBAR_ICONS := {"settings": ["Tools"], "retry": ["Reload"]}
## Interruttore dell'evidenziazione: acceso = visibile (occhio aperto), spento = nascosta.
const HIGHLIGHT_ON := ["GuiVisibilityVisible"]
const HIGHLIGHT_OFF := ["GuiVisibilityHidden"]
const HIGHLIGHT_ON_TIP := "Nascondi evidenziazione"
const HIGHLIGHT_OFF_TIP := "Mostra evidenziazione"
const CREATE_HEADING := "Crea un tutorial"
const EXPLORE_TOOLTIP := "Cos'è questo? Clicca un controllo dell'editor per sapere cos'è."
const ASK_TOOLTIP := "Chiedi al tutor"
const ASK_NEWS_TOOLTIP := "Chiedi al tutor: c'è una risposta da leggere"
## Il punto di domanda nel cerchio: diverso dal libro di "Cos'è questo?" (Help). Verificata in Godot 4.5.1.
const ASK_ICONS := ["Info"]
const RECORD_STOP_TOOLTIP := "Ferma la registrazione dell'editor (%s s)"
## Colori dell'icona e del testo di «Chiedi al tutor» quando c'è una risposta non vista.
const NEWS_COLORS := ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color",
	"icon_hover_pressed_color", "font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]
## Pulsanti che restano attivi anche durante l'attesa.
const ALWAYS_ENABLED := ["settings", "highlight_toggle", "outline_toggle", "ask", "record_stop"]

var version_warning := Label.new()
var language_warning := Label.new()
var request_field := LineEdit.new()
## La barra in alto: Cos'è questo? · Chiedi al tutor (· stop) | evidenziazione | impostazioni.
var toolbar := HFlowContainer.new()
## «Chiedi al tutor»: apre la finestra; non dipende dal tutorial né dall'attesa del motore.
var ask_button := Button.new()
## Visibile solo durante il video dell'editor, quando la finestra è nascosta.
var record_stop_button := Button.new()
## La zona «Percorso» e, per comodità, alcuni suoi controlli.
var outline_box: TutorOutlineView
var outline_title: Label
var progress_label: Label
var progress_bar: ProgressBar
var outline_list: VBoxContainer
## La scheda del passo corrente e, per comodità, alcuni suoi controlli.
var card: TutorStepCard
## La scheda in sola lettura del passo che si rivede (nascosta se non se ne rivede nessuno).
var review_card: TutorStepCard
## Riepilogo e sfida, a tutorial finito.
var recap: TutorRecapView
var step_title: Label
var explanation: RichTextLabel
var code_info: Label
var hint_label: RichTextLabel
var solution_view: RichTextLabel
## Colori e font in uso (TutorStyle.palette()).
var palette: Dictionary
var message_label := Label.new()
var error_label := Label.new()
## L'esito di un'esportazione: a parte, perché *Riprova* riguarda il motore, e in una riga
## fissa sotto l'area che scorre: si vede sempre e non sposta ciò che si sta leggendo.
var export_label := Label.new()
## L'attesa di una richiesta: il tempo trascorso e *Annulla*.
var wait_row := TutorWaitRow.new()
## La scritta della riga d'attesa (è wait_row.label).
var busy_label: Label = wait_row.label
var effort_picker := TutorEffortPicker.new()
## «Effort: Alto» sopra il tutorial; nascosto se non ce n'è uno.
var effort_label := Label.new()
## I token spesi per il tutorial, anche dopo la fine; nascosta finché non ce ne sono.
var usage_label := Label.new()
var _usage: TokenUsage = null
## "Cos'è questo?": un pulsante a interruttore (icona del punto di domanda, premuto quando è attivo).
var explore_switch := Button.new()
## Interruttore dell'evidenziazione del passo (barra in alto); disattivato se non c'è nulla da evidenziare.
var highlight_switch := Button.new()
var create_heading := Label.new()
var replace_dialog := ConfirmationDialog.new()
var solution_dialog := ConfirmationDialog.new()
var different_dialog := ConfirmationDialog.new()
var different_field := TextEdit.new()
var different_prompt := Label.new()

var _buttons := {}
var _scroll := ScrollContainer.new()
var _content := VBoxContainer.new()
var _export_row: MarginContainer
var _export_timer := Timer.new()
var _has_tutorial := false
var _busy := false
var _undetailed := false
var _has_highlights := false
var _highlight_texts: Array = []
# Lo stato mostrato (solo letto): serve per «PASSO n DI m».
var _state = null
# Cresce a ogni cambio di passo: una conferma aperta su un passo vecchio si ignora.
var _step_serial := 0
var _dialog_serial := -1
# La riformulazione appena chiesta non toglie il riscontro mostrato (le altre richieste sì).
var _keep_feedback := false
# Un riferimento di «Chiedi al tutor» è evidenziato; se prima c'era la riga «Dove guardare».
var _link_shown := false
var _where_before_link := false
# L'interruttore secondo il passo corrente: acceso, e se c'è qualcosa da evidenziare.
var _step_on := false
var _step_available := false
# C'è un passo corrente da mostrare (anche se la revisione ne nasconde la scheda).
var _card_wanted := false
# Il tutorial è finito: c'è il riepilogo (nascosto mentre si rivede un passo).
var _recap_wanted := false
# Il passo che si rivede (-1 nessuno), il passo corrente quando si è aperta la revisione.
var _review := -1
var _review_from := 0
var _ask_news := false
var _record_seconds := 0.0
# La soluzione mostrata ({} nessuna): se cambia la lingua si riscrive ciò che non è del modello.
var _solution := {}


func _init() -> void:
	name = TutorLang.t(TITLE)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	custom_minimum_size = Vector2(220, 0)
	palette = TutorStyle.palette()
	explore_switch.toggle_mode = true
	explore_switch.toggled.connect(func(on: bool) -> void: explore_toggled.emit(on))
	toolbar.add_child(explore_switch)
	ask_button.pressed.connect(ask_window_requested.emit)
	_buttons["ask"] = ask_button
	toolbar.add_child(ask_button)
	record_stop_button.visible = false
	record_stop_button.pressed.connect(stop_recording_requested.emit)
	_buttons["record_stop"] = record_stop_button
	toolbar.add_child(record_stop_button)
	toolbar.add_child(VSeparator.new())
	highlight_switch.toggle_mode = true
	highlight_switch.toggled.connect(_on_highlight_toggled)
	_buttons["highlight_toggle"] = highlight_switch
	toolbar.add_child(highlight_switch)
	toolbar.add_child(VSeparator.new())
	toolbar.add_child(_button("settings", settings_requested.emit))
	add_child(_pad(toolbar))
	# Tutto il resto scorre: il pannello non impone la sua altezza all'editor.
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_pad(_content))
	add_child(_scroll)
	_wrap(export_label)
	export_label.max_lines_visible = 3  # Un percorso lungo è intero nel tooltip.
	export_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	export_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_export_row = _pad(export_label)
	add_child(_export_row)
	_export_timer.one_shot = true
	_export_timer.wait_time = EXPORTED_SECONDS
	_export_timer.timeout.connect(_set_export_message.bind(""))
	add_child(_export_timer)
	_content.add_theme_constant_override("separation", TutorStyle.px(palette, 8))
	for w in [version_warning, language_warning]:
		_wrap(w)
		w.visible = false
		_content.add_child(w)

	# Come «Chiedi al tutor»: titolo di sezione, poi campo e pulsante sulla stessa riga.
	var create_box := VBoxContainer.new()
	create_box.add_child(create_heading)
	request_field.text_submitted.connect(func(_t: String) -> void: _on_create_pressed())
	create_box.add_child(TutorStyle.field_row(request_field, [effort_picker, _button("create", _on_create_pressed)]))
	_content.add_child(create_box)
	_content.add_child(HSeparator.new())

	_wrap(effort_label)
	effort_label.visible = false
	_content.add_child(effort_label)
	outline_box = TutorOutlineView.new(palette)
	outline_title = outline_box.title
	progress_label = outline_box.progress_label
	progress_bar = outline_box.progress_bar
	outline_list = outline_box.list
	_buttons["outline_toggle"] = outline_box.toggle
	_content.add_child(outline_box)
	_wrap(usage_label)
	_content.add_child(usage_label)
	outline_box.step_selected.connect(func(i: int) -> void: open_review(i, review_card.back_button))
	outline_box.export_requested.connect(_on_export.bind(-1))
	_build_card()
	_content.add_child(card)
	_content.add_child(review_card)
	_content.add_child(recap)

	for w in [message_label, error_label]:
		_wrap(w)
		_content.add_child(w)
	_content.add_child(wait_row)
	wait_row.cancel_pressed.connect(cancel_requested.emit)
	_content.add_child(_button("retry", retry_requested.emit))
	_build_dialogs()
	_set_texts()
	_apply_style()
	_reset_view()


## I testi fissi, nella lingua in uso.
func _set_texts() -> void:
	TutorStyle.set_text(explore_switch, TutorLang.t(EXPLORE_TEXT))
	TutorStyle.set_text(ask_button, TutorLang.t(ASK_TOOLTIP))
	TutorStyle.set_text(record_stop_button, TutorLang.t(RECORD_STOP_TEXT))
	TutorStyle.set_text(highlight_switch, TutorLang.t(HIGHLIGHT_ON_TIP))
	for id in BUTTON_TEXTS:
		TutorStyle.set_text(_buttons[id], TutorLang.t(BUTTON_TEXTS[id]))
	version_warning.text = TutorLang.t(VERSION_WARNING)
	language_warning.text = TutorLang.t(LANGUAGE_WARNING)
	create_heading.text = TutorLang.t(CREATE_HEADING)
	request_field.placeholder_text = TutorLang.t(REQUEST_PLACEHOLDER)
	wait_row.retranslate()
	effort_picker.retranslate()
	replace_dialog.title = TutorLang.t("Nuovo tutorial")
	replace_dialog.dialog_text = TutorLang.t(REPLACE_CONFIRM)
	solution_dialog.title = TutorLang.t("Mostra soluzione")
	solution_dialog.dialog_text = TutorLang.t(SOLUTION_CONFIRM)
	different_dialog.title = TutorLang.t("L'ho fatto diversamente")
	different_prompt.text = TutorLang.t(DIFFERENT_PROMPT)
	for d in [replace_dialog, solution_dialog, different_dialog]:
		d.ok_button_text = TutorLang.t("OK")
		d.cancel_button_text = TutorLang.t("Annulla")


## La lingua è cambiata con il pannello aperto: si riscrive tutto ciò che è del plugin,
## compresi i messaggi già a schermo. Il tutorial, la revisione e ciò che la persona ha
## scritto restano come sono.
func retranslate() -> void:
	name = TutorLang.t(TITLE)
	var tabs := get_parent() as TabContainer
	if tabs != null:
		tabs.set_tab_title(tabs.get_tab_idx_from_control(self), name)
	_set_texts()
	for l in [message_label, error_label, export_label, effort_label]:
		l.text = TutorLang.again(l.text)
	export_label.tooltip_text = export_label.text
	show_usage(_usage)
	_apply_style()
	outline_box.retranslate()
	card.retranslate()
	review_card.retranslate()
	recap.retranslate()
	_refresh_undetailed()
	if not _solution.is_empty():
		show_solution(_solution)
	if _review >= 0:
		_render_review()


func _build_card() -> void:
	card = TutorStepCard.new(palette)
	step_title = card.title
	explanation = card.explanation
	code_info = card.code_info
	hint_label = card.hint_label
	solution_view = card.solution_view
	var handlers := {"verify": verify_requested.emit, "observed": observed_requested.emit,
		"different": _on_different_pressed, "hint": hint_requested.emit, "solution": _on_solution_pressed,
		"skip": skip_requested.emit,
		"detail_retry": retry_requested.emit, "reword": card.toggle_reword, "reword_send": _on_reword_send}
	for id in handlers:
		var b: Button = card.buttons[id]
		b.pressed.connect(handlers[id])
		_buttons[id] = b
	card.reword_field.text_submitted.connect(func(_t: String) -> void: _on_reword_send())
	review_card = TutorStepCard.new(palette)
	recap = TutorRecapView.new(palette)
	recap.propose_button.pressed.connect(challenge_requested.emit)
	recap.verify_button.pressed.connect(challenge_verify_requested.emit)
	_buttons["challenge"] = recap.propose_button
	_buttons["challenge_verify"] = recap.verify_button
	card.prev_button.pressed.connect(func() -> void: open_review(_state.current - 1, review_card.prev_button))
	review_card.prev_button.pressed.connect(func() -> void: open_review(_review - 1, review_card.prev_button))
	review_card.next_button.pressed.connect(_on_review_next)
	review_card.back_button.pressed.connect(_on_review_back)
	card.export_button.pressed.connect(func() -> void: _on_export(_state.current))
	review_card.export_button.pressed.connect(func() -> void: _on_export(_review))


## Colori e font dal tema dell'editor (o di ripiego): vedi TutorStyle.
func _apply_style() -> void:
	for w in [version_warning, language_warning]:
		w.add_theme_color_override("font_color", palette.warning)
	error_label.add_theme_color_override("font_color", palette.error)
	wait_row.apply_style(palette)
	TutorStyle.label(effort_label, palette, "dim")
	TutorStyle.label(usage_label, palette, "caption")
	for id in TOOLBAR_ICONS:
		TutorStyle.icon_button(_buttons[id], TOOLBAR_ICONS[id])
	TutorStyle.icon_button(explore_switch, ["Help"], TutorLang.t(EXPLORE_TOOLTIP))
	TutorStyle.icon_button(record_stop_button, ["Stop"])
	if record_stop_button.visible:
		_refresh_record_stop()
	_refresh_ask_button()
	TutorStyle.icon_with_text(_buttons.create, ["Add"])
	TutorStyle.label(create_heading, palette, "section")
	TutorStyle.primary_button(_buttons.create, palette)
	_refresh_highlight_switch()
	outline_box.apply_style(palette)
	card.apply_style(palette)
	review_card.apply_style(palette)
	recap.apply_style(palette)


## Il tema dell'editor è cambiato (per esempio da scuro a chiaro): si rilegge.
func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and Engine.is_editor_hint() and card != null:
		palette = TutorStyle.palette()
		_apply_style()


func _build_dialogs() -> void:
	replace_dialog.dialog_autowrap = true
	replace_dialog.confirmed.connect(_emit_create)
	solution_dialog.dialog_autowrap = true
	solution_dialog.confirmed.connect(func() -> void:
		if _dialog_serial == _step_serial:
			solution_requested.emit())
	var box := VBoxContainer.new()
	box.add_child(different_prompt)
	different_field.custom_minimum_size = Vector2(320, 90)
	different_field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.add_child(different_field)
	different_dialog.add_child(box)
	different_dialog.confirmed.connect(func() -> void:
		if _dialog_serial == _step_serial:
			different_requested.emit(different_field.text.strip_edges()))
	for d in [replace_dialog, solution_dialog, different_dialog]:
		d.min_size = Vector2i(360, 0)
		add_child(d)


func _button(id: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.pressed.connect(on_pressed)
	_buttons[id] = b
	return b


func _wrap(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 1


## Pulsanti per id: create, settings, highlight_toggle, ask, record_stop, retry, detail_retry,
## verify, observed, different, hint, solution, skip, outline_toggle,
## reword, reword_send, challenge, challenge_verify.
func get_button(id: String) -> Button:
	return _buttons[id]


# --- Called by the plugin ---


## Allinea l'interruttore "Cos'è questo?" (per esempio dopo `Esc`) senza
## emettere `explore_toggled`.
func set_explore(on: bool) -> void:
	explore_switch.set_pressed_no_signal(on)


## C'è (true) o non c'è più una risposta di «Chiedi al tutor» non vista: l'icona
## prende il colore d'accento e il tooltip lo dice.
func set_ask_news(on: bool) -> void:
	_ask_news = on
	_refresh_ask_button()


func has_ask_news() -> bool:
	return _ask_news


## Durante il video dell'editor ("editor") la finestra di «Chiedi al tutor» è
## nascosta: il suo stop compare qui, con i secondi registrati. Per il gioco no.
func set_recording(kind: String, seconds: float) -> void:
	record_stop_button.visible = kind == "editor"
	_record_seconds = seconds
	_refresh_record_stop()


func _refresh_record_stop() -> void:
	var tip := TutorLang.t(RECORD_STOP_TOOLTIP) % TutorLang.decimal(_record_seconds)
	record_stop_button.tooltip_text = tip
	record_stop_button.accessibility_name = tip


func show_warnings(version_ok: bool, language_ok: bool) -> void:
	version_warning.visible = not version_ok
	language_warning.visible = not language_ok


## `state` è un TutorialState o null (nessun tutorial: stato vuoto).
func show_outline(state) -> void:
	if state == null:
		_has_tutorial = false
		_state = null
		_reset_view()
		return
	var keep_review := _review >= 0 and _can_keep_review(state)
	if state != _state:
		_set_export_message("")  # Un altro tutorial.
	_state = state
	if not keep_review:
		close_review()
	_has_tutorial = not state.is_finished()
	_recap_wanted = _recap_wanted and not _has_tutorial
	_refresh_cards()
	outline_box.show_state(state)
	outline_box.visible = true
	show_usage(state.usage)
	if _has_tutorial:
		var current: Dictionary = state.current_step()
		if not has_detail(current):
			show_step(current)
	if _review >= 0:
		_render_review()


## `step` è il Dictionary del passo del motore: lo si legge e basta.
func show_step(step: Dictionary) -> void:
	_clear_step()
	_card_wanted = true
	_refresh_cards()
	var index := _index_of(step)
	card.show_header(index, _state.steps.size() if index >= 0 else 0, str(step.get("title", "")),
		str(step.get("learn", "")))
	card.set_nav(_state != null and _state.is_closed(index - 1), false)
	if not has_detail(step):
		_undetailed = true
		_refresh_undetailed()
		_apply_busy()
		return
	var detail: Dictionary = step.detail
	card.show_detail(detail)
	var highlights: Variant = detail.get("highlights", [])
	_highlight_texts = TutorialState.highlight_texts(step)
	_has_highlights = highlights is Array and not highlights.is_empty()
	if not _has_highlights:
		show_text_only()
	_set_highlight_state(_has_highlights, _has_highlights)
	_apply_busy()


func set_busy(busy: bool) -> void:
	_busy = busy
	if busy:
		_set_message(error_label, "")
		_set_message(message_label, "")
		if not _keep_feedback:
			card.clear_feedback()
		_buttons.retry.visible = false
	else:
		_keep_feedback = false
	if busy:
		wait_row.start(BUSY)
	else:
		wait_row.stop()
	_refresh_undetailed()
	_apply_busy()


## Il passo corrente riformulato (`step` del motore, solo letto): cambiano solo
## «Perché» e «Cosa fare», il resto della scheda resta com'è.
func show_wording(step: Dictionary) -> void:
	var detail: Variant = step.get("detail", {})
	card.show_wording(detail if detail is Dictionary else {})


## Esito di *Verifica*, della revisione del codice o del giudizio: `passed` dice
## se il passo è riuscito («Fatto:») o non ancora («Non ancora:»).
func show_feedback(text: String, passed := false) -> void:
	card.show_feedback(text, passed)


func show_notice(text: String) -> void:
	_set_message(message_label, text)


## La richiesta è stata annullata. Con `retry` (c'era un tutorial da portare avanti) lo
## dice con un messaggio normale, non d'errore, e offre *Riprova*; senza, non cambia nulla:
## un errore già in vista resta.
func show_cancelled(retry: bool) -> void:
	if not retry:
		return
	_set_message(error_label, "")
	_set_message(message_label, TutorLang.t(CANCELLED))
	_buttons.retry.visible = true


## L'effort del tutorial in corso ("low", "medium", "high"); vuoto: nessun tutorial.
func show_effort(effort: String) -> void:
	var label := ""
	for level in TutorEffortPicker.LEVELS:
		if level[1] == effort:
			label = level[0]
	effort_label.text = TutorLang.message(EFFORT, [TutorLang.t(label)])
	effort_label.visible = label != ""


## `usage`: i token spesi per il tutorial mostrato (null: nessun tutorial).
func show_usage(usage: TokenUsage) -> void:
	_usage = usage
	usage_label.visible = usage != null and not usage.is_empty()
	usage_label.text = usage.text(USAGE, USAGE_PARTIAL) if usage_label.visible else ""


func show_error(message: String) -> void:
	_set_message(error_label, message)
	_buttons.retry.visible = true


## Esito di un'esportazione: il percorso del file scritto. Sparisce da solo.
func show_exported(path: String) -> void:
	TutorStyle.label(export_label, palette, "dim")
	_set_export_message(TutorLang.message(EXPORTED, [path.get_file(), path.get_base_dir()]))
	if is_inside_tree():
		_export_timer.start()


func show_export_error(message: String) -> void:
	export_label.add_theme_color_override("font_color", palette.error)
	_set_export_message(message)


func show_hint(level: int, text: String) -> void:
	card.show_hint(TutorLang.message(HINT_LEAD, [level]), text)


## BBCode: le spiegazioni passano da TutorText, il codice resta codice
## (monospazio, ogni `[` reso innocuo).
func show_solution(data: Dictionary) -> void:
	_solution = data
	var parts := PackedStringArray(["[b]%s[/b]" % TutorLang.t("Soluzione da ricopiare a mano.")])
	var files: Variant = data.get("files", [])
	for f in (files if files is Array else []):
		if not f is Dictionary:
			continue
		parts.append("[b]— %s (%s)[/b]\n%s\n\n[code]%s[/code]" % [TutorText.escape(str(f.get("path", ""))),
			TutorText.escape(TutorLang.t(FILE_ACTIONS.get(str(f.get("action", "")), str(f.get("action", ""))))),
			TutorText.lead(TutorLang.t("Perché:"), str(f.get("why", ""))), TutorText.escape(str(f.get("content", "")))])
	var notes := str(data.get("notes", ""))
	if notes != "":
		parts.append(TutorText.lead(TutorLang.t("Note:"), notes))
	card.show_solution("\n\n".join(parts))


## L'evidenziazione non si può mostrare; `text` è il testo dell'evidenziazione.
## La sezione «Dove guardare» elenca a parole le evidenziazioni del passo.
func show_text_only(text := "") -> void:
	_show_where(TutorLang.t(TEXT_ONLY), text)


## L'evidenziazione è stata tolta (pulsante o Esc): lo si dice e l'interruttore
## si spegne (senza emettere segnali); `text` è il testo di quella tolta, se c'è.
func show_highlight_hidden(text := "") -> void:
	_link_shown = false
	_set_highlight_state(false, _has_highlights)
	_show_where(TutorLang.t(HIGHLIGHT_HIDDEN), text)


## Un riferimento di «Chiedi al tutor» è evidenziato (al posto di quella del
## passo): l'interruttore si accende e resta attivo, anche senza tutorial, così
## lo si può togliere; la riga «Dove guardare» si nasconde. Nessun segnale.
## La riga si ricorda com'era, per rimetterla dopo.
func show_link_highlight() -> void:
	if not _link_shown:
		_link_shown = true
		_where_before_link = card.where_box.visible
	card.hide_where()
	_sync_highlight_switch()


## Il riferimento è finito. `on`: l'evidenziazione del passo riparte (interruttore
## acceso, niente riga); altrimenti interruttore e riga tornano come prima del riferimento.
func end_link_highlight(on: bool) -> void:
	var had_link := _link_shown
	_link_shown = false
	if on:
		_set_highlight_state(_has_highlights, _has_highlights)
		card.hide_where()
		return
	_set_highlight_state(had_link and _step_on, _has_highlights)
	card.where_box.visible = had_link and _where_before_link


func show_finished() -> void:
	_has_tutorial = false
	_clear_step()
	_card_wanted = false
	_recap_wanted = _state != null
	if _recap_wanted:
		recap.show_recap(_state)
	_refresh_cards()
	_set_message(message_label, TutorLang.t(FINISHED))


## Rivede il passo chiuso `index` in sola lettura, al posto della scheda corrente; gli
## altri non si aprono. `focus`: il pulsante della scheda rivista che prende il focus.
func open_review(index: int, focus: Button = null) -> void:
	if _state == null or not _state.is_closed(index):
		return
	var opening := _review < 0
	if opening:
		_review_from = _state.current
	_review = index
	_refresh_cards()
	_render_review(focus)
	if is_inside_tree():
		_scroll.ensure_control_visible.call_deferred(review_card.nav_row)
	if opening:
		_sync_highlight_switch()
		review_changed.emit(true)


func close_review() -> void:
	if _review < 0:
		return
	_review = -1
	review_card.clear()
	_refresh_cards()
	_sync_highlight_switch()
	review_changed.emit(false)


func is_reviewing() -> bool:
	return _review >= 0


# --- Internals ---


## La scheda corrente, quella rivista e il riepilogo non si vedono mai insieme.
func _refresh_cards() -> void:
	card.visible = _card_wanted and _review < 0
	review_card.visible = _review >= 0
	recap.visible = _recap_wanted and _review < 0


func _render_review(focus: Button = null) -> void:
	# Ridisegnare nasconde per un attimo i pulsanti: chi aveva il focus lo riprende.
	if focus == null and is_inside_tree():
		var owner_now := get_viewport().gui_get_focus_owner()
		if owner_now is Button and review_card.is_ancestor_of(owner_now):
			focus = owner_now
	review_card.show_review(_state.steps[_review], _review, _state.steps.size())
	review_card.set_nav(_state.is_closed(_review - 1), _state.is_closed(_review + 1) or not _state.is_finished())
	review_card.set_review_note(_meanwhile(), _state.is_finished())
	if focus != null and is_inside_tree():
		(focus if focus.visible and not focus.disabled else review_card.back_button).grab_focus()


## "" se il passo corrente è ancora quello di quando si è aperta la revisione.
func _meanwhile() -> String:
	if _state.current <= _review_from:
		return ""
	var last: Dictionary = _state.steps[_state.current - 1]
	var text := TutorLang.t(CLOSED_MEANWHILE) % [last.title, TutorialState.status_label(last.status).to_lower()]
	return text + (TutorLang.t(FINISHED_MEANWHILE) if _state.is_finished() else TutorLang.t(NEXT_MEANWHILE) % (_state.current + 1))


## Lo stato nuovo è lo stesso tutorial (anche riletto dal disco) e il passo rivisto c'è ancora.
func _can_keep_review(state) -> bool:
	return state.request == _state.request and state.title == _state.title and state.is_closed(_review) \
		and state.steps[_review].id == _state.steps[_review].id


## Dall'ultimo passo chiuso si torna a quello corrente.
func _on_review_next() -> void:
	if _state.is_closed(_review + 1):
		open_review(_review + 1, review_card.next_button)
	else:
		_on_review_back()


func _on_review_back() -> void:
	close_review()
	if card.is_visible_in_tree() and not card.prev_button.disabled:
		card.prev_button.grab_focus()


func _set_export_message(text: String) -> void:
	_export_timer.stop()
	_set_message(export_label, text)
	export_label.tooltip_text = text
	_export_row.visible = text != ""


func _on_export(index: int) -> void:
	if _state == null:
		return
	_set_export_message("")
	export_requested.emit(_state, index)


func _on_create_pressed() -> void:
	if _busy or request_field.text.strip_edges() == "":
		return
	if _has_tutorial:
		replace_dialog.popup_centered()
	else:
		_emit_create()


func _emit_create() -> void:
	var text := request_field.text.strip_edges()
	if text != "":
		create_requested.emit(text, effort_picker.effort())


func _on_different_pressed() -> void:
	different_field.text = ""
	_dialog_serial = _step_serial
	different_dialog.popup_centered()


func _on_reword_send() -> void:
	if _busy:
		return
	_keep_feedback = true
	rephrase_requested.emit(TutorPrompts.clean_comment(card.reword_field.text))


func _on_solution_pressed() -> void:
	_dialog_serial = _step_serial
	solution_dialog.popup_centered()


func _on_highlight_toggled(on: bool) -> void:
	if not _link_shown:
		_step_on = on
	_refresh_highlight_switch()
	if on:
		card.hide_where()
		show_highlight_requested.emit()
	else:
		hide_highlight_requested.emit()


func _set_highlight_state(on: bool, available: bool) -> void:
	_step_on = on and available
	_step_available = available
	_sync_highlight_switch()


## Allinea l'interruttore alla realtà senza rilanciare l'azione: con un riferimento
## acceso; mentre si rivede un passo spento e fermo; altrimenti com'è il passo corrente.
func _sync_highlight_switch() -> void:
	var reviewing := _review >= 0
	highlight_switch.set_pressed_no_signal(_link_shown or (_step_on and not reviewing))
	highlight_switch.disabled = not _link_shown and (reviewing or not _step_available)
	_refresh_highlight_switch()


func _refresh_ask_button() -> void:
	TutorStyle.icon_button(ask_button, ASK_ICONS, TutorLang.t(ASK_NEWS_TOOLTIP if _ask_news else ASK_TOOLTIP))
	for c in NEWS_COLORS:
		if _ask_news:
			ask_button.add_theme_color_override(c, palette.accent)
		else:
			ask_button.remove_theme_color_override(c)


func _refresh_highlight_switch() -> void:
	var on := highlight_switch.button_pressed
	TutorStyle.icon_button(highlight_switch, HIGHLIGHT_ON if on else HIGHLIGHT_OFF,
		TutorLang.t(HIGHLIGHT_ON_TIP if on else HIGHLIGHT_OFF_TIP))


func _show_where(reason: String, text: String) -> void:
	var texts := _highlight_texts.duplicate()
	if text.strip_edges() != "" and not texts.has(text.strip_edges()):
		texts.append(text.strip_edges())
	card.show_where(reason, texts)


func _index_of(step: Dictionary) -> int:
	if _state == null:
		return -1
	for i in _state.steps.size():
		if _state.steps[i].id == str(step.get("id", "")):
			return i
	return -1


## Passo senza dettaglio: durante l'attesa lo si sta preparando, altrimenti
## il dettaglio non è arrivato e si offrono *Riprova* e *Salta passo* (per non
## restare bloccati se Claude continua a produrre un passo non valido).
func _refresh_undetailed() -> void:
	if not _undetailed:
		return
	card.show_pending(TutorLang.t(PREPARING if _busy else NOT_DETAILED))
	_buttons.detail_retry.visible = not _busy
	_buttons.skip.visible = not _busy


## Stacca il contenuto dal bordo della finestra.
func _pad(inner: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, TutorStyle.px(palette, PADDING))
	m.add_child(inner)
	return m


static func has_detail(step: Dictionary) -> bool:
	return TutorialState.has_detail(step)


func _set_message(label: Label, text: String) -> void:
	label.text = text
	label.visible = text != ""


func _apply_busy() -> void:
	for id in _buttons:
		if id not in ALWAYS_ENABLED:
			_buttons[id].disabled = _busy


func _clear_step() -> void:
	_step_serial += 1
	_link_shown = false
	_undetailed = false
	_keep_feedback = false
	_has_highlights = false
	_highlight_texts = []
	_solution = {}
	_set_highlight_state(false, false)
	for d in [different_dialog, solution_dialog]:
		d.hide()
	card.clear()


func _reset_view() -> void:
	outline_box.visible = false
	outline_box.clear()
	close_review()
	_clear_step()
	_card_wanted = false
	_recap_wanted = false
	_refresh_cards()
	_set_message(message_label, "")
	_set_message(error_label, "")
	_set_export_message("")
	_buttons.retry.visible = false
	effort_label.visible = false
	show_usage(null)
