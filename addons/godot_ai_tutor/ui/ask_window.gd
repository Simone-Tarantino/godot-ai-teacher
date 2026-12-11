@tool
class_name TutorAskWindow
extends Window
## La finestra di «Chiedi al tutor»: contiene il TutorAskBox (lo stesso del
## pannello di prima, spostato qui) e non blocca l'editor. Non è esclusiva, non
## si chiude cliccando fuori e non sta sempre in primo piano: è *transient*
## rispetto alla finestra dell'editor, quindi resta sopra l'editor senza
## fermarlo. Si sposta, si ridimensiona e si riduce a una barra compatta con
## il suo pulsante (non si usa la riduzione a icona del sistema).
##
## Chiuderla (X) la nasconde soltanto: domanda, allegati, risposta e domanda in
## volo restano, e un riferimento evidenziato non si spegne. Se una risposta
## arriva mentre è chiusa o compatta, `news_changed(true)` lo dice (il pannello
## lo mostra sull'icona) finché non la si rivede aperta per intero.
## Posizione, dimensione e stato compatto li salva il plugin (TutorSettings) a
## partire da `geometry()`; `restore()` li rimette, ricentrando la finestra se
## è fuori dagli schermi attuali.

## Una risposta (o un errore della domanda) non ancora vista: true; vista: false.
signal news_changed(unseen: bool)
## Spostata a mano tra compatta e intera, o chiusa: è il momento di salvarne la geometria.
signal geometry_changed()

const TITLE := "Chiedi al tutor"
const COMPACT_TIP := "Riduci a una barra"
const EXPAND_TIP := "Espandi la finestra"
const COMPACT_ICONS := ["CollapseTree"]
const EXPAND_ICONS := ["ExpandTree"]
const STATUS_BUSY := "Il tutor sta pensando…"
const STATUS_ANSWER := "Risposta pronta"
const STATUS_NEWS := "Nuova risposta"
## Dimensioni (prima della scala dell'editor).
const DEFAULT_SIZE := Vector2(440, 600)
const MIN_SIZE := Vector2(320, 260)
## La parte alta della finestra (dove si afferra) che deve stare in uno schermo
## perché una posizione salvata sia ancora buona.
const GRIP_HEIGHT := 32

var ask_box: TutorAskBox
## Intestazione: titolo, stato (solo da compatta) e pulsante per ridurre/espandere.
var header := HBoxContainer.new()
var header_title := Label.new()
var header_status := Label.new()
var compact_button := Button.new()
## Colori e font in uso (TutorStyle.palette()).
var palette: Dictionary
## Seam per i test: () -> Array di Rect2i, gli schermi dove la finestra può stare.
var screens: Callable = _screens

var _background := PanelContainer.new()
var _scroll := ScrollContainer.new()
var _pad := MarginContainer.new()
var _compact := false
var _unseen := false
var _busy := false
## La dimensione da intera (si ricorda mentre è compatta).
var _full_size := Vector2i.ZERO
## Già posizionata almeno una volta (da restore() o al primo open()).
var _placed := false
var _pending_rect := Rect2i()
## Nascosta per una cattura dell'editor: va rimostrata alla fine.
var _hidden_for_capture := false


## `p`: la tavolozza (TutorStyle.palette()); vuota = quella del tema dell'editor.
func _init(p := {}) -> void:
	name = "TutorAskWindow"
	title = TITLE
	visible = false
	transient = true
	exclusive = false
	popup_window = false
	always_on_top = false
	unresizable = false
	wrap_controls = false
	palette = p if not p.is_empty() else TutorStyle.palette()
	_build()
	_apply_sizes()
	close_requested.connect(_on_close_requested)
	visibility_changed.connect(_on_visibility_changed)


func _build() -> void:
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_background)
	var col := VBoxContainer.new()
	_background.add_child(col)
	header_title.text = TITLE
	header_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(header_title)
	header_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_status.clip_text = true
	header_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(header_status)
	compact_button.text = COMPACT_TIP
	compact_button.pressed.connect(func() -> void: set_compact(not _compact, true))
	header.add_child(compact_button)
	var header_pad := MarginContainer.new()
	header_pad.add_child(header)
	col.add_child(header_pad)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask_box = TutorAskBox.new(palette)
	ask_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Il titolo c'è già nell'intestazione (e nella barra della finestra).
	ask_box.heading.visible = false
	_pad.add_child(ask_box)
	_scroll.add_child(_pad)
	col.add_child(_scroll)
	_apply_style()


func _apply_style() -> void:
	var margin := TutorStyle.px(palette, TutorDock.PADDING)
	for side in ["left", "right", "top", "bottom"]:
		_pad.add_theme_constant_override("margin_" + side, margin)
		(header.get_parent() as MarginContainer).add_theme_constant_override("margin_" + side,
			margin if side != "bottom" else 0)
	var bg := TutorStyle.box(palette, palette.base, Color(0, 0, 0, 0), 0)
	bg.set_corner_radius_all(0)  # Riempie la finestra: niente angoli arrotondati.
	_background.add_theme_stylebox_override("panel", bg)
	TutorStyle.label(header_title, palette, "section")
	TutorStyle.label(header_status, palette, "caption")
	_refresh_header()
	ask_box.apply_style(palette)


## Il tema dell'editor è cambiato (per esempio da scuro a chiaro): si rilegge.
func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and Engine.is_editor_hint() and ask_box != null:
		palette = TutorStyle.palette()
		_apply_style()


func _apply_sizes() -> void:
	min_size = _scaled(MIN_SIZE)
	if _full_size == Vector2i.ZERO:
		_full_size = _scaled(DEFAULT_SIZE)
	size = _full_size


func _scaled(v: Vector2) -> Vector2i:
	return Vector2i(TutorStyle.px(palette, v.x), TutorStyle.px(palette, v.y))


# --- Chiamati dal plugin ---


## Rimette la geometria salvata (TutorSettings): `rect` vuoto = nessuna, la
## finestra si centra alla prima apertura. Si applica alla prossima `open()`.
func restore(rect: Rect2i, compact: bool) -> void:
	_pending_rect = rect
	var least := _scaled(MIN_SIZE)
	if rect.size.x > 0 and rect.size.y > 0:
		if _compact:
			set_compact(false)
		_full_size = Vector2i(maxi(rect.size.x, least.x), maxi(rect.size.y, least.y))
		size = _full_size
	_placed = false
	if compact != _compact:
		set_compact(compact)


## Apre la finestra o la porta in primo piano. Compatta resta compatta, a meno
## che ci sia una risposta da leggere: allora si riespande. Il campo della
## domanda prende il focus.
func open() -> void:
	if _compact and _unseen:
		set_compact(false, true)
	if not visible:
		_place()
		show()
	if is_inside_tree() and visible:
		grab_focus()
		if ask_box.field.is_visible_in_tree():
			ask_box.field.grab_focus()
	_set_unseen(false)


## Il rettangolo da salvare (posizione e dimensione da intera) e lo stato compatto.
func geometry() -> Dictionary:
	if not _placed:  # Mai aperta in questa sessione: resta quella salvata.
		return {"rect": _pending_rect, "compact": _compact}
	return {"rect": Rect2i(position, Vector2i(size.x, _full_size.y) if _compact else size), "compact": _compact}


func is_compact() -> bool:
	return _compact


## C'è una risposta (o un errore della domanda) non ancora vista.
func has_news() -> bool:
	return _unseen


## Compatta: solo l'intestazione (titolo, stato, pulsante); intera: torna la
## dimensione di prima. `by_hand`: l'ha chiesto la persona (si salva).
func set_compact(on: bool, by_hand := false) -> void:
	if on == _compact:
		return
	if on:
		_full_size = size
	_compact = on
	_scroll.visible = not on
	if on:
		var h := int(ceil(_background.get_combined_minimum_size().y))
		min_size = Vector2i(_scaled(MIN_SIZE).x, h)
		max_size = Vector2i(16384, h)
		size = Vector2i(size.x, h)
	else:
		max_size = Vector2i.ZERO
		min_size = _scaled(MIN_SIZE)
		size = _full_size
		if visible:
			_set_unseen(false)
	_refresh_header()
	if by_hand:
		geometry_changed.emit()


## Domanda in volo: il riquadro la mostra come prima, l'intestazione compatta la dice.
func set_busy(busy: bool) -> void:
	_busy = busy
	ask_box.set_busy(busy)
	_refresh_header()


## La risposta arriva al riquadro; se la finestra è chiusa o compatta resta da vedere.
func show_answer(data: Dictionary) -> void:
	ask_box.show_answer(data)
	_note_news()


## Un errore della domanda: come la risposta, va visto.
func show_question_error(message: String) -> void:
	ask_box.show_error(message)
	_note_news()


## Una cattura dell'editor sta per iniziare (true) o è finita (false): la
## finestra non deve finire nell'immagine né coprire l'editor.
func hide_for_capture(on: bool) -> void:
	if on:
		if visible:
			_hidden_for_capture = true
			hide()
	elif _hidden_for_capture:
		_hidden_for_capture = false
		show()


## Vero se `saved` (coordinate dello schermo) ha la parte alta su uno degli
## `screens`: altrimenti la finestra non si potrebbe afferrare e va ricentrata.
static func fits_screens(saved: Rect2i, screen_rects: Array) -> bool:
	if saved.size.x <= 0 or saved.size.y <= 0:
		return false
	var grip := Rect2i(saved.position, Vector2i(saved.size.x, mini(GRIP_HEIGHT, saved.size.y)))
	for s in screen_rects:
		var r: Rect2i = s
		var i := r.intersection(grip)
		if i.size.x * 2 >= grip.size.x and i.size.y == grip.size.y:
			return true
	return false


# --- Internals ---


func _place() -> void:
	if _placed:
		return
	_placed = true
	var rect := _pending_rect
	_pending_rect = Rect2i()
	if fits_screens(rect, screens.call()):
		position = rect.position
		size = Vector2i(rect.size.x, size.y) if _compact else _full_size
		return
	_center()


func _center() -> void:
	var area := Rect2i()
	var all: Array = screens.call()
	if is_inside_tree() and not is_embedded() and DisplayServer.get_name() != "headless":
		var main := get_tree().root
		area = Rect2i(main.position, main.size)
	elif not all.is_empty():
		area = all[0]
	if area.size.x <= 0:
		return
	var s := size
	s = Vector2i(mini(s.x, area.size.x), mini(s.y, area.size.y))
	size = s
	position = area.position + (area.size - s) / 2


## Gli schermi: quelli del sistema per una finestra a sé, l'area dell'editor
## per una finestra incorporata (Single Window Mode, headless).
func _screens() -> Array:
	var out: Array = []
	if is_inside_tree() and not is_embedded() and DisplayServer.get_name() != "headless":
		for i in DisplayServer.get_screen_count():
			out.append(DisplayServer.screen_get_usable_rect(i))
	elif is_inside_tree() and get_parent() != null:
		out.append(Rect2i(Vector2i.ZERO, Vector2i(get_parent().get_viewport().get_visible_rect().size)))
	return out


func _on_close_requested() -> void:
	hide()
	geometry_changed.emit()


func _on_visibility_changed() -> void:
	if visible and not _compact:
		_set_unseen(false)


func _note_news() -> void:
	if not visible or _compact:
		_set_unseen(true)
	_refresh_header()


func _set_unseen(on: bool) -> void:
	if on != _unseen:
		_unseen = on
		_refresh_header()
		news_changed.emit(on)


func _refresh_header() -> void:
	var tip := EXPAND_TIP if _compact else COMPACT_TIP
	compact_button.set_meta(TutorStyle.ICON_META, tip)
	TutorStyle.icon_button(compact_button, EXPAND_ICONS if _compact else COMPACT_ICONS, tip)
	var status := ""
	if _compact:
		if _busy:
			status = STATUS_BUSY
		elif _unseen:
			status = STATUS_NEWS
		elif ask_box.answer_card.visible:
			status = STATUS_ANSWER
	header_status.text = status
	header_status.visible = status != ""
	header_status.add_theme_color_override("font_color", palette.accent if _unseen else palette.dim)
