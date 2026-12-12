@tool
class_name TutorOutlineView
extends VBoxContainer
## Zona «Percorso» del pannello Tutor: la mappa del tutorial. Titolo, «Passo n di
## m» con una barra di avanzamento e l'elenco dei passi, ripiegato mentre c'è un
## passo da fare finché la persona non lo apre. I passi chiusi si cliccano (anche da
## tastiera) per rivederli. Solo vista: legge lo stato e basta.

## Un passo chiuso dell'elenco è stato scelto.
signal step_selected(index: int)
## *Esporta*: tutto il tutorial.
signal export_requested()

const CAPTION := "PERCORSO"
const PROGRESS := "Passo %d di %d"
const PROGRESS_DONE := "%d passi su %d chiusi"
const SHOW_STEPS := "Mostra tutti i passi"
const HIDE_STEPS := "Nascondi i passi"
## Con la freccia dell'editor il pulsante dice solo «Passi»; la frase intera è il tooltip.
const STEPS_SHORT := "Passi"
const REVIEW_TOOLTIP := "Rivedi questo passo"
## Segni delle righe: caratteri presenti in ogni font dell'editor. Lo stato si
## legge anche dalla nota o dal numero, non solo dal colore.
const DONE_MARK := "✓"
const CURRENT_MARK := "→"
const SKIPPED_MARK := "–"
const STATUS_NOTES := {"done_differently": " (fatto diversamente)", "skipped": " (saltato)", "seen": " (visto)"}

var caption := Label.new()
var export_button := Button.new()
var title := Label.new()
var progress_label := Label.new()
var progress_bar := ProgressBar.new()
var toggle := Button.new()
## Una riga per passo, con meta "tutor_row": done, done_differently, skipped, seen, current o future.
var list := VBoxContainer.new()

var _p: Dictionary
var _state = null
var _open := false


func _init(p := {}) -> void:
	caption.text = CAPTION
	for l in [caption, title, progress_label]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	export_button.text = TutorStyle.EXPORT_TEXT
	export_button.pressed.connect(export_requested.emit)
	var head := HBoxContainer.new()
	head.add_child(caption)
	head.add_child(export_button)
	for w in [head, title, progress_label]:
		add_child(w)
	progress_bar.show_percentage = false
	progress_bar.step = 1.0
	add_child(progress_bar)
	toggle.text = SHOW_STEPS
	toggle.flat = true
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.pressed.connect(_on_toggle)
	add_child(toggle)
	add_child(list)
	apply_style(p if not p.is_empty() else TutorStyle.palette())


func apply_style(p: Dictionary) -> void:
	_p = p
	TutorStyle.label(caption, p, "caption")
	TutorStyle.label(title, p, "title")
	TutorStyle.icon_button(export_button, TutorStyle.EXPORT_ICONS, "Esporta tutto il tutorial in un file")
	TutorStyle.label(progress_label, p, "dim")
	if _state != null:
		show_state(_state)


## `state`: un TutorialState (solo letto).
func show_state(state) -> void:
	_state = state
	title.text = state.title
	var total: int = state.steps.size()
	var closed := 0
	for s in state.steps:
		if s.status in TutorialState.CLOSED_STATUSES:
			closed += 1
	progress_label.text = PROGRESS % [state.current + 1, total] if not state.is_finished() \
		else PROGRESS_DONE % [closed, total]
	progress_bar.max_value = maxi(total, 1)
	progress_bar.value = closed
	_clear_rows()
	for i in total:
		list.add_child(_row(i, state.steps[i], i == state.current))
	_refresh_fold()


## Nessun tutorial: niente righe, e il prossimo torna ripiegato.
func clear() -> void:
	_state = null
	_open = false
	_clear_rows()


func _on_toggle() -> void:
	_open = not _open
	_refresh_fold()


func _refresh_fold() -> void:
	var active: bool = _state != null and not _state.is_finished()
	list.visible = _open or not active
	var label := HIDE_STEPS if list.visible else SHOW_STEPS
	toggle.icon = TutorStyle.editor_icon(["GuiTreeArrowDown"] if list.visible else ["GuiTreeArrowRight"])
	toggle.text = STEPS_SHORT if toggle.icon != null else label
	toggle.tooltip_text = label
	toggle.accessibility_name = label
	toggle.visible = active


func _clear_rows() -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()


## Fatto: ✓ verde e testo attenuato. Saltato o visto: con la nota. Corrente: → e
## titolo d'accento in grassetto su sfondo evidenziato. Futuro: «3.» attenuato.
func _row(i: int, s: Dictionary, current: bool) -> Control:
	var kind: String = "current" if current else ("future" if s.status == "pending" else s.status)
	var row := PanelContainer.new()
	row.set_meta("tutor_row", kind)
	var line := HBoxContainer.new()
	row.add_child(line)
	var mark := Label.new()
	mark.name = "Mark"
	mark.custom_minimum_size.x = TutorStyle.px(_p, 26)
	var text := Label.new()
	text.name = "Title"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 1
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.text = str(s.title) + STATUS_NOTES.get(kind, "")
	line.add_child(mark)
	line.add_child(text)
	TutorStyle.label(mark, _p, "dim")
	TutorStyle.label(text, _p, "dim")
	row.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	match kind:
		"current":
			mark.text = CURRENT_MARK
			for l in [mark, text]:
				l.add_theme_font_override("font", _p.bold)
				l.add_theme_color_override("font_color", _p.accent)
			row.add_theme_stylebox_override("panel", TutorStyle.box(_p, Color(_p.accent, 0.16), _p.accent, 3))
		"future":
			mark.text = "%d." % (i + 1)
		"skipped":
			mark.text = SKIPPED_MARK
		_:
			mark.text = DONE_MARK
			mark.add_theme_color_override("font_color", _p.success)
	if _state.is_closed(i):
		row.add_child(_open_button(i, text.text))
	return row


## Steso sopra la riga: il testo resta quello delle Label, il clic è del pulsante.
func _open_button(i: int, title_text: String) -> Button:
	var b := Button.new()
	b.name = "Open"
	b.tooltip_text = REVIEW_TOOLTIP
	b.accessibility_name = "%s: %s" % [REVIEW_TOOLTIP, title_text]
	TutorStyle.row_button(b, _p)
	b.pressed.connect(step_selected.emit.bind(i))
	return b
