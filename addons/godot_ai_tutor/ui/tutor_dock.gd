@tool
class_name TutorDock
extends VBoxContainer
## Pannello "Tutor". Mostra richiesta, scaletta, passo corrente, messaggi; non
## tocca il motore né l'editor: emette le intenzioni della persona come segnali
## e il plugin chiama i metodi `show_*` a partire dai segnali del motore.
## Nessun pulsante copia o inserisce la soluzione: la si ricopia a mano.

signal create_requested(text: String)
signal verify_requested()
signal observed_requested()
signal different_requested(description: String)
signal skip_requested()
signal hint_requested()
signal solution_requested()
signal retry_requested()
signal settings_requested()
signal hide_highlight_requested()
signal show_highlight_requested()
signal explore_toggled(on: bool)

const VERSION_WARNING := "Plugin provato con Godot 4.5: alcune evidenziazioni potrebbero mancare."
const LANGUAGE_WARNING := "L'editor non è in inglese: alcune evidenziazioni potrebbero mancare e le spiegazioni usano i nomi inglesi dell'interfaccia."
const TEXT_ONLY := "Evidenziazione non disponibile per questo passo: segui il testo."
const SOLUTION_CONFIRM := "Vuoi davvero vedere la soluzione? Provare ancora o chiedere un suggerimento ti insegna di più."
const REPLACE_CONFIRM := "C'è un tutorial in corso. Vuoi sostituirlo con quello nuovo? L'avanzamento attuale andrà perso."
const DIFFERENT_PROMPT := "Descrivi cosa hai fatto e perché (facoltativo)."
const NOT_DETAILED := "Questo passo non è ancora pronto."
const PREPARING := "Preparo il passo…"
const HIGHLIGHT_HIDDEN := "Hai nascosto l'evidenziazione: segui il testo."
const FINISHED := "Tutorial completato! Puoi scrivere una nuova richiesta."
const BUSY := "Attendi la risposta…"
const REQUEST_PLACEHOLDER := "Cosa vuoi imparare a fare? Es.: un personaggio 2D che muovo con le frecce"
const STATUS_MARKS := {"done": "✓", "done_differently": "≠", "skipped": "↷", "seen": "👁"}
const CURRENT_MARK := "•"
const KIND_BUTTONS := {
	"action": ["verify", "different", "skip"],
	"code": ["verify", "different", "skip", "hint", "solution"],
	"observe": ["observed", "skip"],
}
const FILE_ACTIONS := {"create": "da creare", "modify": "da modificare"}
const ERROR_COLOR := Color(1.0, 0.35, 0.35)
const WARNING_COLOR := Color(1.0, 0.78, 0.3)

var version_warning := Label.new()
var language_warning := Label.new()
var request_field := LineEdit.new()
var outline_label := Label.new()
var step_title := Label.new()
var explanation := RichTextLabel.new()
var code_info := Label.new()
var text_only_label := Label.new()
var hint_label := Label.new()
var solution_view := RichTextLabel.new()
var message_label := Label.new()
var error_label := Label.new()
var busy_label := Label.new()
var explore_switch := CheckButton.new()
var replace_dialog := ConfirmationDialog.new()
var solution_dialog := ConfirmationDialog.new()
var different_dialog := ConfirmationDialog.new()
var different_field := TextEdit.new()

var _buttons := {}
var _scroll := ScrollContainer.new()
var _content := VBoxContainer.new()
var _step_box := VBoxContainer.new()
var _step_buttons := HFlowContainer.new()
var _has_tutorial := false
var _busy := false
var _undetailed := false
var _has_highlights := false
# Cresce a ogni cambio di passo: una conferma aperta su un passo vecchio si ignora.
var _step_serial := 0
var _dialog_serial := -1


func _init() -> void:
	name = "Tutor"
	custom_minimum_size = Vector2(220, 0)
	var toolbar := HFlowContainer.new()
	explore_switch.text = "Cos'è questo?"
	explore_switch.toggled.connect(func(on: bool) -> void: explore_toggled.emit(on))
	toolbar.add_child(explore_switch)
	toolbar.add_child(_button("hide_highlight", "Nascondi evidenziazione", hide_highlight_requested.emit))
	toolbar.add_child(_button("settings", "Impostazioni", settings_requested.emit))
	add_child(toolbar)
	# Tutto il resto scorre: il pannello non impone la sua altezza all'editor.
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)
	add_child(_scroll)
	for w in [version_warning, language_warning]:
		_wrap(w)
		w.add_theme_color_override("font_color", WARNING_COLOR)
		w.visible = false
		_content.add_child(w)
	version_warning.text = VERSION_WARNING
	language_warning.text = LANGUAGE_WARNING

	request_field.placeholder_text = REQUEST_PLACEHOLDER
	request_field.text_submitted.connect(func(_t: String) -> void: _on_create_pressed())
	_content.add_child(request_field)
	_content.add_child(_button("create", "Crea tutorial", _on_create_pressed))
	_content.add_child(HSeparator.new())

	_wrap(outline_label)
	_content.add_child(outline_label)
	_build_step_box()
	_content.add_child(_step_box)

	for w in [message_label, error_label, busy_label]:
		_wrap(w)
		_content.add_child(w)
	error_label.add_theme_color_override("font_color", ERROR_COLOR)
	busy_label.text = BUSY
	_content.add_child(_button("retry", "Riprova", retry_requested.emit))
	_build_dialogs()
	_reset_view()


func _build_step_box() -> void:
	_wrap(step_title)
	_step_box.add_child(step_title)
	explanation.bbcode_enabled = false
	explanation.fit_content = true
	explanation.scroll_active = false
	_step_box.add_child(explanation)
	_wrap(code_info)
	_step_box.add_child(code_info)
	_wrap(text_only_label)
	text_only_label.add_theme_color_override("font_color", WARNING_COLOR)
	_step_box.add_child(text_only_label)
	_step_box.add_child(_button("show_highlight", "Mostra evidenziazione", _on_show_highlight_pressed))
	_step_box.add_child(_button("detail_retry", "Riprova", retry_requested.emit))
	_step_buttons.add_child(_button("verify", "Verifica", verify_requested.emit))
	_step_buttons.add_child(_button("observed", "Ho visto", observed_requested.emit))
	_step_buttons.add_child(_button("different", "L'ho fatto diversamente", _on_different_pressed))
	_step_buttons.add_child(_button("hint", "Suggerimento", hint_requested.emit))
	_step_buttons.add_child(_button("solution", "Mostra soluzione", _on_solution_pressed))
	_step_buttons.add_child(_button("skip", "Salta passo", skip_requested.emit))
	_step_box.add_child(_step_buttons)
	_wrap(hint_label)
	_step_box.add_child(hint_label)
	# Sola lettura e niente selezione: il testo della soluzione si ricopia a mano.
	solution_view.bbcode_enabled = false
	solution_view.selection_enabled = false
	solution_view.context_menu_enabled = false
	solution_view.custom_minimum_size = Vector2(0, 240)
	_step_box.add_child(solution_view)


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


## Pulsanti per id: create, settings, hide_highlight, retry, detail_retry,
## verify, observed, different, hint, solution, skip.
func get_button(id: String) -> Button:
	return _buttons[id]


# --- Called by the plugin ---


## Allinea l'interruttore "Cos'è questo?" (per esempio dopo `Esc`) senza
## emettere `explore_toggled`.
func set_explore(on: bool) -> void:
	explore_switch.set_pressed_no_signal(on)


func show_warnings(version_ok: bool, language_ok: bool) -> void:
	version_warning.visible = not version_ok
	language_warning.visible = not language_ok


## `state` è un TutorialState o null (nessun tutorial: stato vuoto).
func show_outline(state) -> void:
	if state == null:
		_has_tutorial = false
		_reset_view()
		return
	_has_tutorial = not state.is_finished()
	var lines := PackedStringArray([state.title])
	for i in state.steps.size():
		var s: Dictionary = state.steps[i]
		var mark: String = STATUS_MARKS.get(s.status, CURRENT_MARK if i == state.current else " ")
		lines.append("%s %s" % [mark, s.title])
	outline_label.text = "\n".join(lines)
	outline_label.visible = true
	if _has_tutorial:
		var current: Dictionary = state.current_step()
		if not has_detail(current):
			show_step(current)


## `step` è il Dictionary del passo del motore: lo si legge e basta.
func show_step(step: Dictionary) -> void:
	_clear_step()
	_step_box.visible = true
	step_title.text = str(step.get("title", ""))
	var detail: Variant = step.get("detail", {})
	if not has_detail(step):
		_undetailed = true
		_refresh_undetailed()
		_apply_busy()
		return
	explanation.text = str(detail.get("explanation", ""))
	var kind := str(detail.get("kind", ""))
	for id in KIND_BUTTONS.get(kind, ["skip"]):
		_buttons[id].visible = true
	var code: Variant = detail.get("code", {})
	if kind == "code" and code is Dictionary:
		var concepts: Variant = code.get("concepts", [])
		code_info.text = "Script: %s\nScopo: %s\nConcetti: %s" % [str(code.get("script_path", "")),
			str(code.get("goal", "")), ", ".join(PackedStringArray(concepts)) if concepts is Array else ""]
		code_info.visible = true
	var highlights: Variant = detail.get("highlights", [])
	_has_highlights = highlights is Array and not highlights.is_empty()
	if not _has_highlights:
		show_text_only()
	_apply_busy()


func set_busy(busy: bool) -> void:
	_busy = busy
	if busy:
		_set_message(error_label, "")
		_set_message(message_label, "")
		_buttons.retry.visible = false
	busy_label.visible = busy
	_refresh_undetailed()
	_apply_busy()


func show_feedback(text: String) -> void:
	_set_message(message_label, text)


func show_notice(text: String) -> void:
	_set_message(message_label, text)


func show_error(message: String) -> void:
	_set_message(error_label, message)
	_buttons.retry.visible = true


func show_hint(level: int, text: String) -> void:
	_set_message(hint_label, "Suggerimento %d di 3: %s" % [level, text])


func show_solution(data: Dictionary) -> void:
	var parts := PackedStringArray(["Soluzione da ricopiare a mano."])
	var files: Variant = data.get("files", [])
	for f in (files if files is Array else []):
		if not f is Dictionary:
			continue
		parts.append("— %s (%s)\nPerché: %s\n\n%s" % [str(f.get("path", "")),
			FILE_ACTIONS.get(str(f.get("action", "")), str(f.get("action", ""))),
			str(f.get("why", "")), str(f.get("content", ""))])
	var notes := str(data.get("notes", ""))
	if notes != "":
		parts.append("Note: " + notes)
	solution_view.text = "\n\n".join(parts)
	solution_view.visible = true


## L'evidenziazione non si può mostrare; `text` è il testo dell'evidenziazione.
func show_text_only(text := "") -> void:
	text_only_label.text = TEXT_ONLY if text == "" else TEXT_ONLY + "\n" + text
	text_only_label.visible = true


## La persona ha nascosto l'evidenziazione (pulsante o Esc): lo si dice e si
## offre di rimostrarla; `text` è il testo dell'evidenziazione tolta, se c'è.
func show_highlight_hidden(text := "") -> void:
	text_only_label.text = HIGHLIGHT_HIDDEN if text == "" else HIGHLIGHT_HIDDEN + "\n" + text
	text_only_label.visible = true
	_buttons.show_highlight.visible = _has_highlights


func show_finished() -> void:
	_has_tutorial = false
	_clear_step()
	_step_box.visible = false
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


func _on_solution_pressed() -> void:
	_dialog_serial = _step_serial
	solution_dialog.popup_centered()


func _on_show_highlight_pressed() -> void:
	_buttons.show_highlight.visible = false
	text_only_label.visible = false
	show_highlight_requested.emit()


## Passo senza dettaglio: durante l'attesa lo si sta preparando, altrimenti
## il dettaglio non è arrivato e si offrono *Riprova* e *Salta passo* (per non
## restare bloccati se Claude continua a produrre un passo non valido).
func _refresh_undetailed() -> void:
	if not _undetailed:
		return
	explanation.text = PREPARING if _busy else NOT_DETAILED
	_buttons.detail_retry.visible = not _busy
	_buttons.skip.visible = not _busy


## Stessa nozione del motore: un passo è dettagliato quando il dettaglio ha un `kind`.
static func has_detail(step: Dictionary) -> bool:
	var detail: Variant = step.get("detail", {})
	return detail is Dictionary and str(detail.get("kind", "")) != ""


func _set_message(label: Label, text: String) -> void:
	label.text = text
	label.visible = text != ""


func _apply_busy() -> void:
	for id in _buttons:
		if id not in ["settings", "hide_highlight", "show_highlight"]:
			_buttons[id].disabled = _busy


func _clear_step() -> void:
	_step_serial += 1
	_undetailed = false
	_has_highlights = false
	for d in [different_dialog, solution_dialog]:
		d.hide()
	_buttons.show_highlight.visible = false
	step_title.text = ""
	explanation.text = ""
	for b in _step_buttons.get_children():
		b.visible = false
	_buttons.detail_retry.visible = false
	for w in [code_info, text_only_label, hint_label, solution_view]:
		w.visible = false
	solution_view.text = ""
	hint_label.text = ""


func _reset_view() -> void:
	outline_label.text = ""
	outline_label.visible = false
	_clear_step()
	_step_box.visible = false
	_set_message(message_label, "")
	_set_message(error_label, "")
	_buttons.retry.visible = false
	busy_label.visible = _busy
