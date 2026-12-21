@tool
class_name TutorRecapView
extends PanelContainer
## La fine del tutorial: «Cosa hai imparato» (il «Cosa impari» dei passi completati, senza chiamare il
## modello), i passi saltati a parte, e una sfida facoltativa: un piccolo esercizio senza istruzioni,
## che si chiede e si verifica con un pulsante. È solo una vista: i pulsanti li collega TutorDock.
## Il testo del modello passa da TutorText.

const LEARNED := "Cosa hai imparato"
const SKIPPED := "Passi saltati"
const CHALLENGE := "Sfida facoltativa"
const CHALLENGE_NOTE := "Un piccolo esercizio sul tuo progetto, senza istruzioni, per usare di nuovo quello che hai imparato."
const DONE_WHEN := "È fatta quando:"
const PROPOSE := "Proponi una sfida"
const PROPOSE_AGAIN := "Proponi un'altra sfida"
const CHECK := "Verifica"
const PASSED := TutorStepCard.PASSED
const NOT_YET := TutorStepCard.NOT_YET

var learned_heading := Label.new()
var learned := RichTextLabel.new()
var skipped_heading := Label.new()
var skipped := RichTextLabel.new()
var challenge_heading := Label.new()
var challenge_note := Label.new()
var challenge_title := Label.new()
var challenge_text := RichTextLabel.new()
var feedback_box := PanelContainer.new()
var feedback_label := RichTextLabel.new()
var verify_button := Button.new()
var propose_button := Button.new()

var _p: Dictionary
var _challenge := {}
var _feedback := ""
var _judged := false
var _passed := false


func _init(p := {}) -> void:
	var col := VBoxContainer.new()
	add_child(col)
	for l in [learned_heading, skipped_heading, challenge_heading, challenge_note, challenge_title]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1
	for r in [learned, skipped, challenge_text, feedback_label]:
		TutorStyle.rich_block(r)
	feedback_box.add_child(feedback_label)
	var row := HFlowContainer.new()
	row.add_child(verify_button)
	row.add_child(propose_button)
	for w in [learned_heading, learned, skipped_heading, skipped, challenge_heading, challenge_note, challenge_title,
			challenge_text, feedback_box, row]:
		col.add_child(w)
	apply_style(p if not p.is_empty() else TutorStyle.palette())
	show_challenge({})


func apply_style(p: Dictionary) -> void:
	_p = p
	TutorStyle.card(self, get_child(0), p)
	for h in [learned_heading, skipped_heading, challenge_heading]:
		TutorStyle.label(h, p, "section")
	TutorStyle.label(challenge_title, p, "heading")
	TutorStyle.label(challenge_note, p, "caption")
	for b in [learned, skipped, challenge_text, feedback_label]:
		TutorStyle.label(b, p, "body")
	TutorStyle.primary_button(verify_button, p)
	_style_feedback()


func retranslate() -> void:
	learned_heading.text = TutorLang.t(LEARNED)
	skipped_heading.text = TutorLang.t(SKIPPED)
	challenge_heading.text = TutorLang.t(CHALLENGE)
	challenge_note.text = TutorLang.t(CHALLENGE_NOTE)
	verify_button.text = TutorLang.t(CHECK)
	_render_challenge()
	_render_feedback()


## `state`: il TutorialState finito (solo letto). Una sfida mostrata prima sparisce.
func show_recap(state: TutorialState) -> void:
	var done: Array[String] = []
	var left: Array[String] = []
	for s in state.steps:
		if s.status == "skipped":
			left.append(_line(s.title))
		elif TutorialState.CLOSED_STATUSES.has(s.status):
			done.append(_line(s.learn if s.learn.strip_edges() != "" else s.title))
	_fill(learned_heading, learned, done)
	_fill(skipped_heading, skipped, left)
	show_challenge({})


## `data`: {"title", "goal", "done_when"} (StepSchema.challenge_schema); {} = nessuna sfida.
func show_challenge(data: Dictionary) -> void:
	_challenge = data
	_feedback = ""
	_judged = false
	_passed = false
	retranslate()


## Il giudizio del modello sulla sfida. Riuscita: non c'è più niente da verificare.
func show_feedback(text: String, passed: bool) -> void:
	_feedback = text
	_judged = true
	_passed = passed
	_style_feedback()
	_render_challenge()
	_render_feedback()


func _render_challenge() -> void:
	var on := not _challenge.is_empty()
	challenge_note.visible = not on
	challenge_title.visible = on
	challenge_text.visible = on
	verify_button.visible = on and not _passed
	propose_button.text = TutorLang.t(PROPOSE_AGAIN if on else PROPOSE)
	if not on:
		challenge_title.text = ""
		challenge_text.text = ""
		return
	challenge_title.text = str(_challenge.get("title", "")).replace("**", "")
	var text := TutorText.to_bbcode(str(_challenge.get("goal", "")))
	var criteria: Variant = _challenge.get("done_when", [])
	if criteria is Array and not criteria.is_empty():
		text += "\n\n" + TutorText.lead(TutorLang.t(DONE_WHEN), "") + "\n" \
			+ TutorText.to_bbcode("\n".join(criteria.map(func(c: Variant) -> String: return "- " + _line(str(c)))))
	challenge_text.text = text


func _render_feedback() -> void:
	feedback_box.visible = _judged
	feedback_label.text = TutorText.lead(TutorLang.t(PASSED if _passed else NOT_YET), _feedback) if feedback_box.visible else ""


func _style_feedback() -> void:
	var color: Color = _p.success if _passed else _p.warning
	feedback_box.add_theme_stylebox_override("panel", TutorStyle.box(_p, (_p.card as Color).lerp(color, 0.14), color))


static func _fill(heading: Label, block: RichTextLabel, lines: Array[String]) -> void:
	heading.visible = not lines.is_empty()
	block.visible = not lines.is_empty()
	block.text = TutorText.to_bbcode("- " + "\n- ".join(lines)) if block.visible else ""


## Una voce di elenco sta su una riga.
static func _line(text: String) -> String:
	return " ".join(text.split("\n", false)).strip_edges()
