@tool
class_name ExploreBubble
extends PanelContainer
## Il fumetto di "Cos'è questo?": la spiegazione, una riga per l'errore di una
## rigenerazione (la spiegazione di prima resta sopra), i pulsanti
## *Approfondisci*, «Rigenera con un commento» (a icona) e *Chiudi* e, aperto
## dall'icona, il campo del commento con *Rigenera*. È solo una vista:
## ExploreMode decide cosa mostrare e quando chiedere a Claude.

signal deep_pressed()
signal close_pressed()
## `comment` è già ripulito (TutorPrompts.clean_comment), anche vuoto.
signal regenerate_requested(comment: String)

## La spiegazione: BBCode prodotto solo da TutorText (titolo, frase, punti, «Prova:»).
var label := RichTextLabel.new()
var status := Label.new()
## «Attendi la risposta… N s» mentre Claude risponde.
var wait_label := Label.new()
var deep_button := Button.new()
var regen_button := Button.new()
var close_button := Button.new()
var comment_row := HBoxContainer.new()
var comment_field := LineEdit.new()
var send_button := Button.new()

var _timer := Timer.new()
var _seconds := 0


func _init() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = TutorOverlay.BUBBLE_BG
	style.border_color = TutorOverlay.BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	for l in [label, status, wait_label]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.selection_enabled = false
	label.add_theme_color_override("default_color", TutorOverlay.BUBBLE_FG)
	label.add_theme_constant_override("line_separation", 3)
	label.add_theme_font_override("bold_font", TutorStyle.palette().bold)
	wait_label.add_theme_color_override("font_color", Color(TutorOverlay.BUBBLE_FG, 0.7))
	wait_label.visible = false
	_timer.wait_time = 1.0
	_timer.timeout.connect(_tick)
	add_child(_timer)
	status.add_theme_color_override("font_color", TutorStyle.FALLBACK.warning)
	var buttons := HBoxContainer.new()
	deep_button.pressed.connect(deep_pressed.emit)
	regen_button.pressed.connect(toggle_comment)
	close_button.pressed.connect(close_pressed.emit)
	for b in [deep_button, regen_button, close_button]:
		buttons.add_child(b)
	box.add_child(buttons)
	comment_field.max_length = TutorPrompts.COMMENT_MAX
	comment_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	comment_field.text_submitted.connect(func(_t: String) -> void: _send())
	TutorStyle.icon_with_text(send_button, ["Reload"])
	send_button.pressed.connect(_send)
	comment_row.add_child(comment_field)
	comment_row.add_child(send_button)
	box.add_child(comment_row)
	add_child(box)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	retranslate()
	reset()


## I testi fissi nella lingua in uso; la spiegazione la ridisegna ExploreMode.
func retranslate() -> void:
	TutorStyle.set_text(deep_button, TutorLang.t("Approfondisci"))
	TutorStyle.set_text(close_button, TutorLang.t("Chiudi"))
	TutorStyle.icon_button(deep_button, ["Info"])
	TutorStyle.icon_button(close_button, ["Close"])
	TutorStyle.regen_button(regen_button)
	send_button.text = TutorLang.t("Rigenera")
	comment_field.placeholder_text = TutorLang.t(TutorStyle.COMMENT_PLACEHOLDER)
	status.text = TutorLang.again(status.text)
	_show_wait()


## Un controllo nuovo: niente campo, niente errore, niente da rigenerare.
func reset() -> void:
	close_comment()
	show_status("")
	set_waiting(false)
	regen_button.visible = false
	deep_button.visible = true


## `bbcode` viene da TutorText.
func set_rich(bbcode: String) -> void:
	label.text = bbcode


## Il testo mostrato, senza tag.
func get_text() -> String:
	return label.get_parsed_text()


func show_status(text: String) -> void:
	status.text = text
	status.visible = text != ""


func toggle_comment() -> void:
	if comment_row.visible:
		close_comment()
		return
	comment_row.visible = true
	if comment_field.is_inside_tree():
		comment_field.grab_focus()


func close_comment() -> void:
	if comment_field.has_focus():
		comment_field.release_focus()
	comment_row.visible = false
	comment_field.text = ""


## Il campo del commento ha il focus: `Esc` lo chiude invece di spegnere la modalità.
func is_editing() -> bool:
	return comment_row.visible and comment_field.has_focus()


## Durante una richiesta a Claude i pulsanti che ne farebbero un'altra non rispondono.
func set_waiting(on: bool) -> void:
	for b in [deep_button, regen_button, send_button]:
		b.disabled = on
	comment_field.editable = not on
	_set_counter(on)


## Il tempo trascorso, in una riga propria (nessun *Annulla*: la richiesta è breve).
func _set_counter(on: bool) -> void:
	_seconds = 0
	wait_label.visible = on
	if on:
		if _timer.is_inside_tree():
			_timer.start()
		_show_wait()
	else:
		_timer.stop()


func _tick() -> void:
	_seconds += 1
	_show_wait()


func _show_wait() -> void:
	wait_label.text = "%s %d s" % [TutorLang.t(TutorWaitRow.WAITING), _seconds]


## Larghezza massima, non fissa: un testo breve fa un fumetto stretto; con il
## campo aperto il fumetto prende tutta la larghezza, per scriverci comodi.
func fit(max_width: float) -> void:
	var font := label.get_theme_font("normal_font")
	# Un po' di margine: il titolo in grassetto e il rientro dei punti sono più larghi.
	var natural := font.get_multiline_string_size(get_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0,
		label.get_theme_font_size("normal_font_size")).x + 24.0 if font != null else max_width
	label.custom_minimum_size.x = max_width if comment_row.visible else minf(ceilf(natural), max_width)
	reset_size()


func _send() -> void:
	if send_button.disabled or not comment_row.visible:
		return
	regenerate_requested.emit(TutorPrompts.clean_comment(comment_field.text))
