@tool
class_name TutorCropView
extends TutorPicture
## La scelta di una parte di un'immagine ferma: un velo scuro, si trascina un
## rettangolo e al rilascio quella parte è scelta, in pixel dell'immagine
## (qualunque sia la scala a cui è mostrata). Un rettangolo più piccolo di
## MIN_PIXELS si ignora e si può riprovare. Clic destro: annulla.

signal region_selected(rect: Rect2i)
signal canceled()

const MIN_PIXELS := 8
const VEIL := Color(0, 0, 0, 0.5)

var border := Color.WHITE

var _dragging := false
var _from := Vector2.ZERO
var _to := Vector2.ZERO


func _init() -> void:
	super()
	mouse_default_cursor_shape = CURSOR_CROSS
	mouse_filter = MOUSE_FILTER_STOP


## Dimentica il rettangolo in corso (immagine nuova o selezione finita).
func reset() -> void:
	_dragging = false
	_from = Vector2.ZERO
	_to = Vector2.ZERO
	queue_redraw()


## Il rettangolo trascinato, in coordinate locali.
func selection() -> Rect2:
	return Rect2(_from, _to - _from).abs()


## La parte dell'immagine (`image` pixel, mostrata in `shown`) sotto `selected`:
## tutti i pixel toccati, mai fuori dall'immagine.
static func to_pixels(selected: Rect2, shown: Rect2, image: Vector2i) -> Rect2i:
	var area := selected.intersection(shown)
	if not area.has_area() or not shown.has_area():
		return Rect2i()
	var k := Vector2(image) / shown.size
	# Il margine assorbe gli errori di arrotondamento dei float.
	var from := Vector2i(((area.position - shown.position) * k + Vector2.ONE * 0.01).floor())
	var to := Vector2i(((area.end - shown.position) * k - Vector2.ONE * 0.01).ceil())
	return Rect2i(from, to - from).intersection(Rect2i(Vector2i.ZERO, image))


func _gui_input(event: InputEvent) -> void:
	if texture == null:
		return
	var mb := event as InputEventMouseButton
	if mb != null:
		accept_event()
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			reset()
			canceled.emit()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_dragging = true
			_from = _inside(mb.position)
			_to = _from
			queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_LEFT and _dragging:
			_to = _inside(mb.position)
			_finish()
	elif event is InputEventMouseMotion and _dragging:
		accept_event()
		if not (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
			reset()  # Il rilascio è andato perso (focus a un'altra finestra): si ricomincia.
			return
		_to = _inside((event as InputEventMouseMotion).position)
		queue_redraw()


func _finish() -> void:
	var rect := to_pixels(selection(), picture_rect(), Vector2i(texture.get_size()))
	reset()
	if rect.size.x >= MIN_PIXELS and rect.size.y >= MIN_PIXELS:
		region_selected.emit(rect)


## Trascinando fuori dall'immagine ci si ferma al suo bordo.
func _inside(p: Vector2) -> Vector2:
	var r := picture_rect()
	return p.clamp(r.position, r.end)


func _draw() -> void:
	super()
	var all := Rect2(Vector2.ZERO, size)
	var chosen := selection()
	var holes: Array[Rect2] = [chosen]
	for r in TutorOverlay.subtract_rects(all, holes):
		draw_rect(r, VEIL)
	if chosen.has_area():
		draw_rect(chosen, border, false, 2.0)
