extends Node
## Autoload «TutorGameProbe», aggiunto dal plugin Godot AI Tutor: manda al
## pannello Tutor screenshot e brevi video del gioco quando la persona li
## allega a una domanda. Parla solo con l'editor, attraverso il canale del
## debugger (messaggi con prefisso CAPTURE).
##
## Innocuo: se il debugger non è attivo (gioco esportato o avviato fuori
## dall'editor) non registra niente e non fa niente. Nessun nodo, niente
## _process: lavora solo quando l'editor chiede un'immagine. Le immagini sono
## ridotte e codificate in JPEG qui, un fotogramma per messaggio (il canale del
## debugger accetta messaggi fino a 8 MiB). Non scrive nulla su disco.

const CAPTURE := "tutor_probe"
const QUALITY := 0.8
const FRAME_QUALITY := 0.7
## Riduzione: Lanczos per uno screenshot, bilineare (più leggera, il gioco non scatta) per i video.
const SHOT_INTERPOLATION := Image.INTERPOLATE_LANCZOS
const FRAME_INTERPOLATION := Image.INTERPOLATE_BILINEAR

## Seam per i test: send(message, data); grab() -> Image o null; wait() awaitable
## (in gioco aspetta che il fotogramma sia disegnato).
var sender := Callable()
var grabber := Callable()
var waiter := Callable()

var _registered := false
var _recording := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	set_physics_process(false)
	if Engine.is_editor_hint() or not EngineDebugger.is_active():
		return
	if not sender.is_valid():
		sender = EngineDebugger.send_message
	if not grabber.is_valid():
		grabber = _viewport_image
	if not waiter.is_valid():
		waiter = _after_draw
	EngineDebugger.register_message_capture(CAPTURE, on_message)
	_registered = true
	sender.call(CAPTURE + ":hello", [])


func _exit_tree() -> void:
	_recording = 0
	if _registered and EngineDebugger.has_capture(CAPTURE):
		EngineDebugger.unregister_message_capture(CAPTURE)
	_registered = false


## Messaggi dall'editor: shot [id, lato], record [id, lato, fotogrammi, intervallo], stop [id].
func on_message(message: String, data: Array) -> bool:
	var m := message.trim_prefix(CAPTURE + ":")
	match m:
		"shot":
			if data.size() < 2:
				return false
			_shot(int(data[0]), int(data[1]))
		"record":
			if data.size() < 4:
				return false
			_record(int(data[0]), int(data[1]), int(data[2]), float(data[3]))
		"stop":
			if data.size() >= 1 and int(data[0]) == _recording:
				_recording = 0
		_:
			return false
	return true


func _shot(id: int, side: int) -> void:
	await waiter.call()
	_send_frame(id, 0, side, QUALITY, SHOT_INTERPOLATION)
	sender.call(CAPTURE + ":done", [id])


func _record(id: int, side: int, count: int, interval: float) -> void:
	_recording = id
	for i in clampi(count, 1, 10):
		if i > 0:
			await get_tree().create_timer(interval, true, false, true).timeout
		if _recording != id or not is_inside_tree():
			break
		await waiter.call()
		if _recording != id:
			break
		_send_frame(id, i, side, FRAME_QUALITY, FRAME_INTERPOLATION)
	if _recording == id:
		_recording = 0
	sender.call(CAPTURE + ":done", [id])


func _send_frame(id: int, index: int, side: int, quality: float, interp: int) -> void:
	var img: Variant = grabber.call()
	if not img is Image or (img as Image).is_empty():
		return
	var jpg := _shrink(img, side, interp).save_jpg_to_buffer(quality)
	if not jpg.is_empty():
		sender.call(CAPTURE + ":frame", [id, index, jpg])


static func _shrink(src: Image, side: int, interp: int) -> Image:
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGB8 and img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var long := maxi(img.get_width(), img.get_height())
	if long > side and long > 0:
		var k := float(side) / float(long)
		img.resize(maxi(1, roundi(img.get_width() * k)), maxi(1, roundi(img.get_height() * k)),
			interp)
	return img


## null senza schermo (gioco headless): non c'è niente da catturare.
func _viewport_image() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var tex := get_viewport().get_texture() if get_viewport() else null
	return tex.get_image() if tex else null


## Senza schermo nessun fotogramma viene disegnato: non si aspetta.
func _after_draw() -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		return
	await RenderingServer.frame_post_draw
