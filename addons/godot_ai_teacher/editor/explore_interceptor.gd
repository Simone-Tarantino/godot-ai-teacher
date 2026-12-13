@tool
class_name ExploreInterceptor
extends Control
## Copre la finestra principale. Ferma i click (sinistro: chiede cosa c'è
## sotto; destro e centrale: ignorati) tranne sui `keep`; i figli (il fumetto)
## li ricevono prima di lui. Rotellina e gesti passano al controllo sotto.
## `Esc` non arriva a nessun controllo: lo segnala (`escape_pressed`) e decide
## ExploreMode (chiudere il campo del commento o spegnere la modalità).

signal clicked(global_pos: Vector2)
signal escape_pressed()

var keep: Array[Control] = []
var _frame := Rect2()
var _pass_through := false


func _init() -> void:
	name = "ExploreInterceptor"
	top_level = true
	z_index = 1024
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_HELP


func set_frame(r: Rect2) -> void:
	if r != _frame:
		_frame = r
		queue_redraw()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		escape_pressed.emit()
		return
	# Vale solo per questo evento: la GUI lo cerca subito dopo `_input`.
	_pass_through = event is InputEventGesture or (event is InputEventMouseButton and \
		(event as InputEventMouseButton).button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
		MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT])


func _has_point(point: Vector2) -> bool:
	if _pass_through:
		return false
	var to_local := get_global_transform().affine_inverse()
	for k in keep:
		if is_instance_valid(k) and k.is_visible_in_tree() and k.get_window() == get_window() \
				and (to_local * k.get_global_rect()).has_point(point):
			return false
	return true


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	accept_event()
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not mb.double_click:
		clicked.emit(get_global_transform() * mb.position)


func _draw() -> void:
	if _frame.has_area():
		draw_rect(_frame.grow(-1.5), TutorOverlay.BORDER_COLOR, false, 3.0)
