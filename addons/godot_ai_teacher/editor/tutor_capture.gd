@tool
class_name TutorCapture
extends Node
## Le catture per gli allegati di «Chiedi al tutor»: screenshot e video
## dell'editor (la finestra principale), screenshot e video del gioco in
## esecuzione (attraverso l'autoload TutorGameProbe e il canale del debugger,
## vedi TutorDebugger), immagini dal disco. Una cattura alla volta.
##
## «Parte dell'editor…» e «Parte del gioco…» catturano allo stesso modo
## l'immagine intera, a piena risoluzione, e poi aspettano che la persona ne
## scelga una parte: `region_requested` chiede la scelta, `choose_region` o
## `cancel_region` la concludono.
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
## Una cattura dell'editor (screenshot, o video dall'inizio alla fine) o la scelta
## di una parte dell'immagine, anche del gioco, comincia (true) o finisce (false): la finestra di «Chiedi al tutor» si toglie di mezzo.
## Emesso prima del ridisegno che precede il primo fotogramma.
signal editor_capturing(on: bool)
## L'immagine intera da cui la persona sceglie la parte da allegare.
signal region_requested(image: Image)

const MSG_NO_EDITOR_IMAGE := "Non riesco a catturare l'immagine dell'editor."
const MSG_NO_GAME := "Il gioco non è in esecuzione dall'editor."
const MSG_GAME_SILENT := "Il gioco non ha risposto. Fermalo e riavvialo dall'editor, poi riprova."
const MSG_GAME_NO_IMAGE := "Il gioco non ha prodotto un'immagine."
const MSG_GAME_CLOSED := "Il gioco si è chiuso prima che arrivasse un'immagine."
const MSG_STOPPED_EMPTY := "Registrazione fermata prima che arrivasse un fotogramma: non c'è niente da allegare."
const MSG_BAD_FILE := "Non riesco a leggere questa immagine: scegli un file PNG o JPG."
const FILE_EXTENSIONS := ["png", "jpg", "jpeg"]
## Prefisso dei messaggi del debugger, lo stesso dello script nel gioco (runtime/tutor_game_probe.gd).
const CAPTURE := "tutor_probe"
## Per una parte del gioco si chiede l'immagine intera: il lato massimo di un'immagine in
## Godot, e una qualità più alta perché il ritaglio sarà codificato di nuovo. Se il JPEG
## non sta in un messaggio del debugger lo riduce lo script nel gioco.
const PART_SIDE := Image.MAX_WIDTH
const PART_QUALITY := 0.95

## Seam per i test: editor_image() -> Image o null (anche awaitable); send_to_game(name, data) -> bool.
var editor_image: Callable = _editor_viewport_image
## Prima di ogni cattura dell'editor si chiede un ridisegno (redraw) e si aspetta
## draw_signal, ma al massimo draw_timeout secondi: in modalità a basso consumo un
## editor fermo non ridisegna, e la sua texture ha già l'ultimo fotogramma.
var redraw: Callable = _request_redraw
var draw_signal: Signal = RenderingServer.frame_post_draw
var draw_timeout := 0.25
## Secondi tra due fotogrammi del video dell'editor.
var tick_interval := TutorAttachments.FRAME_INTERVAL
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
var _drawn := false
var _timeout_timer := Timer.new()
var _editor_capture := false
# La richiesta al gioco in corso è per una parte dell'immagine.
var _want_part := false
# L'immagine da cui si sta scegliendo una parte (null = nessuna) e il tipo dell'allegato.
var _region_image: Image = null
var _region_kind := ""


func _init() -> void:
	_tick_timer.wait_time = TutorAttachments.FRAME_INTERVAL
	_tick_timer.timeout.connect(editor_tick)
	_timeout_timer.one_shot = true
	_timeout_timer.timeout.connect(_on_timeout)
	add_child(_tick_timer)
	add_child(_timeout_timer)


## Una cattura è in corso (registrazione, attesa di un'immagine o scelta di una parte).
func is_waiting() -> bool:
	return recording != "" or _pending != "" or _grabbing or _region_image != null


## Si sta aspettando un'immagine dell'editor.
func is_grabbing() -> bool:
	return _grabbing


# --- Editor ---


func editor_shot() -> void:
	if is_waiting():
		return
	_set_editor_capture(true)
	var img: Variant = await _grab()
	_set_editor_capture(false)
	if img == null:
		failed.emit(TutorLang.t(MSG_NO_EDITOR_IMAGE))
		return
	_emit_attachment("editor_shot", [img], MSG_NO_EDITOR_IMAGE)


## Una parte dell'editor: la finestra di «Chiedi al tutor» resta nascosta fino alla
## scelta (o all'annullamento).
func editor_part() -> void:
	if is_waiting():
		return
	_set_editor_capture(true)
	var img: Variant = await _grab()
	if img == null:
		_set_editor_capture(false)
		failed.emit(TutorLang.t(MSG_NO_EDITOR_IMAGE))
		return
	_ask_region("editor_shot", img)


func start_editor_video() -> void:
	if is_waiting():
		return
	recording = "editor"
	_frames = []
	_set_editor_capture(true)
	var img: Variant = await _grab()
	if recording != "editor":
		return
	if img == null:
		recording = ""
		_set_editor_capture(false)
		failed.emit(TutorLang.t(MSG_NO_EDITOR_IMAGE))
		return
	_frames.append(TutorAttachments.shrink(img, TutorAttachments.FRAME_SIDE, TutorAttachments.interpolation("editor_video")))
	_report()
	if auto_tick:
		_tick_timer.start(tick_interval)


## Un fotogramma dell'editor (ogni FRAME_INTERVAL secondi durante la registrazione).
func editor_tick() -> void:
	if recording != "editor" or _grabbing:
		return
	var img: Variant = await _grab()
	if recording != "editor" or img == null:
		return
	_frames.append(TutorAttachments.shrink(img, TutorAttachments.FRAME_SIDE, TutorAttachments.interpolation("editor_video")))
	_report()
	if _frames.size() >= TutorAttachments.MAX_FRAMES:
		_finish_video()


func stop_recording() -> void:
	if recording == "game" and send_to_game.is_valid():
		send_to_game.call("stop", [_request])
	if recording != "":
		_finish_video(MSG_STOPPED_EMPTY)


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
		failed.emit(TutorLang.t(MSG_GAME_CLOSED))


func game_shot() -> void:
	if is_waiting():
		return
	_want_part = false
	_ask_game("shot", [TutorAttachments.SHOT_SIDE], game_timeout)


func game_part() -> void:
	if is_waiting():
		return
	_want_part = true
	_ask_game("shot", [PART_SIDE, PART_QUALITY], game_timeout)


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
					failed.emit(TutorLang.t(MSG_GAME_NO_IMAGE))
				elif _want_part:
					_ask_game_region(_frames[0])
				else:
					_emit_attachment("game_shot", [_frames[0]], MSG_GAME_NO_IMAGE)
			elif _pending == "video":
				_finish_video()


# --- Una parte dell'immagine ---


## La parte scelta (in pixel dell'immagine di `region_requested`) diventa l'allegato.
func choose_region(rect: Rect2i) -> void:
	if _region_image == null:
		return
	var a := TutorAttachments.make_part(_region_kind, _region_image, rect)
	var error := MSG_NO_EDITOR_IMAGE if _region_kind == "editor_shot" else MSG_GAME_NO_IMAGE
	cancel_region()
	if a.is_empty():
		failed.emit(TutorLang.t(error))
	else:
		captured.emit(a)


## Nessuna scelta: non si allega nulla e non è un errore.
func cancel_region() -> void:
	if _region_image == null:
		return
	_region_image = null
	_set_editor_capture(false)


# --- Disco ---


## Un'immagine PNG o JPG scelta dalla persona: letta in memoria, mai copiata.
func add_file(path: String) -> void:
	if not path.get_extension().to_lower() in FILE_EXTENSIONS or not FileAccess.file_exists(path):
		failed.emit(TutorLang.t(MSG_BAD_FILE))
		return
	var img := Image.new()
	if img.load(path) != OK or img.is_empty():
		failed.emit(TutorLang.t(MSG_BAD_FILE))
		return
	_emit_attachment("file", [img], MSG_BAD_FILE)


# --- Internals ---


func _ask_game(what: String, args: Array, timeout: float) -> bool:
	if not game_ready or not send_to_game.is_valid():
		failed.emit(TutorLang.t(MSG_NO_GAME))
		return false
	_request += 1
	_frames = []
	if not send_to_game.call(what, [_request] + args):
		failed.emit(TutorLang.t(MSG_NO_GAME))
		return false
	_pending = "shot" if what == "shot" else "video"
	if is_inside_tree():
		_timeout_timer.start(timeout)
	return true


func _ask_region(kind: String, img: Image) -> void:
	_region_kind = kind
	_region_image = img
	region_requested.emit(img)


func _ask_game_region(jpg: PackedByteArray) -> void:
	_frames = []
	var img := Image.new()
	if img.load_jpg_from_buffer(jpg) != OK or img.is_empty():
		failed.emit(TutorLang.t(MSG_GAME_NO_IMAGE))
		return
	_set_editor_capture(true)
	_ask_region("game_shot", img)


func _on_timeout() -> void:
	if _pending == "shot":
		_pending = ""
		failed.emit(TutorLang.t(MSG_GAME_SILENT))
	elif _pending == "video":
		if _frames.is_empty():
			_reset_recording()
			failed.emit(TutorLang.t(MSG_GAME_SILENT))
		else:
			_finish_video()


## Chiude la registrazione in corso: i fotogrammi arrivati (almeno uno) diventano un allegato.
## `empty_message`: cosa dire se non ne è arrivato nessuno ("" = il motivo di serie).
func _finish_video(empty_message := "") -> void:
	var kind := recording + "_video" if recording != "" else "game_video"
	var frames := _frames
	_reset_recording()
	if frames.is_empty():
		if empty_message == "":
			empty_message = MSG_GAME_CLOSED if kind == "game_video" else MSG_NO_EDITOR_IMAGE
		failed.emit(TutorLang.t(empty_message))
		return
	_emit_attachment(kind, frames, MSG_GAME_NO_IMAGE if kind == "game_video" else MSG_NO_EDITOR_IMAGE)


func _reset_recording() -> void:
	_tick_timer.stop()
	_timeout_timer.stop()
	_pending = ""
	_frames = []
	if recording == "editor":
		_set_editor_capture(false)
	if recording != "":
		recording = ""
		recording_changed.emit("", 0.0)


func _set_editor_capture(on: bool) -> void:
	if on != _editor_capture:
		_editor_capture = on
		editor_capturing.emit(on)


func _report() -> void:
	recording_changed.emit(recording, _frames.size() * TutorAttachments.FRAME_INTERVAL)


func _emit_attachment(kind: String, frames: Array, error: String) -> void:
	var a := TutorAttachments.make(kind, frames)
	if a.is_empty():
		failed.emit(TutorLang.t(error))
	else:
		captured.emit(a)


func _set_ready(value: bool) -> void:
	if game_ready != value:
		game_ready = value
		game_changed.emit(value)


## L'immagine (non vuota) da `editor_image`, o null: prima chiede un ridisegno e
## aspetta il fotogramma disegnato o la scadenza, così `_grabbing` non resta mai appeso.
func _grab() -> Variant:
	_grabbing = true
	if redraw.is_valid():
		redraw.call()
	await _wait_drawn()
	var img: Variant = await editor_image.call()
	_grabbing = false
	return img if img is Image and not (img as Image).is_empty() else null


## Finisce al primo tra `draw_signal` e `draw_timeout` secondi; non lascia connessioni.
## Si aspetta sui fotogrammi del SceneTree (che girano anche con l'editor fermo in
## modalità a basso consumo, che salta solo il disegno): il segnale di disegno alza
## solo un flag, così nessuno riprende dentro un'emissione di questo nodo.
func _wait_drawn() -> void:
	if not is_inside_tree():
		return
	_drawn = false
	var tree := get_tree()
	var deadline := Time.get_ticks_msec() + int(draw_timeout * 1000.0)
	if not draw_signal.is_null() and not draw_signal.is_connected(_on_drawn):
		draw_signal.connect(_on_drawn)
	while not _drawn and Time.get_ticks_msec() < deadline and is_inside_tree():
		await tree.process_frame
	if not draw_signal.is_null() and draw_signal.is_connected(_on_drawn):
		draw_signal.disconnect(_on_drawn)


func _on_drawn() -> void:
	_drawn = true


## Chiede all'editor di ridisegnarsi anche se fermo (modalità a basso consumo).
static func _request_redraw() -> void:
	if Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		EditorInterface.get_base_control().queue_redraw()


## La texture della finestra principale dell'editor: l'ultimo fotogramma disegnato.
## null senza schermo (headless).
static func _editor_viewport_image() -> Variant:
	if not Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return null
	var vp := EditorInterface.get_base_control().get_viewport()
	var tex := vp.get_texture() if vp else null
	return tex.get_image() if tex else null
