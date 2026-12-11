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
## Quanto il testo attenuato si avvicina allo sfondo: abbastanza per distinguerlo,
## non tanto da perdere contrasto (circa 6:1 sul tema scuro predefinito).
const DIM_MIX := 0.32
const REGEN_TOOLTIP := "Rigenera con un commento"
const REGEN_FALLBACK := "Rigenera"
## Icone dell'editor per «Rigenera con un commento», in ordine di preferenza.
const REGEN_ICONS := ["Reload", "Edit"]
const ACTION_META := "tutor_action"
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


## Piccolo pulsante «Rigenera con un commento»: un'icona del tema dell'editor
## (la prima di REGEN_ICONS che c'è), altrimenti il testo REGEN_FALLBACK.
static func regen_button(b: Button) -> void:
	b.tooltip_text = REGEN_TOOLTIP
	b.flat = true
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var theme: Theme = _editor_theme()
	for icon_name in REGEN_ICONS:
		if theme != null and theme.has_icon(icon_name, "EditorIcons"):
			b.icon = theme.get_icon(icon_name, "EditorIcons")
			b.text = ""
			return
	b.icon = null
	b.text = REGEN_FALLBACK


## Un RichTextLabel per un blocco di testo che si adatta all'altezza del contenuto.
## Il BBCode che riceve deve venire da TutorText.
static func rich_block(r: RichTextLabel) -> RichTextLabel:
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
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, p["on_accent"])
	b.add_theme_color_override("font_disabled_color", Color(p["on_accent"], 0.6))
