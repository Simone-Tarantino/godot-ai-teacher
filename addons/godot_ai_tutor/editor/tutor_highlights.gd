@tool
class_name TutorHighlights
extends RefCounted
## Le evidenziazioni del passo corrente e quando mostrarle: partono con il
## passo, si tolgono con *Nascondi evidenziazione* o `Esc`, si rimettono con
## *Mostra evidenziazione*; "Cos'è questo?" le ferma e, quando si spegne, le
## riprende se stavano girando (non se la persona le aveva nascoste).

var _runner
var _dock
var _explore_on := Callable()
var _before_show := Callable()
var _highlights: Array = []
# Fermate da "Cos'è questo?": si riprendono quando si spegne.
var _paused := false


## `runner`: HighlightRunner o simile (run, stop, is_polling); `dock`: con
## show_highlight_hidden(text); `explore_on() -> bool`: la modalità è attiva;
## `before_show()`: chiamato prima di mostrarle (ricrea la maschera se serve).
func setup(runner, dock, explore_on: Callable, before_show := Callable()) -> void:
	_runner = runner
	_dock = dock
	_explore_on = explore_on
	_before_show = before_show


func set_step(step: Dictionary) -> void:
	var detail: Variant = step.get("detail", {})
	var h: Variant = detail.get("highlights", []) if detail is Dictionary else []
	_highlights = (h as Array).duplicate(true) if h is Array else []
	show()


## Nessun passo aperto (chiuso, tutorial finito o tolto).
func clear() -> void:
	_highlights = []
	_runner.stop()


func show() -> void:
	if _before_show.is_valid():
		_before_show.call()
	if _explore_on.is_valid() and _explore_on.call():
		_paused = not _highlights.is_empty()
		return
	_runner.run(_highlights)


## *Nascondi evidenziazione*: resta nascosta anche dopo "Cos'è questo?".
func hide() -> void:
	_paused = false
	_runner.stop()
	_dock.show_highlight_hidden()


## `Esc` sulla maschera: come *Nascondi evidenziazione*, con il testo di quella tolta.
func dismissed(text: String) -> void:
	_paused = false
	_dock.show_highlight_hidden(text)


func pause() -> void:
	_paused = _runner.is_polling()
	_runner.stop()


func resume() -> void:
	if _paused:
		_paused = false
		show()


## *Crea tutorial* è fallito prima della scaletta: il tutorial di prima resta,
## e con lui le sue evidenziazioni, fermate quando la richiesta è partita.
func start_failed() -> void:
	if not _highlights.is_empty() and not _runner.is_polling():
		show()
