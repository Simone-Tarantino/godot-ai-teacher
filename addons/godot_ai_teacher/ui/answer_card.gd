@tool
class_name TutorAnswerCard
extends PanelContainer
## Una risposta del tutor nella chat di «Chiedi al tutor», con la grafica della
## scheda del passo (TutorStyle.card): didascalia, titolo, frase e punti, «Prova:»
## in un riquadro unico con il bordo d'accento, riga del riferimento non
## evidenziabile. Un solo sfondo per blocco: i testi (RichTextLabel) non ne hanno
## uno proprio (TutorStyle.rich_block). Gli elementi dell'editor nominati come
## `[[id|testo]]` sono link (TutorText): cliccati emettono `meta_clicked(id)` e
## chi la contiene controlla l'id.

signal meta_clicked(meta: Variant)

const CAPTION := "RISPOSTA DEL TUTOR"

var col := VBoxContainer.new()
var caption := Label.new()
var title := Label.new()
## Frase e punti della risposta (BBCode di TutorText, con i link).
var body := RichTextLabel.new()
## «Prova:», in un riquadro come il suggerimento del passo.
var try_box := PanelContainer.new()
var try_label := RichTextLabel.new()
## Una riga che dice perché un riferimento cliccato non si può evidenziare.
var link_note := Label.new()
## La risposta mostrata (si ridisegna al cambio di tema).
var data := {}


func _init() -> void:
	caption.text = TutorLang.t(CAPTION)
	for l in [caption, title, link_note]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1
	for r in [body, try_label]:
		TutorStyle.rich_block(r)
		r.meta_underlined = true
		r.hint_underlined = false  # Il link è già sottolineato: niente seconda riga tratteggiata.
		r.meta_clicked.connect(func(m: Variant) -> void: meta_clicked.emit(m))
	col.add_child(caption)
	col.add_child(title)
	col.add_child(body)
	try_box.add_child(try_label)
	col.add_child(try_box)
	col.add_child(link_note)
	add_child(col)
	link_note.visible = false


## `p`: la tavolozza; `links`: gli id e il colore dei link (TutorAskBox.links()).
func apply_style(p: Dictionary, links: Dictionary) -> void:
	TutorStyle.card(self, col, p)
	TutorStyle.label(caption, p, "caption")
	TutorStyle.label(title, p, "title")
	TutorStyle.label(body, p, "body")
	TutorStyle.label(try_label, p, "body")
	TutorStyle.label(link_note, p, "caption")
	TutorStyle.tip_box(try_box, p)
	if not data.is_empty():
		show_data(data, links)


func show_data(d: Dictionary, links: Dictionary) -> void:
	data = d.duplicate(true)
	var parts := TutorText.explain_parts(data, links)
	title.text = parts.title
	title.visible = parts.title != ""
	body.text = parts.body
	body.visible = parts.body != ""
	try_label.text = parts.try_it
	try_box.visible = parts.try_it != ""


## La lingua è cambiata; dopo serve `apply_style`, che ridisegna la risposta.
func retranslate() -> void:
	caption.text = TutorLang.t(CAPTION)
	link_note.text = TutorLang.again(link_note.text)


func show_link_note(text: String) -> void:
	link_note.text = text
	link_note.visible = text != ""
