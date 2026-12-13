@tool
class_name TutorCropWindow
extends Window
## «Parte dell'editor…» / «Parte del gioco…»: l'immagine appena catturata,
## ferma, sopra la finestra principale dell'editor (stessa posizione e
## dimensione, senza bordo), da cui trascinare la parte da allegare. È una
## finestra a sé perché durante la scelta clic e tasti non arrivino all'editor
## né alla maschera del tutorial. `Esc` o il clic destro annullano.
## È solo una vista: la parte scelta torna a TutorCapture.

signal region_selected(rect: Rect2i)
signal canceled()

const TITLE := "Scegli la parte da allegare"
const HINT := "Trascina per scegliere la parte da allegare. Esc o clic destro: annulla."

var view := TutorCropView.new()
var hint := Label.new()
## Seam per i test: () -> Rect2i, dove aprirsi.
var cover: Callable = _editor_rect

var _background := ColorRect.new()


func _init(p := {}) -> void:
	name = "TutorCropWindow"
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	visible = false
	transient = true
	exclusive = false
	borderless = true
	# Qui `Esc` annulla la scelta, anche con un riferimento evidenziato.
	set_meta(TutorEscWatcher.SKIP_META, true)
	_background.color = Color.BLACK
	for c in [_background, view]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(c)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(hint)
	view.region_selected.connect(_on_region)
	view.canceled.connect(cancel)
	close_requested.connect(cancel)
	retranslate()
	apply_style(p if not p.is_empty() else TutorStyle.palette())


func apply_style(p: Dictionary) -> void:
	view.border = p["accent"]
	TutorStyle.label(hint, p, "body")
	hint.add_theme_stylebox_override("normal", TutorStyle.box(p, p["card"]))
	hint.offset_top = TutorStyle.px(p, 12)


## Titolo e istruzione nella lingua in uso.
func retranslate() -> void:
	title = TutorLang.t(TITLE)
	hint.text = TutorLang.t(HINT)


func open(image: Image) -> void:
	apply_style(TutorStyle.palette())
	view.reset()
	view.texture = ImageTexture.create_from_image(image)
	var r: Rect2i = cover.call()
	if r.has_area():
		position = r.position
		size = r.size
	show()
	if is_inside_tree() and visible:
		grab_focus()


func cancel() -> void:
	if visible:
		_close()
		canceled.emit()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if visible and key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		set_input_as_handled()
		cancel()


func _on_region(rect: Rect2i) -> void:
	_close()
	region_selected.emit(rect)


func _close() -> void:
	hide()
	view.reset()
	view.texture = null


## La finestra principale: in coordinate dello schermo, o dell'editor stesso se
## questa finestra è incorporata (Single Window Mode).
func _editor_rect() -> Rect2i:
	if not is_inside_tree():
		return Rect2i()
	var main := get_tree().root
	if is_embedded():
		return Rect2i(Vector2i.ZERO, Vector2i(main.get_visible_rect().size))
	return Rect2i(main.position, main.size)
