@tool
class_name TutorStyle
extends RefCounted
## Colori e font del pannello Tutor. Nell'editor vengono dal suo tema (colore
## d'accento, font in grassetto, colori di base e di stato), così il pannello
## segue il tema chiaro o scuro; fuori dall'editor (test, avvii con `-s`) si usano
## le costanti qui sotto. Solo override di tema: niente immagini né emoji.

const FALLBACK := {
	"accent": Color(0.44, 0.73, 0.98),
	"success": Color(0.45, 0.86, 0.5),
	"warning": Color(1.0, 0.78, 0.3),
	"error": Color(1.0, 0.35, 0.35),
	"text": Color(0.88, 0.89, 0.91),
	"base": Color(0.13, 0.15, 0.18),
	"card": Color(0.1, 0.11, 0.14),
}
## Chiave della tavolozza -> nome del colore nel tipo "Editor" del tema dell'editor.
const EDITOR_COLORS := {
	"accent": "accent_color", "success": "success_color", "warning": "warning_color",
	"error": "error_color", "text": "font_color", "base": "base_color", "card": "dark_color_1",
}
const TITLE_SCALE := 1.25
const SMALL_SCALE := 0.85
const SECTION_SCALE := 1.1
## Spazio in più tra le righe dei testi lunghi (RichTextLabel), per scorrerli meglio.
const LINE_GAP := 3.0
## Spazio in più tra un capoverso e l'altro, e tra le voci di un elenco.
const PARAGRAPH_GAP := 8.0
## Quanto il testo attenuato si avvicina allo sfondo: abbastanza per distinguerlo,
## non tanto da perdere contrasto (circa 6:1 sul tema scuro predefinito).
const DIM_MIX := 0.32
const REGEN_TOOLTIP := "Rigenera con un commento"
const REGEN_FALLBACK := "Rigenera"
## Icone dell'editor per «Rigenera con un commento» (la matita: riscrivere), in ordine di preferenza.
const REGEN_ICONS := ["Edit"]
## Pulsanti che salvano un passo o il tutorial in un file.
const EXPORT_TEXT := "Esporta"
const EXPORT_ICONS := ["Save"]
## Lato minimo di un pulsante solo icona (moltiplicato per la scala dell'editor).
const ICON_SIZE := 28.0
## Il testo originale di un pulsante a icona (tooltip e testo di ripiego).
const ICON_META := "tutor_label"

## Il tema da cui prendere le icone: null = quello dell'editor (fuori dall'editor nessuna).
## Solo per i test, che passano un tema finto; è una risorsa, mai una Callable.
static var icon_theme: Theme = null
const ACTION_META := "tutor_action"
## Margine interno e spazio tra le righe delle schede (TutorStyle.card).
const CARD_MARGIN := 14.0
const CARD_GAP := 6.0
const COMMENT_PLACEHOLDER := "Cosa non ti è chiaro? (facoltativo)"


## Tavolozza: colori (accent, success, warning, error, text, base, card, dim, box,
## on_accent), "bold" (Font), "size" (dimensione del testo normale), "scale".
static func palette() -> Dictionary:
	var p := FALLBACK.duplicate()
	p["bold"] = null
	p["size"] = ThemeDB.fallback_font_size
	p["scale"] = 1.0
	var theme: Theme = _editor_theme()
	if theme != null:
		for key in EDITOR_COLORS:
			if theme.has_color(EDITOR_COLORS[key], "Editor"):
				p[key] = theme.get_color(EDITOR_COLORS[key], "Editor")
		if not theme.has_color("font_color", "Editor") and theme.has_color("font_color", "Label"):
			p["text"] = theme.get_color("font_color", "Label")
		if theme.has_font("bold", "EditorFonts"):
			p["bold"] = theme.get_font("bold", "EditorFonts")
		if theme.has_font_size("main_size", "EditorFonts"):
			p["size"] = theme.get_font_size("main_size", "EditorFonts")
		p["scale"] = EditorInterface.get_editor_scale()
	if p["bold"] == null:
		var bold := FontVariation.new()
		bold.base_font = ThemeDB.fallback_font
		bold.variation_embolden = 0.8
		p["bold"] = bold
	var text: Color = p["text"]
	p["dim"] = text.lerp(p["card"], DIM_MIX)
	p["box"] = (p["card"] as Color).lerp(text, 0.06)
	p["on_accent"] = Color(0.08, 0.09, 0.11) if (p["accent"] as Color).get_luminance() > 0.5 else Color.WHITE
	return p


static func _editor_theme() -> Theme:
	if not Engine.is_editor_hint():
		return null
	return EditorInterface.get_editor_theme()


static func px(p: Dictionary, value: float) -> int:
	return roundi(value * float(p["scale"]))


## Ruoli del testo: title (grassetto, più grande), section (titolo di sezione:
## grassetto, un po' più grande, colore d'accento), heading (grassetto), body,
## dim (attenuato), caption (piccolo e attenuato), small (piccolo, colore normale).
## Ai RichTextLabel dà anche il grassetto del tema e un po' di spazio tra le righe.
static func label(l: Control, p: Dictionary, role: String) -> void:
	var size: int = p["size"]
	var color: Color = p["text"]
	match role:
		"title":
			size = roundi(size * TITLE_SCALE)
			l.add_theme_font_override("font", p["bold"])
		"section":
			size = roundi(size * SECTION_SCALE)
			color = p["accent"]
			l.add_theme_font_override("font", p["bold"])
		"heading":
			l.add_theme_font_override("font", p["bold"])
		"dim":
			color = p["dim"]
		"caption":
			size = roundi(size * SMALL_SCALE)
			color = p["dim"]
		"small":
			size = roundi(size * SMALL_SCALE)
	l.add_theme_font_size_override("font_size" if l is Label or l is Button else "normal_font_size", size)
	l.add_theme_color_override("font_color" if l is Label or l is Button else "default_color", color)
	if l is RichTextLabel:
		l.add_theme_font_override("bold_font", p["bold"])
		l.add_theme_constant_override("line_separation", px(p, LINE_GAP))
		l.add_theme_constant_override("paragraph_separation", px(p, PARAGRAPH_GAP))


## Riquadro con sfondo e, se `border` ha alfa, un bordo sinistro di quel colore.
static func box(p: Dictionary, bg: Color, border := Color(0, 0, 0, 0), margin := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(px(p, 3))
	s.set_content_margin_all(px(p, margin))
	if border.a > 0.0:
		s.border_color = border
		s.border_width_left = px(p, 4)
		s.content_margin_left += s.border_width_left
	return s


## Cornice di un campo con i suoi pulsanti dentro («Chiedi al tutor»): un bordo sottile
## tutto intorno, nel colore d'accento quando il campo ha il focus.
static func input_frame(p: Dictionary, focused: bool) -> StyleBoxFlat:
	var s := box(p, p["box"], Color(0, 0, 0, 0), 6.0)
	s.border_color = p["accent"] if focused else Color(p["dim"], 0.45)
	s.set_border_width_all(maxi(px(p, 1), 1))
	return s


## Bordo sottile intorno a un elenco che scorre (i passi del «Percorso»), senza sfondo.
static func list_frame(p: Dictionary) -> StyleBoxFlat:
	var s := box(p, Color(0, 0, 0, 0), Color(0, 0, 0, 0), 5.0)
	s.border_color = Color(p["dim"], 0.45)
	s.set_border_width_all(maxi(px(p, 1), 1))
	return s


## Scheda del pannello (passo corrente, risposta di «Chiedi al tutor»): sfondo
## scuro, bordo d'accento, margini ampi; `col` è la colonna del contenuto.
static func card(panel: PanelContainer, col: VBoxContainer, p: Dictionary) -> void:
	panel.add_theme_stylebox_override("panel", box(p, p["card"], p["accent"], CARD_MARGIN))
	col.add_theme_constant_override("separation", px(p, CARD_GAP))


## Testo a parte dentro una scheda (suggerimento, «Prova:»): nessun riquadro nel
## riquadro, solo una riga sottile sopra che lo stacca dal resto.
static func tip_box(panel: PanelContainer, p: Dictionary) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0)
	s.border_color = Color(p["dim"], 0.35)
	s.border_width_top = maxi(px(p, 1), 1)
	s.content_margin_top = px(p, 8)
	panel.add_theme_stylebox_override("panel", s)


## La prima icona di `names` che c'è nel tema dell'editor (tipo "EditorIcons"), o null.
static func editor_icon(names: Array) -> Texture2D:
	var theme: Theme = icon_theme if icon_theme != null else _editor_theme()
	if theme == null:
		return null
	for n in names:
		if theme.has_icon(n, "EditorIcons"):
			return theme.get_icon(n, "EditorIcons")
	return null


## Pulsante solo icona se l'icona c'è: niente testo, il testo di prima diventa
## tooltip (o `tooltip`) e nome per l'accessibilità, bersaglio quadrato, aspetto
## piatto con hover e premuto come la barra dell'editor. Senza icona resta il
## testo: un pulsante non resta mai vuoto. Si può riapplicare (cambio di tema).
static func icon_button(b: Button, names: Array, tooltip := "") -> void:
	var label_text: String = b.get_meta(ICON_META, b.text)
	b.set_meta(ICON_META, label_text)
	var icon := editor_icon(names)
	b.icon = icon
	b.text = "" if icon != null else label_text
	b.tooltip_text = tooltip if tooltip != "" else label_text
	b.accessibility_name = label_text
	if icon != null:
		b.flat = false
		b.theme_type_variation = "FlatButton"
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2.ONE * roundf(ICON_SIZE * _scale())
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Il testo di un pulsante, anche se adesso è ridotto a un'icona: dopo serve `icon_button`.
static func set_text(b: Button, text: String) -> void:
	if b.has_meta(ICON_META):
		b.set_meta(ICON_META, text)
	b.text = text


## Un'immagine cliccabile (la miniatura di un allegato): nessun riquadro a riposo, un
## bordo sottile sotto il mouse e con il focus; l'immagine mantiene i suoi colori.
static func picture_button(b: Button, p: Dictionary) -> void:
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.border_color = p["accent"] if state == "focus" else p["dim"]
		s.set_border_width_all(maxi(1, px(p, 1)))
		b.add_theme_stylebox_override(state, s)
	for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color",
			"icon_hover_pressed_color"]:
		b.add_theme_color_override(c, Color.WHITE)


## Pulsante trasparente steso su una riga di testo (un passo chiuso del «Percorso»): si
## vede solo sotto il mouse (velo leggero) e con il focus (bordo d'accento).
static func row_button(b: Button, p: Dictionary) -> void:
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	for state in ["hover", "pressed"]:
		b.add_theme_stylebox_override(state, box(p, Color(p["text"], 0.08), Color(0, 0, 0, 0), 0.0))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = p["accent"]
	focus.set_border_width_all(maxi(1, px(p, 1)))
	b.add_theme_stylebox_override("focus", focus)


## Riga «campo + pulsanti» del pannello («Crea un tutorial»).
static func field_row(field: Control, buttons: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(field)
	for b in buttons:
		row.add_child(b)
	return row


## Un'icona davanti al testo, che resta (azione principale, *Crea tutorial*, *Rigenera*).
static func icon_with_text(b: Button, names: Array) -> void:
	b.icon = editor_icon(names)


## Piccolo pulsante «Rigenera con un commento»: la matita, altrimenti il testo REGEN_FALLBACK.
static func regen_button(b: Button) -> void:
	b.set_meta(ICON_META, TutorLang.t(REGEN_FALLBACK))
	icon_button(b, REGEN_ICONS, TutorLang.t(REGEN_TOOLTIP))


static func _scale() -> float:
	return EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0


## Un RichTextLabel per un blocco di testo che si adatta all'altezza del contenuto.
## Il BBCode che riceve deve venire da TutorText. Nessuno sfondo proprio: il tema
## dell'editor ne dà uno ai RichTextLabel, che dentro una scheda o un riquadro
## («Prova:», suggerimento) diventerebbe un secondo riquadro annidato.
static func rich_block(r: RichTextLabel) -> RichTextLabel:
	for state in ["normal", "focus"]:
		r.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size.x = 1
	return r


## Righe di `box` (RichTextLabel con l'azione in ACTION_META) numerate: il numero in
## grassetto e nel colore d'accento; rifatto anche quando cambia il tema.
static func number_rows(box: Container, p: Dictionary) -> void:
	var rows := box.get_children()
	for i in rows.size():
		label(rows[i], p, "body")
		rows[i].text = TutorText.numbered(i + 1, str(rows[i].get_meta(ACTION_META, "")), p["accent"])


## Azione principale: sfondo d'accento, testo in grassetto a contrasto.
static func primary_button(b: Button, p: Dictionary) -> void:
	var accent: Color = p["accent"]
	var looks := {"normal": accent, "hover": accent.lightened(0.12), "pressed": accent.darkened(0.15),
		"disabled": Color(accent, 0.35)}
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = p["text"]
	focus.set_border_width_all(maxi(1, px(p, 1)))
	focus.set_corner_radius_all(px(p, 3))
	b.add_theme_stylebox_override("focus", focus)
	for state in looks:
		var s := box(p, looks[state], Color(0, 0, 0, 0), 0)
		s.content_margin_left = px(p, 12)
		s.content_margin_right = px(p, 12)
		s.content_margin_top = px(p, 4)
		s.content_margin_bottom = px(p, 4)
		b.add_theme_stylebox_override(state, s)
	b.add_theme_font_override("font", p["bold"])
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(c, p["on_accent"])
	b.add_theme_color_override("font_disabled_color", Color(p["on_accent"], 0.6))
