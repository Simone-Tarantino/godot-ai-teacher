@tool
class_name TutorStepCard
extends PanelContainer
## Scheda «Passo corrente»: cosa fare adesso, in sezioni distinte (Perché, Cosa
## fare, Codice da scrivere, Dove guardare), con il riscontro in un riquadro a
## parte e i pulsanti in ordine d'importanza. È solo una vista: i pulsanti li
## collega TutorDock, che decide quando sono visibili e attivi.
## Il testo del modello va in Label oppure, passato da TutorText (che rende
## innocuo ogni `[`), nei RichTextLabel con BBCode: grassetto, a capo, elenchi.

const KIND_BUTTONS := {
	"action": ["verify", "different", "skip"],
	"code": ["verify", "different", "skip", "hint", "solution"],
	"observe": ["observed", "skip"],
}
## Pulsanti solo icona (testo come tooltip) quando l'icona c'è. *L'ho fatto
## diversamente*, *Suggerimento* e *Mostra soluzione* restano testo: nessuna
## icona dell'editor li dice senza ambiguità.
const ICONS := {"skip": ["NextFrame"], "show_highlight": ["GuiVisibilityVisible"], "detail_retry": ["Reload"]}
## Ruolo di ogni pulsante: primary (azione principale, d'accento), secondary, least (piatto).
const ROLES := {"verify": "primary", "observed": "primary", "different": "secondary", "hint": "secondary",
	"solution": "secondary", "skip": "least"}
const WHY := "Perché"
const OLD_SECTION := "Spiegazione"
const TODO := "Cosa fare"
const CODE := "Codice da scrivere"
const WHERE := "Dove guardare"
const LEARN := "Cosa impari: %s"
const CAPTION := "PASSO %d DI %d"
const PASSED := "Fatto:"
const NOT_YET := "Non ancora:"

var caption := Label.new()
var title := Label.new()
var learn := Label.new()
var why_heading := Label.new()
## La riga di «Perché», con il pulsante a icona «Rigenera con un commento».
var why_row := HBoxContainer.new()
## Il commento facoltativo per riformulare il passo, con *Rigenera*.
var reword_box := HBoxContainer.new()
var reword_field := LineEdit.new()
var explanation := RichTextLabel.new()
var todo_heading := Label.new()
var instructions := VBoxContainer.new()
var code_heading := Label.new()
var code_info := Label.new()
var where_box := VBoxContainer.new()
var where_heading := Label.new()
var where_reason := Label.new()
var where_list := VBoxContainer.new()
var feedback_box := PanelContainer.new()
var feedback_label := RichTextLabel.new()
var hint_box := PanelContainer.new()
var hint_label := RichTextLabel.new()
var solution_view := RichTextLabel.new()
## Pulsanti per id: verify, observed, different, hint, solution, skip, show_highlight, detail_retry,
## reword (l'icona accanto a «Perché»), reword_send (*Rigenera*).
var buttons := {}

var _p: Dictionary
var _passed := false
var _actions := HFlowContainer.new()


## `p`: la tavolozza di TutorStyle.palette() (calcolata qui se manca).
func _init(p := {}) -> void:
	var col := VBoxContainer.new()
	add_child(col)
	for l in [caption, title, learn, why_heading, todo_heading, code_heading, code_info, where_heading,
			where_reason]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1
	for r in [explanation, feedback_label, hint_label]:
		TutorStyle.rich_block(r)
	why_heading.text = WHY
	todo_heading.text = TODO
	code_heading.text = CODE
	where_heading.text = WHERE
	why_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	why_row.add_child(why_heading)
	why_row.add_child(_make("reword", ""))
	reword_field.placeholder_text = TutorStyle.COMMENT_PLACEHOLDER
	reword_field.max_length = TutorPrompts.COMMENT_MAX
	reword_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reword_box.add_child(reword_field)
	reword_box.add_child(_make("reword_send", "Rigenera"))
	for w in [caption, title, learn, why_row, reword_box, explanation, todo_heading, instructions, code_heading,
			code_info]:
		col.add_child(w)
	for w in [where_heading, where_reason, where_list]:
		where_box.add_child(w)
	var show := _make("show_highlight", "Mostra evidenziazione")
	show.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	where_box.add_child(show)
	col.add_child(where_box)
	var retry := _make("detail_retry", "Riprova")
	retry.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(retry)
	feedback_box.add_child(feedback_label)
	col.add_child(feedback_box)
	for id in ["verify", "observed", "different", "hint", "solution", "skip"]:
		_actions.add_child(_make(id, {"verify": "Verifica", "observed": "Ho visto",
			"different": "L'ho fatto diversamente", "hint": "Suggerimento", "solution": "Mostra soluzione",
			"skip": "Salta passo"}[id]))
		buttons[id].set_meta("tutor_role", ROLES[id])
	buttons.skip.flat = true
	col.add_child(_actions)
	hint_box.add_child(hint_label)
	col.add_child(hint_box)
	# Sola lettura e niente selezione: il testo della soluzione si ricopia a mano.
	solution_view.bbcode_enabled = true
	solution_view.selection_enabled = false
	solution_view.context_menu_enabled = false
	solution_view.custom_minimum_size = Vector2(0, 240)
	col.add_child(solution_view)
	apply_style(p if not p.is_empty() else TutorStyle.palette())
	clear()


func _make(id: String, text: String) -> Button:
	var b := Button.new()
	b.text = text
	buttons[id] = b
	return b


func apply_style(p: Dictionary) -> void:
	_p = p
	add_theme_stylebox_override("panel", TutorStyle.box(p, p.card, p.accent, 14))
	(get_child(0) as VBoxContainer).add_theme_constant_override("separation", TutorStyle.px(p, 6))
	TutorStyle.label(caption, p, "caption")
	TutorStyle.label(title, p, "title")
	TutorStyle.label(learn, p, "caption")
	TutorStyle.label(explanation, p, "body")
	for h in [why_heading, todo_heading, code_heading, where_heading]:
		TutorStyle.label(h, p, "section")
	TutorStyle.label(solution_view, p, "body")
	instructions.add_theme_constant_override("separation", TutorStyle.px(p, 6))
	TutorStyle.label(code_info, p, "body")
	TutorStyle.label(where_reason, p, "caption")
	TutorStyle.label(feedback_label, p, "body")
	TutorStyle.label(hint_label, p, "body")
	for l in where_list.get_children():
		TutorStyle.label(l, p, "body")
	TutorStyle.number_rows(instructions, _p)
	hint_box.add_theme_stylebox_override("panel", TutorStyle.box(p, p.box, Color(p.accent, 0.6)))
	_style_feedback()
	TutorStyle.primary_button(buttons.verify, p)
	TutorStyle.primary_button(buttons.observed, p)
	TutorStyle.label(buttons.skip, p, "dim")
	TutorStyle.label(buttons.show_highlight, p, "small")
	TutorStyle.regen_button(buttons.reword)
	for id in ICONS:
		TutorStyle.icon_button(buttons[id], ICONS[id])
	for id in ["verify", "observed"]:
		TutorStyle.icon_with_text(buttons[id], ["ImportCheck"])
	TutorStyle.icon_with_text(buttons.reword_send, ["Reload"])


## Tutto nascosto e vuoto: la scheda torna pronta per un passo nuovo.
func clear() -> void:
	for w in [caption, learn, why_row, why_heading, explanation, todo_heading, instructions, code_heading, code_info,
			where_box, feedback_box, hint_box, solution_view]:
		w.visible = false
	for b in buttons.values():
		b.visible = false
	close_reword()
	title.text = ""
	explanation.text = ""
	hint_label.text = ""
	solution_view.text = ""
	_fill(instructions, [])
	_fill(where_list, [])


## `index` parte da 0; con `total` 0 la didascalia «PASSO n DI m» non compare.
func show_header(index: int, total: int, title_text: String, learn_text: String) -> void:
	caption.text = CAPTION % [index + 1, total]
	caption.visible = total > 0
	title.text = title_text
	learn.text = LEARN % learn_text
	learn.visible = learn_text.strip_edges() != ""


## Passo non ancora dettagliato: solo una riga di stato.
func show_pending(text: String) -> void:
	explanation.text = TutorText.escape(text)
	explanation.visible = true


## Il dettaglio del passo: sezioni e pulsanti del suo tipo. Un dettaglio salvato
## prima di `instructions` ha solo la spiegazione, in un'unica sezione.
func show_detail(detail: Dictionary) -> void:
	_show_wording(detail)
	buttons.reword.visible = why_heading.visible
	buttons.reword_send.visible = true
	var kind := str(detail.get("kind", ""))
	for id in KIND_BUTTONS.get(kind, ["skip"]):
		buttons[id].visible = true
	var code: Variant = detail.get("code", {})
	if kind == "code" and code is Dictionary:
		var concepts: Variant = code.get("concepts", [])
		code_info.text = "Script: %s\nScopo: %s\nConcetti: %s" % [str(code.get("script_path", "")),
			str(code.get("goal", "")), ", ".join(PackedStringArray(concepts)) if concepts is Array else ""]
		code_info.visible = true
		code_heading.visible = true


## Il passo riformulato: cambiano solo «Perché» e «Cosa fare»; riscontro,
## suggerimento, soluzione e «Dove guardare» restano come sono. Il campo si chiude.
func show_wording(detail: Dictionary) -> void:
	_show_wording(detail)
	buttons.reword.visible = why_heading.visible
	close_reword()


## L'icona accanto a «Perché» apre o chiude il campo del commento.
func toggle_reword() -> void:
	reword_box.visible = not reword_box.visible
	if reword_box.visible and reword_field.is_inside_tree():
		reword_field.grab_focus()


func close_reword() -> void:
	reword_box.visible = false
	reword_field.text = ""


func _show_wording(detail: Dictionary) -> void:
	var steps: Variant = detail.get("instructions", [])
	var actions: Array = []
	for a in (steps if steps is Array else []):
		if str(a).strip_edges() != "":
			actions.append(str(a).strip_edges())
	explanation.text = TutorText.to_bbcode(str(detail.get("explanation", "")))
	explanation.visible = explanation.text != ""
	why_heading.text = WHY if not actions.is_empty() else OLD_SECTION
	why_heading.visible = explanation.visible
	why_row.visible = why_heading.visible
	for c in instructions.get_children():
		instructions.remove_child(c)
		c.queue_free()
	for a in actions:
		var r := TutorStyle.rich_block(RichTextLabel.new())
		r.set_meta(TutorStyle.ACTION_META, a)
		instructions.add_child(r)
	TutorStyle.number_rows(instructions, _p)
	todo_heading.visible = not actions.is_empty()
	instructions.visible = todo_heading.visible


## «Dove guardare»: il motivo in piccolo, poi i testi delle evidenziazioni come elenco.
func show_where(reason: String, texts: Array, can_show: bool) -> void:
	where_reason.text = reason
	var bullets: Array = []
	for t in texts:
		bullets.append("• " + str(t))
	_fill(where_list, bullets)
	where_list.visible = not bullets.is_empty()
	buttons.show_highlight.visible = can_show
	where_box.visible = true


func hide_where() -> void:
	where_box.visible = false
	buttons.show_highlight.visible = false


func show_feedback(text: String, passed: bool) -> void:
	_passed = passed
	feedback_label.text = TutorText.lead(PASSED if passed else NOT_YET, text)
	_style_feedback()
	feedback_box.visible = text != ""


func clear_feedback() -> void:
	feedback_label.text = ""
	feedback_box.visible = false


## `lead` («Suggerimento 1 di 3:») in grassetto, poi il testo di Claude.
func show_hint(lead: String, text: String) -> void:
	hint_label.text = TutorText.lead(lead, text) if text != "" else ""
	hint_box.visible = text != ""


func show_solution(text: String) -> void:
	solution_view.text = text
	solution_view.visible = true


func _style_feedback() -> void:
	var color: Color = _p.success if _passed else _p.warning
	feedback_box.add_theme_stylebox_override("panel", TutorStyle.box(_p, (_p.card as Color).lerp(color, 0.14), color))


## Sostituisce le righe di `box` con una Label per testo.
func _fill(box: VBoxContainer, texts: Array) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	for t in texts:
		var l := Label.new()
		l.text = t
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1
		TutorStyle.label(l, _p, "body")
		box.add_child(l)
