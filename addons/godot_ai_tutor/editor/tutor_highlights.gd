@tool
class_name TutorHighlights
extends RefCounted
## Le evidenziazioni del passo corrente e quando mostrarle: partono con il
## passo, si tolgono con *Nascondi evidenziazione* o `Esc`, si rimettono con
## *Mostra evidenziazione*; "Cos'è questo?" le ferma e, quando si spegne, le
## riprende se stavano girando (non se la persona le aveva nascoste).
##
## Un riferimento cliccato in una risposta di «Chiedi al tutor» (`show_link`)
## sostituisce per un momento quella del passo, con la stessa resa: cliccato
## l'elemento, quella del passo riparte se stava girando. L'interruttore o `Esc`
## tolgono il riferimento come tolgono quella del passo (tutto nascosto);
## riaccendere l'interruttore rimette quella del passo. Un passo nuovo, o nessun
## passo, dimentica il riferimento.

const LINK_UNKNOWN := "Questo elemento non si può evidenziare: cercalo a parole nella risposta."
const LINK_SYSTEM_MENU := "Questo menu è nella barra dei menu di sistema, in cima allo schermo: il tutor non può evidenziarlo."
const LINK_NOT_VISIBLE := "Adesso questo elemento non si vede: apri il pannello o la finestra che lo contiene e riprova."

## Con `resolve(id, arg) -> Dictionary` ({} se il controllo non c'è): TargetCatalog.
var catalog = null
## La barra dei menu è quella di sistema (macOS): i `menu.*` non si evidenziano.
var native_menu := false

var _runner
var _dock
var _explore_on := Callable()
var _before_show := Callable()
var _highlights: Array = []
# Fermate da "Cos'è questo?": si riprendono quando si spegne.
var _paused := false
# Il riferimento mostrato al posto del passo ([] se nessuno) e se, finito, quella del passo riparte.
var _link: Array = []
var _restore := false


## `runner`: HighlightRunner o simile (run, stop, is_polling); `dock`: con
## show_highlight_hidden(text), show_text_only(text), show_link_highlight() ed
## end_link_highlight(on); `explore_on() -> bool`: la modalità è attiva;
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
	_link = []
	_runner.stop()


## Le evidenziazioni del passo (anche *Mostra evidenziazione*): il riferimento si dimentica.
func show() -> void:
	_link = []
	_run()


## *Nascondi evidenziazione*: resta nascosta anche dopo "Cos'è questo?".
func hide() -> void:
	_paused = false
	_link = []
	_runner.stop()
	_dock.show_highlight_hidden()


## `Esc` sulla maschera: come *Nascondi evidenziazione*, con il testo di quella
## tolta (non quello di un riferimento: non è del passo).
func dismissed(text: String) -> void:
	_paused = false
	var was_link := not _link.is_empty()
	_link = []
	_dock.show_highlight_hidden("" if was_link else text)


## L'evidenziazione corrente non si può mostrare: lo dice la scheda del passo,
## ma solo se è quella del passo.
func text_only(text: String) -> void:
	if _link.is_empty():
		_dock.show_text_only(text)


func pause() -> void:
	_paused = _runner.is_polling()
	_runner.stop()


func resume() -> void:
	if _paused:
		_paused = false
		_run()


## *Crea tutorial* è fallito prima della scaletta: il tutorial di prima resta,
## e con lui le sue evidenziazioni, fermate quando la richiesta è partita.
func start_failed() -> void:
	if not _highlights.is_empty() and not _runner.is_polling():
		show()


## Un riferimento di «Chiedi al tutor»: "" se lo si mostra, altrimenti la frase
## che dice perché non si può (e non cambia nulla).
func show_link(id: String) -> String:
	if not TutorIds.TARGETS.has(id) or TutorIds.TARGETS[id]["arg"]:
		return LINK_UNKNOWN
	if native_menu and id.begins_with("menu."):
		return LINK_SYSTEM_MENU
	if catalog != null:
		var hit: Variant = catalog.resolve(id, "")
		if not hit is Dictionary or hit.is_empty():
			return LINK_NOT_VISIBLE
	if _link.is_empty():
		_restore = _runner.is_polling() or _paused
	_link = [{"target": id, "arg": "", "text": TutorIds.TARGETS[id]["desc"]}]
	_dock.show_link_highlight()
	_run()
	return ""


func link_active() -> bool:
	return not _link.is_empty()


## Il runner ha finito la sequenza: dopo un riferimento riparte quella del passo,
## se stava girando quando la persona l'ha cliccato.
func finished() -> void:
	if _link.is_empty():
		return
	_link = []
	var back := _restore and not _highlights.is_empty()
	_dock.end_link_highlight(back)
	if back:
		_run()


func _run() -> void:
	if _before_show.is_valid():
		_before_show.call()
	var list := _link if not _link.is_empty() else _highlights
	if _explore_on.is_valid() and _explore_on.call():
		_paused = not list.is_empty()
		return
	_runner.run(list)
