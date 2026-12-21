@tool
class_name TutorWaitRow
extends HBoxContainer
## La riga d'attesa di una richiesta a Claude: «Attendi la risposta… N s», con
## « · secondo tentativo» al secondo tentativo, e il pulsante *Annulla*. Il contatore
## conta i secondi con un Timer; non sa nulla della richiesta, la annuncia soltanto con
## `cancel_pressed`.

signal cancel_pressed()

const WAITING := "Attendi la risposta…"
const CANCEL := "Annulla"
const SECOND_ATTEMPT := " · secondo tentativo"

var label := Label.new()
var cancel_button := Button.new()

var _timer := Timer.new()
var _text := WAITING
var _seconds := 0
var _attempt := 1


func _init() -> void:
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 1
	add_child(label)
	cancel_button.pressed.connect(cancel_pressed.emit)
	add_child(cancel_button)
	_timer.wait_time = 1.0
	_timer.one_shot = false
	_timer.timeout.connect(_tick)
	add_child(_timer)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	retranslate()
	visible = false


func retranslate() -> void:
	cancel_button.text = TutorLang.t(CANCEL)
	_refresh()


func apply_style(p: Dictionary) -> void:
	TutorStyle.label(label, p, "dim")


## Mostra la riga con `text` (in italiano: la traduce la riga) e il contatore a zero.
func start(text: String) -> void:
	_text = text
	_seconds = 0
	_attempt = 1
	visible = true
	if is_inside_tree():
		_timer.start()
	_refresh()


func stop() -> void:
	_timer.stop()
	visible = false


## Cambia la scritta senza azzerare il contatore (da «sta pensando» a «compatto»).
func set_text(text: String) -> void:
	_text = text
	_refresh()


## `n` >= 2: il tentativo ripetuto dopo un errore; 1 toglie il suffisso.
func set_attempt(n: int) -> void:
	_attempt = n
	_refresh()


func elapsed_text() -> String:
	return label.text


func _tick() -> void:
	_seconds += 1
	_refresh()


func _refresh() -> void:
	label.text = "%s %d s" % [TutorLang.t(_text), _seconds] + (TutorLang.t(SECOND_ATTEMPT) if _attempt >= 2 else "")
