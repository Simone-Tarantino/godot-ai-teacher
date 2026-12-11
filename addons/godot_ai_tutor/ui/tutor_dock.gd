@tool
class_name TutorDock
extends VBoxContainer
## Pannello "Tutor". In alto una barra di icone: "Cos'è questo?", «Chiedi al
## tutor» (apre la sua finestra, TutorAskWindow, e si colora se lì c'è una
## risposta non vista), l'interruttore dell'evidenziazione e le impostazioni.
## Sotto: richiesta, «Percorso» (la mappa del tutorial: titolo, avanzamento,
## passi ripiegabili) e la scheda del passo corrente (TutorStepCard), poi i messaggi. Non tocca il motore né l'editor: emette le intenzioni della
## persona come segnali e il plugin chiama i metodi `show_*` a partire dai segnali
## del motore. Nessun pulsante copia o inserisce la soluzione: la si ricopia a mano.

signal create_requested(text: String)
signal verify_requested()
signal observed_requested()
signal different_requested(description: String)
## Riformulare il passo corrente; `comment` è già ripulito (vedi TutorPrompts.clean_comment).
signal rephrase_requested(comment: String)
signal skip_requested()
signal hint_requested()
signal solution_requested()
signal retry_requested()
signal settings_requested()
signal hide_highlight_requested()
signal show_highlight_requested()
signal explore_toggled(on: bool)
## L'icona «Chiedi al tutor»: aprire la finestra o portarla in primo piano.
signal ask_window_requested()
## Il pulsante di stop della barra (durante il video dell'editor la finestra è nascosta).
signal stop_recording_requested()

const VERSION_WARNING := "Plugin provato con Godot 4.5: alcune evidenziazioni potrebbero mancare."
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
const BUSY := "Attendi la risposta…"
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
var step_title: Label
var explanation: RichTextLabel
var code_info: Label
var hint_label: RichTextLabel
var solution_view: RichTextLabel
## Colori e font in uso (TutorStyle.palette()).
var palette: Dictionary
var message_label := Label.new()
var error_label := Label.new()
var busy_label := Label.new()
## "Cos'è questo?": un pulsante a interruttore (icona del punto di domanda, premuto quando è attivo).
var explore_switch := Button.new()
## Interruttore dell'evidenziazione del passo (barra in alto); disattivato se non c'è nulla da evidenziare.
var highlight_switch := Button.new()
var create_heading := Label.new()
var replace_dialog := ConfirmationDialog.new()
var solution_dialog := ConfirmationDialog.new()
var different_dialog := ConfirmationDialog.new()
var different_field := TextEdit.new()

var _buttons := {}
var _scroll := ScrollContainer.new()
var _content := VBoxContainer.new()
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
# Un riferimento di «Chiedi al tutor» è evidenziato; interruttore e riga di prima.
var _link_shown := false
var _before_link := {}
var _ask_news := false


func _init() -> void:
	name = "Tutor"
	custom_minimum_size = Vector2(220, 0)
	palette = TutorStyle.palette()
	explore_switch.text = "Cos'è questo?"
	explore_switch.toggle_mode = true
	explore_switch.toggled.connect(func(on: bool) -> void: explore_toggled.emit(on))
	toolbar.add_child(explore_switch)
	ask_button.text = ASK_TOOLTIP
	ask_button.pressed.connect(ask_window_requested.emit)
	_buttons["ask"] = ask_button
	toolbar.add_child(ask_button)
	record_stop_button.text = "Ferma la registrazione"
	record_stop_button.visible = false
	record_stop_button.pressed.connect(stop_recording_requested.emit)
	_buttons["record_stop"] = record_stop_button
	toolbar.add_child(record_stop_button)
	toolbar.add_child(VSeparator.new())
	highlight_switch.text = HIGHLIGHT_ON_TIP
	highlight_switch.toggle_mode = true
	highlight_switch.toggled.connect(_on_highlight_toggled)
	_buttons["highlight_toggle"] = highlight_switch
	toolbar.add_child(highlight_switch)
	toolbar.add_child(VSeparator.new())
	toolbar.add_child(_button("settings", "Impostazioni", settings_requested.emit))
	add_child(_pad(toolbar))
	# Tutto il resto scorre: il pannello non impone la sua altezza all'editor.
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_pad(_content))
	add_child(_scroll)
	_content.add_theme_constant_override("separation", TutorStyle.px(palette, 8))
	for w in [version_warning, language_warning]:
		_wrap(w)
		w.visible = false
		_content.add_child(w)
	version_warning.text = VERSION_WARNING
	language_warning.text = LANGUAGE_WARNING

	# Come «Chiedi al tutor»: titolo di sezione, poi campo e pulsante sulla stessa riga.
	create_heading.text = CREATE_HEADING
	var create_box := VBoxContainer.new()
	create_box.add_child(create_heading)
	request_field.placeholder_text = REQUEST_PLACEHOLDER
	request_field.text_submitted.connect(func(_t: String) -> void: _on_create_pressed())
	create_box.add_child(TutorStyle.field_row(request_field, [_button("create", "Crea tutorial", _on_create_pressed)]))
	_content.add_child(create_box)
	_content.add_child(HSeparator.new())

	outline_box = TutorOutlineView.new(palette)
	outline_title = outline_box.title
	progress_label = outline_box.progress_label
	progress_bar = outline_box.progress_bar
	outline_list = outline_box.list
	_buttons["outline_toggle"] = outline_box.toggle
	_content.add_child(outline_box)
	_build_card()
	_content.add_child(card)

	for w in [message_label, error_label, busy_label]:
		_wrap(w)
		_content.add_child(w)
	busy_label.text = BUSY
	_content.add_child(_button("retry", "Riprova", retry_requested.emit))
	_build_dialogs()
	_apply_style()
	_reset_view()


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


## Colori e font dal tema dell'editor (o di ripiego): vedi TutorStyle.
func _apply_style() -> void:
	for w in [version_warning, language_warning]:
		w.add_theme_color_override("font_color", palette.warning)
	error_label.add_theme_color_override("font_color", palette.error)
	TutorStyle.label(busy_label, palette, "dim")
	for id in TOOLBAR_ICONS:
		TutorStyle.icon_button(_buttons[id], TOOLBAR_ICONS[id])
	TutorStyle.icon_button(explore_switch, ["Help"], EXPLORE_TOOLTIP)
	TutorStyle.icon_button(record_stop_button, ["Stop"], record_stop_button.tooltip_text)
	_refresh_ask_button()
	TutorStyle.icon_with_text(_buttons.create, ["Add"])
	TutorStyle.label(create_heading, palette, "section")
	TutorStyle.primary_button(_buttons.create, palette)
	_refresh_highlight_switch()
	outline_box.apply_style(palette)
	card.apply_style(palette)


## Il tema dell'editor è cambiato (per esempio da scuro a chiaro): si rilegge.
func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and Engine.is_editor_hint() and card != null:
		palette = TutorStyle.palette()
		_apply_style()


func _build_dialogs() -> void:
	replace_dialog.title = "Nuovo tutorial"
	replace_dialog.dialog_text = REPLACE_CONFIRM
	replace_dialog.dialog_autowrap = true
	replace_dialog.confirmed.connect(_emit_create)
	solution_dialog.title = "Mostra soluzione"
	solution_dialog.dialog_text = SOLUTION_CONFIRM
	solution_dialog.dialog_autowrap = true
	solution_dialog.confirmed.connect(func() -> void:
		if _dialog_serial == _step_serial:
			solution_requested.emit())
	different_dialog.title = "L'ho fatto diversamente"
	var box := VBoxContainer.new()
	var prompt := Label.new()
	prompt.text = DIFFERENT_PROMPT
	box.add_child(prompt)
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


func _button(id: String, text: String, on_pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_pressed)
	_buttons[id] = b
	return b


func _wrap(label: Label) -> void:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 1


## Pulsanti per id: create, settings, highlight_toggle, ask, record_stop, retry, detail_retry,
## verify, observed, different, hint, solution, skip, outline_toggle,
## reword, reword_send.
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
	var tip := RECORD_STOP_TOOLTIP % ("%.1f" % seconds).replace(".", ",")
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
	_state = state
	_has_tutorial = not state.is_finished()
	outline_box.show_state(state)
	outline_box.visible = true
	if _has_tutorial:
		var current: Dictionary = state.current_step()
		if not has_detail(current):
			show_step(current)


## `step` è il Dictionary del passo del motore: lo si legge e basta.
func show_step(step: Dictionary) -> void:
	_clear_step()
	card.visible = true
	var index := _index_of(step)
	card.show_header(index, _state.steps.size() if index >= 0 else 0, str(step.get("title", "")),
		str(step.get("learn", "")))
	if not has_detail(step):
		_undetailed = true
		_refresh_undetailed()
		_apply_busy()
		return
	var detail: Dictionary = step.detail
	card.show_detail(detail)
	var highlights: Variant = detail.get("highlights", [])
	for h in (highlights if highlights is Array else []):
		if h is Dictionary and str(h.get("text", "")).strip_edges() != "":
			_highlight_texts.append(str(h.text).strip_edges())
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
	busy_label.visible = busy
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


func show_error(message: String) -> void:
	_set_message(error_label, message)
	_buttons.retry.visible = true


func show_hint(level: int, text: String) -> void:
	card.show_hint("Suggerimento %d di 3:" % level, text)


## BBCode: le spiegazioni passano da TutorText, il codice resta codice
## (monospazio, ogni `[` reso innocuo).
func show_solution(data: Dictionary) -> void:
	var parts := PackedStringArray(["[b]Soluzione da ricopiare a mano.[/b]"])
	var files: Variant = data.get("files", [])
	for f in (files if files is Array else []):
		if not f is Dictionary:
			continue
		parts.append("[b]— %s (%s)[/b]\n%s\n\n[code]%s[/code]" % [TutorText.escape(str(f.get("path", ""))),
			TutorText.escape(FILE_ACTIONS.get(str(f.get("action", "")), str(f.get("action", "")))),
			TutorText.lead("Perché:", str(f.get("why", ""))), TutorText.escape(str(f.get("content", "")))])
	var notes := str(data.get("notes", ""))
	if notes != "":
		parts.append(TutorText.lead("Note:", notes))
	card.show_solution("\n\n".join(parts))


## L'evidenziazione non si può mostrare; `text` è il testo dell'evidenziazione.
## La sezione «Dove guardare» elenca a parole le evidenziazioni del passo.
func show_text_only(text := "") -> void:
	_show_where(TEXT_ONLY, text)


## L'evidenziazione è stata tolta (pulsante o Esc): lo si dice e l'interruttore
## si spegne (senza emettere segnali); `text` è il testo di quella tolta, se c'è.
func show_highlight_hidden(text := "") -> void:
	_link_shown = false
	_set_highlight_state(false, _has_highlights)
	_show_where(HIGHLIGHT_HIDDEN, text)


## Un riferimento di «Chiedi al tutor» è evidenziato (al posto di quella del
## passo): l'interruttore si accende e resta attivo, anche senza tutorial, così
## lo si può togliere; la riga «Dove guardare» si nasconde. Nessun segnale.
## Interruttore e riga si ricordano com'erano, per rimetterli dopo.
func show_link_highlight() -> void:
	if not _link_shown:
		_link_shown = true
		_before_link = {"on": highlight_switch.button_pressed, "where": card.where_box.visible}
	card.hide_where()
	_set_highlight_state(true, true)


## Il riferimento è finito. `on`: l'evidenziazione del passo riparte (interruttore
## acceso, niente riga); altrimenti interruttore e riga tornano come prima del riferimento.
func end_link_highlight(on: bool) -> void:
	var before := _before_link if _link_shown else {"on": false, "where": false}
	_link_shown = false
	if on:
		_set_highlight_state(_has_highlights, _has_highlights)
		card.hide_where()
		return
	_set_highlight_state(bool(before.on) and _has_highlights, _has_highlights)
	card.where_box.visible = bool(before.where)


func show_finished() -> void:
	_has_tutorial = false
	_clear_step()
	card.visible = false
	_set_message(message_label, FINISHED)


# --- Internals ---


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
		create_requested.emit(text)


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
	_refresh_highlight_switch()
	if on:
		card.hide_where()
		show_highlight_requested.emit()
	else:
		hide_highlight_requested.emit()


## Allinea l'interruttore alla realtà senza rilanciare l'azione.
func _set_highlight_state(on: bool, available: bool) -> void:
	highlight_switch.set_pressed_no_signal(on and available)
	highlight_switch.disabled = not available
	_refresh_highlight_switch()


func _refresh_ask_button() -> void:
	TutorStyle.icon_button(ask_button, ASK_ICONS, ASK_NEWS_TOOLTIP if _ask_news else ASK_TOOLTIP)
	for c in NEWS_COLORS:
		if _ask_news:
			ask_button.add_theme_color_override(c, palette.accent)
		else:
			ask_button.remove_theme_color_override(c)


func _refresh_highlight_switch() -> void:
	var on := highlight_switch.button_pressed
	TutorStyle.icon_button(highlight_switch, HIGHLIGHT_ON if on else HIGHLIGHT_OFF,
		HIGHLIGHT_ON_TIP if on else HIGHLIGHT_OFF_TIP)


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
	card.show_pending(PREPARING if _busy else NOT_DETAILED)
	_buttons.detail_retry.visible = not _busy
	_buttons.skip.visible = not _busy


## Stessa nozione del motore: un passo è dettagliato quando il dettaglio ha un `kind`.
## Stacca il contenuto dal bordo della finestra.
func _pad(inner: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, TutorStyle.px(palette, PADDING))
	m.add_child(inner)
	return m


static func has_detail(step: Dictionary) -> bool:
	var detail: Variant = step.get("detail", {})
	return detail is Dictionary and str(detail.get("kind", "")) != ""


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
	_set_highlight_state(false, false)
	for d in [different_dialog, solution_dialog]:
		d.hide()
	card.clear()


func _reset_view() -> void:
	outline_box.visible = false
	outline_box.clear()
	_clear_step()
	card.visible = false
	_set_message(message_label, "")
	_set_message(error_label, "")
	_buttons.retry.visible = false
	busy_label.visible = _busy
