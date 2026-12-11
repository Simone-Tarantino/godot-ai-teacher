@tool
class_name TutorOverlay
extends Control
## Maschera: scurisce la finestra del bersaglio tranne un ritaglio attorno al
## controllo da usare e mostra un fumetto con le istruzioni. I click passano
## all'editor solo nel ritaglio e sui controlli `keep_clickable`.
##
## Si aggancia come figlio interno della `Window` del bersaglio (finestra
## principale o finestra di dialogo, incorporata o no: stesso codice). Quando
## il bersaglio sparisce smette subito di bloccare i click ed emette
## `target_lost`. Con `Esc` la persona toglie l'evidenziazione: `dismissed`.

signal target_clicked()
signal target_lost()
## La persona ha premuto Esc: l'evidenziazione va tolta, non rimostrata.
signal dismissed()

const ESC_HINT := "Premi Esc per togliere l'evidenziazione."
const PADDING := 4.0
const GAP := 8.0
const BUBBLE_MAX_WIDTH := 320.0
const BORDER_WIDTH := 3.0
const DIM_COLOR := Color(0, 0, 0, 0.55)
const BORDER_COLOR := Color(1.0, 0.78, 0.2)
const BUBBLE_BG := Color(0.11, 0.12, 0.15, 0.97)
const BUBBLE_FG := Color(0.95, 0.95, 0.95)

## Ripiego della verifica manuale (docs/manual-test.md, sezione "Maschera"):
## se false, nelle finestre di dialogo la maschera non blocca i click e non
## scurisce; restano solo il bordo evidenziato e il fumetto.
var block_clicks_in_dialogs := true

var _active := false
var _blocking := false
var _target = null
var _local_rect := Rect2()
var _keep: Array[Control] = []
var _cutout := Rect2()
var _holes: Array[Rect2] = []
var _drawn_state := []
# AcceptDialog chiude la finestra su Esc in _input_from_window, prima che
# l'evento arrivi a _input: finché siamo agganciati a una AcceptDialog le si
# toglie temporaneamente la chiusura con Esc e la si ripristina al distacco.
var _esc_dialog = null
var _esc_dialog_prev := true
var _bubble := PanelContainer.new()
var _label := Label.new()


func _init() -> void:
	name = "TutorOverlay"
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 1024
	# AcceptDialog ridimensiona tutti i figli Control (anche interni) all'area
	# del contenuto, salvo quelli top_level: così copriamo tutta la finestra.
	top_level = true
	set_process(false)
	set_process_input(false)
	var style := StyleBoxFlat.new()
	style.bg_color = BUBBLE_BG
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	_bubble.add_theme_stylebox_override("panel", style)
	_bubble.mouse_filter = MOUSE_FILTER_IGNORE
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override("font_color", BUBBLE_FG)
	_bubble.add_child(_label)
	add_child(_bubble)


## Evidenzia `control` (o la sua parte `local_rect`, in coordinate locali;
## vuoto = tutto il controllo). Se il controllo non è utilizzabile (nullo,
## liberato, fuori dall'albero, nascosto) emette subito `target_lost` e non si
## aggancia a nulla. `control` non è tipizzato perché GDScript rifiuta un
## oggetto già liberato passato a un parametro tipizzato (anche Object) prima
## di entrare nella funzione: così anche quel caso emette `target_lost`.
func show_target(control, local_rect: Rect2, text: String, keep_clickable: Array[Control]) -> void:
	_detach()
	if not _is_usable(control):
		target_lost.emit()
		return
	_target = control
	var win := (control as Control).get_window()
	_local_rect = local_rect
	_keep = keep_clickable.duplicate()
	_label.text = ESC_HINT if text.is_empty() else text + "\n" + ESC_HINT
	_blocking = block_clicks_in_dialogs or win == win.get_tree().root
	win.add_child(self, false, Node.INTERNAL_MODE_BACK)
	if win is AcceptDialog:
		_esc_dialog = win
		_esc_dialog_prev = (win as AcceptDialog).dialog_close_on_escape
		(win as AcceptDialog).dialog_close_on_escape = false
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP if _blocking else MOUSE_FILTER_IGNORE
	_active = true
	set_process(true)
	set_process_input(true)
	_update()


## Toglie la maschera senza emettere segnali.
func clear() -> void:
	_detach()


func is_active() -> bool:
	return _active


func get_bubble() -> PanelContainer:
	return _bubble


func get_bubble_text() -> String:
	return _label.text


func _process(_delta: float) -> void:
	if _active:
		_update()


func _input(event: InputEvent) -> void:
	# _input riceve solo gli eventi destinati alla finestra del bersaglio e non
	# assorbiti da una sua sottofinestra incorporata; non li consuma.
	if not _active:
		return
	if not _is_usable(_target):
		_lose()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		# Si consuma solo questo Esc: non deve chiudere anche la finestra di
		# dialogo né arrivare all'editor. Gli altri tasti passano intatti.
		var viewport := get_viewport()
		clear()
		viewport.set_input_as_handled()
		dismissed.emit()
		return
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * mb.position
		if _cutout.has_point(p):
			target_clicked.emit()


func _has_point(point: Vector2) -> bool:
	# Bersaglio sparito tra due frame: smettere subito di bloccare.
	return _active and _blocking and _is_usable(_target) and blocks_point(point, _cutout, _holes)


func _draw() -> void:
	if not _active:
		return
	if _blocking:
		var holes: Array[Rect2] = [_cutout]
		holes.append_array(_holes)
		for r in subtract_rects(Rect2(Vector2.ZERO, size), holes):
			draw_rect(r, DIM_COLOR)
	draw_rect(_cutout.grow(-BORDER_WIDTH / 2.0), BORDER_COLOR, false, BORDER_WIDTH)


func _notification(what: int) -> void:
	# La finestra che ci contiene è stata rimossa o liberata mentre eravamo
	# attivi: non possiamo staccarci (il genitore è occupato), solo spegnerci.
	if what == NOTIFICATION_EXIT_TREE and _active:
		_reset()
		target_lost.emit()


func _update() -> void:
	var parent := get_parent()
	if not _is_usable(_target) or (_target as Control).get_window() != parent:
		_lose()
		return
	if get_index(true) != parent.get_child_count(true) - 1:
		parent.move_child(self, -1)
	var bounds := Rect2(Vector2.ZERO, size)
	var to_local := get_global_transform().affine_inverse()
	var target := _target as Control
	var cut := cutout_rect(to_local * target.get_global_rect(), _local_rect, PADDING * _scale(), bounds)
	if not cut.has_area():
		_lose()
		return
	_cutout = cut
	_holes.clear()
	var win := target.get_window()
	for i in _keep.size():
		var k = _keep[i]
		if _is_usable(k) and (k as Control).get_window() == win:
			_holes.append((to_local * (k as Control).get_global_rect()).intersection(bounds))
	_label.custom_minimum_size.x = minf(BUBBLE_MAX_WIDTH * _scale(), maxf(bounds.size.x - 2.0 * GAP, 1.0))
	_bubble.reset_size()
	_bubble.position = bubble_position(_bubble.size, cut, bounds, GAP)
	var state := [_cutout, _holes.duplicate(), size, _blocking]
	if state != _drawn_state:
		_drawn_state = state
		queue_redraw()


func _lose() -> void:
	_detach()
	target_lost.emit()


func _detach() -> void:
	_reset()
	var parent := get_parent()
	if parent != null:
		parent.remove_child(self)


func _reset() -> void:
	_active = false
	_blocking = false
	_target = null
	_keep = []
	_cutout = Rect2()
	_holes.clear()
	_drawn_state = []
	if is_instance_valid(_esc_dialog):
		(_esc_dialog as AcceptDialog).dialog_close_on_escape = _esc_dialog_prev
	_esc_dialog = null
	mouse_filter = MOUSE_FILTER_IGNORE
	set_process(false)
	set_process_input(false)
	queue_redraw()


static func _is_usable(obj) -> bool:
	if not is_instance_valid(obj) or not obj is Control:
		return false
	var control := obj as Control
	if not control.is_inside_tree():
		return false
	var win := control.get_window()
	return win != null and win.visible and control.is_visible_in_tree()


static func _scale() -> float:
	return EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0


## Ritaglio in coordinate della maschera: il bersaglio (o la sua parte
## `local_rect`) allargato di `padding` e limitato alla finestra.
static func cutout_rect(target_global: Rect2, local_rect: Rect2, padding: float, bounds: Rect2) -> Rect2:
	var r := target_global
	if local_rect.has_area():
		r = Rect2(target_global.position + local_rect.position, local_rect.size)
	return r.grow(padding).intersection(bounds)


## Pezzi di `area` non coperti da `holes`: le zone da scurire.
static func subtract_rects(area: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var pieces: Array[Rect2] = [area]
	for h in holes:
		if not h.has_area():
			continue
		var next: Array[Rect2] = []
		for p in pieces:
			if not p.intersects(h):
				next.append(p)
				continue
			var i := p.intersection(h)
			if i.position.y > p.position.y:
				next.append(Rect2(p.position.x, p.position.y, p.size.x, i.position.y - p.position.y))
			if i.end.y < p.end.y:
				next.append(Rect2(p.position.x, i.end.y, p.size.x, p.end.y - i.end.y))
			if i.position.x > p.position.x:
				next.append(Rect2(p.position.x, i.position.y, i.position.x - p.position.x, i.size.y))
			if i.end.x < p.end.x:
				next.append(Rect2(i.end.x, i.position.y, p.end.x - i.end.x, i.size.y))
		pieces = next
	return pieces


## Vero se un click in `point` va bloccato (fuori dal ritaglio e dai buchi).
static func blocks_point(point: Vector2, cutout: Rect2, holes: Array[Rect2]) -> bool:
	if cutout.has_point(point):
		return false
	for h in holes:
		if h.has_point(point):
			return false
	return true


## Posizione del fumetto: sotto, sopra, a destra o a sinistra del ritaglio, la
## prima che sta tutta nella finestra senza coprire il ritaglio. Se non c'è
## spazio, dentro la finestra il più vicino possibile sotto il ritaglio.
static func bubble_position(bubble_size: Vector2, cutout: Rect2, bounds: Rect2, gap: float) -> Vector2:
	var max_x := maxf(bounds.position.x, bounds.end.x - bubble_size.x)
	var max_y := maxf(bounds.position.y, bounds.end.y - bubble_size.y)
	var x := clampf(cutout.position.x, bounds.position.x, max_x)
	var y := clampf(cutout.position.y, bounds.position.y, max_y)
	var candidates: Array[Vector2] = [
		Vector2(x, cutout.end.y + gap),
		Vector2(x, cutout.position.y - gap - bubble_size.y),
		Vector2(cutout.end.x + gap, y),
		Vector2(cutout.position.x - gap - bubble_size.x, y),
	]
	for c in candidates:
		var r := Rect2(c, bubble_size)
		if bounds.encloses(r) and not r.intersects(cutout):
			return c
	return Vector2(x, clampf(cutout.end.y + gap, bounds.position.y, max_y))
