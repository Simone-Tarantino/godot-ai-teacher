@tool
class_name TutorCapture
extends Node
## Le catture per gli allegati di «Chiedi al tutor»: screenshot e video
## dell'editor (la finestra principale), screenshot e video del gioco in
## esecuzione (attraverso l'autoload TutorGameProbe e il canale del debugger,
## vedi TutorDebugger), immagini dal disco. Una cattura alla volta.
##
## Ogni cattura riuscita diventa un allegato (TutorAttachments.make) emesso con
## `captured`; chi lo riceve decide se c'è posto. Le immagini restano in
## memoria: niente viene scritto su disco.

signal captured(attachment: Dictionary)
signal failed(message: String)
## Durante una registrazione: "editor" o "game" e i secondi registrati; alla fine "" e 0.
signal recording_changed(kind: String, seconds: float)
## Il gioco con lo script del tutor è partito o si è fermato.
signal game_changed(ready: bool)

const MSG_NO_EDITOR_IMAGE := "Non riesco a catturare l'immagine dell'editor."
const MSG_NO_GAME := "Il gioco non è in esecuzione dall'editor."
const MSG_GAME_SILENT := "Il gioco non ha risposto. Fermalo e riavvialo dall'editor, poi riprova."
const MSG_GAME_NO_IMAGE := "Il gioco non ha prodotto un'immagine."
const MSG_GAME_CLOSED := "Il gioco si è chiuso prima che arrivasse un'immagine."
const MSG_BAD_FILE := "Non riesco a leggere questa immagine: scegli un file PNG o JPG."
const FILE_EXTENSIONS := ["png", "jpg", "jpeg"]
## Prefisso dei messaggi del debugger, lo stesso dello script nel gioco (runtime/tutor_game_probe.gd).
const CAPTURE := "tutor_probe"

## Seam per i test: editor_image() -> Image o null (anche awaitable); send_to_game(name, data) -> bool.
var editor_image: Callable = _editor_viewport_image
var send_to_game := Callable()
## false nei test: i fotogrammi dell'editor arrivano solo da `editor_tick()`.
var auto_tick := true
## Secondi di attesa della risposta del gioco (per un video si aggiunge la sua durata).
var game_timeout := 5.0
## Il gioco gira dall'editor e il suo script ha risposto.
var game_ready := false
## "", "editor" o "game".
var recording := ""

var _request := 0
var _pending := ""  # "", "shot", "video" (richieste al gioco)
var _frames: Array = []
var _grabbing := false
var _tick_timer := Timer.new()
var _timeout_timer := Timer.new()


func _init() -> void:
	_tick_timer.wait_time = TutorAttachments.FRAME_INTERVAL
	_tick_timer.timeout.connect(editor_tick)
	_timeout_timer.one_shot = true
	_timeout_timer.timeout.connect(_on_timeout)
	add_child(_tick_timer)
	add_child(_timeout_timer)


## Una cattura è in corso (registrazione o attesa di un'immagine).
func is_waiting() -> bool:
	return recording != "" or _pending != "" or _grabbing


# --- Editor ---


func editor_shot() -> void:
	if is_waiting():
		return
	var img: Variant = await _grab()
	if img == null:
		failed.emit(MSG_NO_EDITOR_IMAGE)
		return
	_emit_attachment("editor_shot", [img], MSG_NO_EDITOR_IMAGE)


func start_editor_video() -> void:
	if is_waiting():
		return
	recording = "editor"
	_frames = []
	var img: Variant = await _grab()
	if recording != "editor":
		return
	if img == null:
		recording = ""
		failed.emit(MSG_NO_EDITOR_IMAGE)
		return
	_frames.append(TutorAttachments.shrink(img, TutorAttachments.FRAME_SIDE))
	_report()
	if auto_tick:
		_tick_timer.start()


## Un fotogramma dell'editor (ogni FRAME_INTERVAL secondi durante la registrazione).
func editor_tick() -> void:
	if recording != "editor" or _grabbing:
		return
	var img: Variant = await _grab()
	if recording != "editor" or img == null:
		return
	_frames.append(TutorAttachments.shrink(img, TutorAttachments.FRAME_SIDE))
	_report()
	if _frames.size() >= TutorAttachments.MAX_FRAMES:
		_finish_video()


func stop_recording() -> void:
	if recording == "game" and send_to_game.is_valid():
		send_to_game.call("stop", [_request])
	if recording != "":
		_finish_video()


# --- Gioco ---


func game_started() -> void:
	pass  # Pronto solo quando lo script nel gioco dice «hello».


func game_stopped() -> void:
	_set_ready(false)
	if _pending == "video":
		_finish_video()
	elif _pending == "shot":
		_pending = ""
		_timeout_timer.stop()
		failed.emit(MSG_GAME_CLOSED)


func game_shot() -> void:
	if is_waiting():
		return
	if not _ask_game("shot", [TutorAttachments.SHOT_SIDE], game_timeout):
		return


func start_game_video() -> void:
	if is_waiting():
		return
	var span := TutorAttachments.MAX_FRAMES * TutorAttachments.FRAME_INTERVAL
	if _ask_game("record", [TutorAttachments.FRAME_SIDE, TutorAttachments.MAX_FRAMES, TutorAttachments.FRAME_INTERVAL],
			span + game_timeout):
		recording = "game"
		_report()


## Messaggi dello script nel gioco, senza prefisso: hello, frame [id, indice, jpg], done [id].
func on_game_message(name: String, data: Array) -> void:
	match name.trim_prefix(CAPTURE + ":"):
		"hello":
			_set_ready(true)
		"frame":
			if data.size() < 3 or int(data[0]) != _request or _pending == "" or not data[2] is PackedByteArray:
				return
			if _frames.size() < TutorAttachments.MAX_FRAMES:
				_frames.append(data[2])
			if _pending == "video":
				_report()
		"done":
			if data.is_empty() or int(data[0]) != _request:
				return
			if _pending == "shot":
				_pending = ""
				_timeout_timer.stop()
				if _frames.is_empty():
					failed.emit(MSG_GAME_NO_IMAGE)
				else:
					_emit_attachment("game_shot", [_frames[0]], MSG_GAME_NO_IMAGE)
			elif _pending == "video":
				_finish_video()


# --- Disco ---


## Un'immagine PNG o JPG scelta dalla persona: letta in memoria, mai copiata.
func add_file(path: String) -> void:
	if not path.get_extension().to_lower() in FILE_EXTENSIONS or not FileAccess.file_exists(path):
		failed.emit(MSG_BAD_FILE)
		return
	var img := Image.new()
	if img.load(path) != OK or img.is_empty():
		failed.emit(MSG_BAD_FILE)
		return
	_emit_attachment("file", [img], MSG_BAD_FILE)


# --- Internals ---


func _ask_game(what: String, args: Array, timeout: float) -> bool:
	if not game_ready or not send_to_game.is_valid():
		failed.emit(MSG_NO_GAME)
		return false
	_request += 1
	_frames = []
	if not send_to_game.call(what, [_request] + args):
		failed.emit(MSG_NO_GAME)
		return false
	_pending = "shot" if what == "shot" else "video"
	if is_inside_tree():
		_timeout_timer.start(timeout)
	return true


func _on_timeout() -> void:
	if _pending == "shot":
		_pending = ""
		failed.emit(MSG_GAME_SILENT)
	elif _pending == "video":
		if _frames.is_empty():
			_reset_recording()
			failed.emit(MSG_GAME_SILENT)
		else:
			_finish_video()


## Chiude la registrazione in corso: i fotogrammi arrivati (almeno uno) diventano un allegato.
func _finish_video() -> void:
	var kind := recording + "_video" if recording != "" else "game_video"
	var frames := _frames
	_reset_recording()
	if frames.is_empty():
		failed.emit(MSG_GAME_CLOSED if kind == "game_video" else MSG_NO_EDITOR_IMAGE)
		return
	_emit_attachment(kind, frames, MSG_GAME_NO_IMAGE if kind == "game_video" else MSG_NO_EDITOR_IMAGE)


func _reset_recording() -> void:
	_tick_timer.stop()
	_timeout_timer.stop()
	_pending = ""
	_frames = []
	if recording != "":
		recording = ""
		recording_changed.emit("", 0.0)


func _report() -> void:
	recording_changed.emit(recording, _frames.size() * TutorAttachments.FRAME_INTERVAL)


func _emit_attachment(kind: String, frames: Array, error: String) -> void:
	var a := TutorAttachments.make(kind, frames)
	if a.is_empty():
		failed.emit(error)
	else:
		captured.emit(a)


func _set_ready(value: bool) -> void:
	if game_ready != value:
		game_ready = value
		game_changed.emit(value)


## L'immagine (non vuota) da `editor_image`, o null.
func _grab() -> Variant:
	_grabbing = true
	var img: Variant = await editor_image.call()
	_grabbing = false
	return img if img is Image and not (img as Image).is_empty() else null


## La finestra principale dell'editor, dopo che il fotogramma è stato disegnato
## (il menu da cui si è scelto è già chiuso). null senza schermo (headless).
static func _editor_viewport_image() -> Variant:
	if not Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return null
	await RenderingServer.frame_post_draw
	var vp := EditorInterface.get_base_control().get_viewport()
	var tex := vp.get_texture() if vp else null
	return tex.get_image() if tex else null
