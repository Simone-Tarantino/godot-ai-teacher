@tool
class_name TutorStepCard
extends PanelContainer
## Scheda «Passo corrente»: cosa fare adesso, in sezioni distinte (Perché, Cosa
## fare, Codice da scrivere, Dove guardare), con il riscontro in un riquadro a
## parte e i pulsanti in ordine d'importanza. Con `show_review` la stessa scheda mostra un
## passo chiuso in sola lettura, senza nessuno di quei pulsanti. È solo una vista: i pulsanti li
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
const ICONS := {"skip": ["NextFrame"], "detail_retry": ["Reload"]}
## Ruolo di ogni pulsante: primary (azione principale, d'accento), secondary, least (piatto).
const ROLES := {"verify": "primary", "observed": "primary", "different": "secondary", "hint": "secondary",
	"solution": "secondary", "skip": "least"}
const WHY := TutorialDocument.WHY
const OLD_SECTION := TutorialDocument.OLD_SECTION
const TODO := TutorialDocument.TODO
const CODE := TutorialDocument.CODE
const WHERE := TutorialDocument.WHERE
const LEARN := "Cosa impari: %s"
const CAPTION := "PASSO %d DI %d"
const REVIEW := "Stai rivedendo un passo passato. Stato: %s."
const BACK := "Torna al passo corrente"
## A tutorial finito non c'è un passo corrente a cui tornare.
const BACK_FINISHED := "Chiudi il passo"
## Il testo dei pulsanti (*reword* ha quello di TutorStyle.regen_button).
const BUTTON_TEXTS := {"verify": "Verifica", "observed": "Ho visto", "different": "L'ho fatto diversamente",
	"hint": "Suggerimento", "solution": "Mostra soluzione", "skip": "Salta passo", "detail_retry": "Riprova",
	"reword_send": "Rigenera"}
const PASSED := "Fatto:"
const NOT_YET := "Non ancora:"

var caption := Label.new()
## La riga della didascalia, con le frecce per sfogliare i passi già chiusi.
var nav_row := HBoxContainer.new()
var prev_button := Button.new()
var next_button := Button.new()
## Esporta il passo mostrato (corrente o rivisto).
var export_button := Button.new()
## Solo per un passo rivisto: che è passato e com'è finito, cosa è successo intanto, il ritorno.
var review_box := VBoxContainer.new()
var review_label := Label.new()
var review_note := Label.new()
var back_button := Button.new()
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
## Pulsanti per id: verify, observed, different, hint, solution, skip, detail_retry,
## reword (l'icona accanto a «Perché»), reword_send (*Rigenera*).
var buttons := {}

var _p: Dictionary
var _passed := false
var _reviewing := false
var _actions := HFlowContainer.new()
# Ciò che è mostrato, per riscriverlo quando cambia la lingua.
var _header: Array = []
var _detail := {}
var _feedback := ""
var _hint: Array = []


## `p`: la tavolozza di TutorStyle.palette() (calcolata qui se manca).
func _init(p := {}) -> void:
	var col := VBoxContainer.new()
	add_child(col)
	for l in [caption, title, learn, why_heading, todo_heading, code_heading, code_info, where_heading,
			where_reason, review_label, review_note]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1
	for r in [explanation, feedback_label, hint_label]:
		TutorStyle.rich_block(r)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w in [caption, prev_button, next_button, export_button]:
		nav_row.add_child(w)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for w in [review_label, review_note, back_button]:
		review_box.add_child(w)
	why_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	why_row.add_child(why_heading)
	why_row.add_child(_make("reword"))
	reword_field.max_length = TutorPrompts.COMMENT_MAX
	reword_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reword_box.add_child(reword_field)
	reword_box.add_child(_make("reword_send"))
	for w in [nav_row, review_box, title, learn, why_row, reword_box, explanation, todo_heading, instructions, code_heading,
			code_info]:
		col.add_child(w)
	for w in [where_heading, where_reason, where_list]:
		where_box.add_child(w)
	col.add_child(where_box)
	var retry := _make("detail_retry")
	retry.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(retry)
	feedback_box.add_child(feedback_label)
	col.add_child(feedback_box)
	for id in ["verify", "observed", "different", "hint", "solution", "skip"]:
		_actions.add_child(_make(id))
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
	_set_texts()
	apply_style(p if not p.is_empty() else TutorStyle.palette())
	clear()


func _make(id: String) -> Button:
	var b := Button.new()
	buttons[id] = b
	return b


## I testi fissi, nella lingua in uso. «Perché» e il ritorno dipendono dal passo: li riscrive chi li mostra.
func _set_texts() -> void:
	TutorStyle.set_text(prev_button, TutorLang.t("Precedente"))
	TutorStyle.set_text(next_button, TutorLang.t("Successivo"))
	TutorStyle.set_text(export_button, TutorLang.t(TutorStyle.EXPORT_TEXT))
	back_button.text = TutorLang.t(BACK)
	why_heading.text = TutorLang.t(WHY)
	todo_heading.text = TutorLang.t(TODO)
	code_heading.text = TutorLang.t(CODE)
	where_heading.text = TutorLang.t(WHERE)
	reword_field.placeholder_text = TutorLang.t(TutorStyle.COMMENT_PLACEHOLDER)
	for id in BUTTON_TEXTS:
		TutorStyle.set_text(buttons[id], TutorLang.t(BUTTON_TEXTS[id]))


## La lingua è cambiata: titoli, pulsanti, didascalie e messaggi del plugin. I testi del
## passo restano nella lingua in cui il modello li ha scritti.
func retranslate() -> void:
	_set_texts()
	apply_style(_p)
	if not _header.is_empty():
		show_header.callv(_header)
	if why_heading.visible:
		_set_why_heading()
	_set_code_info()
	where_reason.text = TutorLang.again(where_reason.text)
	if feedback_box.visible:
		show_feedback(TutorLang.again(_feedback), _passed)
	if hint_box.visible:
		show_hint(TutorLang.again(_hint[0]), _hint[1])


func apply_style(p: Dictionary) -> void:
	_p = p
	_style_panel()
	TutorStyle.label(review_label, p, "heading")
	TutorStyle.label(review_note, p, "body")
	TutorStyle.icon_button(prev_button, ["Back"], TutorLang.t("Passo precedente"))
	TutorStyle.icon_button(next_button, ["Forward"], TutorLang.t("Passo successivo"))
	TutorStyle.icon_button(export_button, TutorStyle.EXPORT_ICONS, TutorLang.t("Esporta questo passo in un file"))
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
	TutorStyle.tip_box(hint_box, p)
	_style_feedback()
	TutorStyle.primary_button(buttons.verify, p)
	TutorStyle.primary_button(buttons.observed, p)
	TutorStyle.label(buttons.skip, p, "dim")
	TutorStyle.regen_button(buttons.reword)
	for id in ICONS:
		TutorStyle.icon_button(buttons[id], ICONS[id])
	for id in ["verify", "observed"]:
		TutorStyle.icon_with_text(buttons[id], ["ImportCheck"])
	TutorStyle.icon_with_text(buttons.reword_send, ["Reload"])


## Tutto nascosto e vuoto: la scheda torna pronta per un passo nuovo.
func clear() -> void:
	_reviewing = false
	_header = []
	_detail = {}
	_style_panel()
	for w in [nav_row, review_box, learn, why_row, why_heading, explanation, todo_heading, instructions, code_heading, code_info,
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
	_header = [index, total, title_text, learn_text]
	caption.text = TutorLang.t(CAPTION) % [index + 1, total]
	for w in [caption, prev_button, next_button]:
		w.visible = total > 0
	nav_row.visible = total > 0
	title.text = title_text
	learn.text = TutorLang.t(LEARN) % learn_text
	learn.visible = learn_text.strip_edges() != ""


## Le frecce: si sfogliano solo i passi già chiusi (e da lì si torna a quello corrente).
func set_nav(has_prev: bool, has_next: bool) -> void:
	prev_button.disabled = not has_prev
	next_button.disabled = not has_next


## Un passo chiuso, in sola lettura: nessun pulsante di `buttons`. Senza dettaglio
## restano titolo e «Cosa impari».
func show_review(step: Dictionary, index: int, total: int) -> void:
	clear()
	_reviewing = true
	_style_panel()
	show_header(index, total, str(step.get("title", "")), str(step.get("learn", "")))
	review_label.text = TutorLang.t(REVIEW) % TutorialState.status_label(str(step.get("status", ""))).to_lower()
	review_box.visible = true
	if not TutorialState.has_detail(step):
		return
	_show_wording(step.detail)
	_show_code(step.detail)
	var texts := TutorialState.highlight_texts(step)
	if not texts.is_empty():
		show_where("", texts)


## Sotto lo stato del passo rivisto: cosa è successo intanto ("" = niente) e il
## testo del ritorno, che a tutorial finito è diverso.
func set_review_note(text: String, finished: bool) -> void:
	review_note.text = text
	review_note.visible = text != ""
	back_button.text = TutorLang.t(BACK_FINISHED if finished else BACK)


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
	_show_code(detail)


func _show_code(detail: Dictionary) -> void:
	_detail = detail
	_set_code_info()


func _set_code_info() -> void:
	var code: Variant = _detail.get("code", {})
	if str(_detail.get("kind", "")) == "code" and code is Dictionary:
		var concepts: Variant = code.get("concepts", [])
		code_info.text = TutorLang.t("Script: %s\nScopo: %s\nConcetti: %s") % [str(code.get("script_path", "")),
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
	_set_why_heading()


## Un dettaglio vecchio, senza azioni, ha un'unica sezione.
func _set_why_heading() -> void:
	why_heading.text = TutorLang.t(WHY if instructions.get_child_count() > 0 else OLD_SECTION)


## «Dove guardare»: il motivo in piccolo, poi i testi delle evidenziazioni come elenco.
func show_where(reason: String, texts: Array) -> void:
	where_reason.text = reason
	where_reason.visible = reason != ""
	var bullets: Array = []
	for t in texts:
		bullets.append("• " + str(t))
	_fill(where_list, bullets)
	where_list.visible = not bullets.is_empty()
	where_box.visible = true


func hide_where() -> void:
	where_box.visible = false


func show_feedback(text: String, passed: bool) -> void:
	_passed = passed
	_feedback = text
	feedback_label.text = TutorText.lead(TutorLang.t(PASSED if passed else NOT_YET), text)
	_style_feedback()
	feedback_box.visible = text != ""


func clear_feedback() -> void:
	feedback_label.text = ""
	feedback_box.visible = false


## `lead` («Suggerimento 1 di 3:») in grassetto, poi il testo di Claude.
func show_hint(lead: String, text: String) -> void:
	_hint = [lead, text]
	hint_label.text = TutorText.lead(lead, text) if text != "" else ""
	hint_box.visible = text != ""


func show_solution(text: String) -> void:
	solution_view.text = text
	solution_view.visible = true


## Il bordo della scheda: d'accento per il passo corrente, attenuato per uno passato.
func _style_panel() -> void:
	TutorStyle.card(self, get_child(0) as VBoxContainer, _p)
	if _reviewing:
		add_theme_stylebox_override("panel", TutorStyle.box(_p, _p.card, _p.dim, TutorStyle.CARD_MARGIN))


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
