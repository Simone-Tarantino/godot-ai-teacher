@tool
class_name TutorPreviewWindow
extends Window
## L'anteprima di un allegato non ancora inviato: l'immagine grande, o i
## fotogrammi di un video in ciclo con play/pausa e un cursore. Mostra i JPEG
## dell'allegato, cioè proprio quello che il modello riceverà. Non blocca
## nulla; `Esc` o la X la chiudono. Niente va su disco.
## È solo una vista: «Togli l'allegato» è un segnale, e chi la usa
## (TutorAskWindow) la chiude quando l'allegato viene tolto o inviato.

signal remove_requested(attachment: Dictionary)

const TITLE := "Anteprima: %s"
const PLAY := "Riproduci"
const PAUSE := "Pausa"
const PLAY_ICONS := ["Play"]
const PAUSE_ICONS := ["Pause"]
const REMOVE := "Togli l'allegato"
const COUNTER := "%d/%d"
## Dimensioni (prima della scala dell'editor); all'apertura si adatta all'immagine, fino a MAX_SIZE.
const MIN_SIZE := Vector2(320, 240)
const MAX_SIZE := Vector2(1000, 720)

var picture := TutorPicture.new()
var play_button := Button.new()
var slider := HSlider.new()
var counter := Label.new()
var remove_button := Button.new()
var palette: Dictionary

var _background := PanelContainer.new()
var _col := VBoxContainer.new()
var _attachment := {}
var _frames: Array[Texture2D] = []
var _index := 0
var _timer := Timer.new()


func _init(p := {}) -> void:
	name = "TutorPreviewWindow"
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	visible = false
	transient = true
	exclusive = false
	popup_window = false
	palette = p if not p.is_empty() else TutorStyle.palette()
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_background)
	_background.add_child(_col)
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Le immagini sono spesso rimpicciolite: con le mipmap i testi restano leggibili.
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_col.add_child(picture)
	var row := HBoxContainer.new()
	play_button.pressed.connect(func() -> void: set_playing(not is_playing()))
	row.add_child(play_button)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.step = 1
	slider.value_changed.connect(_on_slider)
	row.add_child(slider)
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(counter)
	remove_button.size_flags_horizontal = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	remove_button.pressed.connect(func() -> void: remove_requested.emit(_attachment))
	row.add_child(remove_button)
	_col.add_child(row)
	_timer.wait_time = TutorAttachments.FRAME_INTERVAL
	_timer.timeout.connect(_next_frame)
	add_child(_timer)
	close_requested.connect(close)
	remove_button.text = TutorLang.t(REMOVE)
	apply_style(palette)


func apply_style(p: Dictionary) -> void:
	palette = p
	min_size = Vector2i(TutorStyle.px(p, MIN_SIZE.x), TutorStyle.px(p, MIN_SIZE.y))
	var bg := TutorStyle.box(p, p["base"], Color(0, 0, 0, 0), TutorStyle.CARD_MARGIN * 0.7)
	bg.set_corner_radius_all(0)  # Riempie la finestra.
	_background.add_theme_stylebox_override("panel", bg)
	_col.add_theme_constant_override("separation", TutorStyle.px(p, TutorStyle.CARD_GAP))
	TutorStyle.label(counter, p, "caption")
	_refresh_play()


func retranslate() -> void:
	title = TutorLang.again(title)
	remove_button.text = TutorLang.t(REMOVE)
	_refresh_play()


## Mostra l'allegato `a` (da TutorAttachments.make); `what` è il suo nome per il
## titolo. Un video parte da solo. false se non c'è niente da mostrare.
func open(a: Dictionary, what := "") -> bool:
	var frames: Array[Texture2D] = []
	for f in a.get("frames", []):
		var img := Image.new()
		if img.load_jpg_from_buffer(Marshalls.base64_to_raw(str(f))) == OK and not img.is_empty():
			img.generate_mipmaps()
			frames.append(ImageTexture.create_from_image(img))
	if frames.is_empty():
		return false
	_attachment = a
	_frames = frames
	title = TutorLang.message(TITLE, [what])
	var video := frames.size() > 1
	for c in [play_button, slider, counter]:
		c.visible = video
	remove_button.size_flags_horizontal = Control.SIZE_FILL if video else Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	slider.max_value = maxi(1, frames.size() - 1)
	_show_frame(0)
	if not visible:
		popup_centered_clamped(_start_size(frames[0].get_size()), 0.9)
	if is_inside_tree() and visible:
		grab_focus()
		if video:
			play_button.grab_focus()
	set_playing(video)
	return true


## Chiude e lascia andare le immagini.
func close() -> void:
	_timer.stop()
	hide()
	_attachment = {}
	_frames = []
	picture.texture = null


## L'allegato mostrato, o {} se è chiusa.
func attachment() -> Dictionary:
	return _attachment


func frame_index() -> int:
	return _index


func is_playing() -> bool:
	return not _timer.is_stopped()


func set_playing(on: bool) -> void:
	if on and _frames.size() > 1 and is_inside_tree():
		_timer.start()
	else:
		_timer.stop()
	_refresh_play()


## `Esc` chiude. Se c'è un riferimento evidenziato lo prende prima TutorEscWatcher.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if visible and key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		set_input_as_handled()
		close()


func _next_frame() -> void:
	if not _frames.is_empty():
		_show_frame((_index + 1) % _frames.size())


func _show_frame(index: int) -> void:
	_index = index
	picture.texture = _frames[index]
	slider.set_value_no_signal(index)
	counter.text = COUNTER % [index + 1, _frames.size()]


## Spostato a mano: il video si ferma sul fotogramma scelto.
func _on_slider(value: float) -> void:
	set_playing(false)
	_show_frame(clampi(int(value), 0, _frames.size() - 1))


func _refresh_play() -> void:
	var label := TutorLang.t(PAUSE if is_playing() else PLAY)
	play_button.set_meta(TutorStyle.ICON_META, label)
	TutorStyle.icon_button(play_button, PAUSE_ICONS if is_playing() else PLAY_ICONS, label)


## L'immagine al 100% più i comandi, se ci sta; altrimenti MAX_SIZE.
func _start_size(image: Vector2) -> Vector2i:
	var chrome := _background.get_combined_minimum_size()
	var most := Vector2(TutorStyle.px(palette, MAX_SIZE.x), TutorStyle.px(palette, MAX_SIZE.y))
	return Vector2i((image + chrome).clamp(Vector2(min_size), most).ceil())
