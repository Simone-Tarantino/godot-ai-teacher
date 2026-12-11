@tool
class_name ExploreMode
extends Node
## "Cos'è questo?": con la modalità attiva un click su un controllo della
## finestra principale dell'editor non lo aziona ma apre un fumetto che dice
## cos'è. I controlli del catalogo hanno subito la loro descrizione; per gli
## altri si chiede a Claude, passando dal cancello di consenso e API key.
##
## Un intercettatore trasparente copre la finestra principale e ferma i click
## sinistri, destri e centrali, tranne sui `keep_clickable` (il pannello Tutor)
## e sui pulsanti del fumetto. La rotellina e i gesti del trackpad passano,
## così si può scorrere; anche la tastiera passa, tranne `Esc` che spegne la
## modalità. Le finestre di dialogo non sono coperte in questa versione.

## La modalità si è spenta (Esc, interruttore o pannello nascosto).
signal deactivated()

const MSG_ASKING := "Sto chiedendo a Claude…"
const MSG_NEEDS_CLAUDE := "Questo elemento non è nel catalogo: per spiegarlo serve Claude."
const TEXT_LIMIT := 200
const ANCESTOR_LEVELS := 6
const PADDING := 4.0
const GAP := 8.0
const BUBBLE_MAX_WIDTH := 320.0

var active := false: set = set_active
## Dove cercare il controllo cliccato; null = `EditorInterface.get_base_control()`.
var search_root: Control = null

var _catalog = null
var _ai = null
var _overlay = null
var _keep: Array[Control] = []
var _gate := Callable()
var _pause := Callable()
var _resume := Callable()
var _interceptor: Interceptor = null
var _bubble: PanelContainer = null
var _label: Label = null
var _deep_button: Button = null
var _target: Control = null
var _id := ""
var _info := {}
# Cresce a ogni click, chiusura e richiesta: una risposta vecchia si ignora.
var _serial := 0
var _quiet := false


## `catalog` ha `identify(control) -> String`; `ai` ha `explain(info, deep)`
## awaitable; `overlay` (maschera del tutorial) serve solo a toglierla quando la
## modalità si accende. `gate(intent, on_refused)` è `TutorFlow.ask`: senza
## gate l'intenzione parte subito. `pause` e `resume` fermano e riprendono le
## evidenziazioni del tutorial.
func setup(catalog, ai, overlay, keep_clickable: Array[Control], gate := Callable(),
		pause := Callable(), resume := Callable()) -> void:
	_catalog = catalog
	_ai = ai
	_overlay = overlay
	_keep = keep_clickable.duplicate()
	_gate = gate
	_pause = pause
	_resume = resume


func set_active(on: bool) -> void:
	if on == active:
		return
	if on and not _root_ok():
		deactivated.emit()  # Nessuna finestra su cui lavorare: l'interruttore torna spento.
		return
	active = on
	if on:
		if _pause.is_valid():
			_pause.call()
		if is_instance_valid(_overlay):
			_overlay.clear()
		_build_interceptor()
		set_process(true)
	else:
		_teardown()
		if _quiet:
			return
		if _resume.is_valid():
			_resume.call()
		deactivated.emit()


func _ready() -> void:
	set_process(active)


func _exit_tree() -> void:
	# Plugin disattivato: si spegne senza riprendere nulla e senza segnali.
	_quiet = true
	active = false
	_quiet = false


func get_interceptor() -> Control:
	return _interceptor


func is_bubble_visible() -> bool:
	return is_instance_valid(_bubble) and _bubble.visible


func get_bubble_text() -> String:
	return _label.text if is_instance_valid(_label) else ""


func get_deep_button() -> Button:
	return _deep_button


## Click in `global_pos` (coordinate globali dei Control): cosa c'è lì sotto.
func click_at(global_pos: Vector2) -> void:
	if not active:
		return
	_serial += 1
	var c := find_control_at(_root(), global_pos, [_interceptor, _overlay])
	if c == null:
		close_bubble()
		return
	_target = c
	_id = str(_catalog.identify(c)) if _catalog != null else ""
	_info = describe_control(c)
	_deep_button.visible = true
	_deep_button.disabled = false
	_bubble.visible = true
	if TutorIds.TARGETS.has(_id):
		_set_text(TutorIds.TARGETS[_id].desc)
	else:
		_id = ""
		_set_text(MSG_NEEDS_CLAUDE)
		_request(false)
	_update()


func close_bubble() -> void:
	_serial += 1
	_target = null
	if is_instance_valid(_bubble):
		_bubble.visible = false
	if is_instance_valid(_interceptor):
		_interceptor.set_frame(Rect2())


## Il controllo visibile più profondo che contiene `global_pos` (a parità di
## profondità vince l'ultimo figlio); null se nessuno. Non si scende nei nodi
## di `exclude` né, fuori dal loro rettangolo, nei controlli che ritagliano i
## figli (per esempio ScrollContainer). I controlli con `MOUSE_FILTER_IGNORE`
## non sono candidati (il click non li raggiungerebbe), i loro figli sì.
static func find_control_at(root: Control, global_pos: Vector2, exclude: Array = []) -> Control:
	return _find(root, global_pos, exclude, 0)[0]


static func _find(c: Control, p: Vector2, exclude: Array, depth: int) -> Array:
	if c == null or not c.visible or exclude.has(c):
		return [null, -1]
	var inside := c.get_global_rect().has_point(p)
	var best: Array = [c, depth] if inside and c.mouse_filter != Control.MOUSE_FILTER_IGNORE else [null, -1]
	if c.clip_contents and not inside:
		return best
	for child in c.get_children(true):
		if child is Control:
			var hit := _find(child, p, exclude, depth + 1)
			if hit[0] != null and hit[1] >= best[1]:
				best = hit
	return best


## Ciò che serve a spiegare un controllo: `{"class", "text", "tooltip",
## "ancestors"}` (classi degli antenati, fino a 6 livelli). Privacy: `text` c'è
## solo se il controllo ha la proprietà, troncato a 200 caratteri, ed è sempre
## vuoto per LineEdit e TextEdit (CodeEdit compreso): il contenuto dei campi e
## degli script non serve a dire cos'è il controllo e non va inviato.
static func describe_control(c: Control) -> Dictionary:
	var text := ""
	if "text" in c and not (c is LineEdit or c is TextEdit):
		text = str(c.get("text")).left(TEXT_LIMIT)
	var ancestors: Array[String] = []
	var n := c.get_parent()
	while n != null and ancestors.size() < ANCESTOR_LEVELS:
		ancestors.append(n.get_class())
		n = n.get_parent()
	return {"class": c.get_class(), "text": text, "tooltip": c.tooltip_text, "ancestors": ancestors}


func _process(_delta: float) -> void:
	if active:
		_update()


func _update() -> void:
	if not is_instance_valid(_interceptor):
		return
	var parent := _interceptor.get_parent()
	if parent != null and _interceptor.get_index(true) != parent.get_child_count(true) - 1:
		parent.move_child(_interceptor, -1)
	if _target == null or not _bubble.visible:
		return
	if not is_instance_valid(_target) or not _target.is_visible_in_tree():
		close_bubble()
		return
	var bounds := Rect2(Vector2.ZERO, _interceptor.size)
	var frame := (_interceptor.get_global_transform().affine_inverse() * _target.get_global_rect()) \
		.grow(PADDING).intersection(bounds)
	_interceptor.set_frame(frame)
	var scale := EditorInterface.get_editor_scale() if Engine.is_editor_hint() else 1.0
	_label.custom_minimum_size.x = minf(BUBBLE_MAX_WIDTH * scale, maxf(bounds.size.x - 2.0 * GAP, 1.0))
	_bubble.reset_size()
	_bubble.position = TutorOverlay.bubble_position(_bubble.size, frame, bounds, GAP)


func _request(deep: bool) -> void:
	_serial += 1
	var serial := _serial
	var info := _info.duplicate(true)
	if deep and _id != "":
		info["id"] = _id
	var intent := func() -> void: _ask(info, deep, serial)
	var refused := func(message: String) -> void:
		if serial == _serial and active:
			_set_text(message)
	if _gate.is_valid():
		_gate.call(intent, refused)
	else:
		intent.call()


func _ask(info: Dictionary, deep: bool, serial: int) -> void:
	if serial != _serial or not active or _ai == null:
		return
	_set_text(MSG_ASKING)
	_deep_button.disabled = true
	var r: Variant = await _ai.explain(info, deep)
	if serial != _serial or not active:
		return
	_deep_button.disabled = false
	_deep_button.visible = not deep
	var ok: bool = r is Dictionary and r.get("ok") == true and r.get("data") is Dictionary
	if ok:
		_set_text(str(r.data.get("text", "")))
	else:
		_set_text(str(r.get("error", "")) if r is Dictionary else "")


func _root() -> Control:
	return search_root if is_instance_valid(search_root) else EditorInterface.get_base_control()


func _root_ok() -> bool:
	var r := _root()
	return r != null and r.is_inside_tree()


func _set_text(text: String) -> void:
	_label.text = text
	_update()


func _build_interceptor() -> void:
	_interceptor = Interceptor.new()
	_interceptor.keep = _keep
	_interceptor.clicked.connect(click_at)
	# Differito: l'intercettatore non si libera dentro il proprio `_input`.
	_interceptor.escape_pressed.connect(set_active.bind(false), CONNECT_DEFERRED)
	_bubble = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = TutorOverlay.BUBBLE_BG
	style.border_color = TutorOverlay.BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	_bubble.add_theme_stylebox_override("panel", style)
	_bubble.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_bubble.visible = false
	var box := VBoxContainer.new()
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override("font_color", TutorOverlay.BUBBLE_FG)
	box.add_child(_label)
	var buttons := HBoxContainer.new()
	_deep_button = Button.new()
	_deep_button.text = "Approfondisci"
	_deep_button.pressed.connect(_request.bind(true))
	var close := Button.new()
	close.text = "Chiudi"
	close.pressed.connect(close_bubble)
	buttons.add_child(_deep_button)
	buttons.add_child(close)
	box.add_child(buttons)
	_bubble.add_child(box)
	_interceptor.add_child(_bubble)
	_root().get_window().add_child(_interceptor, false, Node.INTERNAL_MODE_BACK)
	_interceptor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _teardown() -> void:
	_serial += 1
	_target = null
	set_process(false)
	if is_instance_valid(_interceptor):
		_interceptor.free()
	_interceptor = null
	_bubble = null
	_label = null
	_deep_button = null


## Copre la finestra principale. Ferma i click (sinistro: chiede cosa c'è
## sotto; destro e centrale: ignorati) tranne sui `keep`; i figli (il fumetto)
## li ricevono prima di lui. Rotellina e gesti passano al controllo sotto.
class Interceptor extends Control:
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
