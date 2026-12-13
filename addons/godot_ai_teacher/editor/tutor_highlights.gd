@tool
class_name TutorHighlights
extends RefCounted
## Le evidenziazioni del passo corrente e quando mostrarle: partono con il
## passo, si tolgono con *Nascondi evidenziazione* o `Esc`, si rimettono con
## *Mostra evidenziazione*; "Cos'è questo?" le ferma e, quando si spegne, le
## riprende se stavano girando (non se la persona le aveva nascoste).
##
## Un riferimento cliccato in una risposta di «Chiedi al tutor» (`show_link`)
## sostituisce per un momento quella del passo, con la stessa resa. Finisce
## quando la persona clicca l'elemento, quando l'elemento sparisce (lo dice
## `link_note`), quando la risposta si chiude o cambia (`cancel_link`) o con `Esc`
## (`escape_link`, da qualunque finestra: TutorEscWatcher): quella del passo, se
## stava girando, riparte da dove era (dalla successiva se l'elemento cliccato era
## proprio quello del passo). L'interruttore, invece, se il passo aveva
## un'evidenziazione in corso nasconde anche quella (riaccenderlo la rimette);
## altrimenti il pannello torna com'era prima del riferimento. Un passo nuovo, nessun passo o un tutorial che parte
## dimenticano il riferimento.
##
## Mentre si rivede un passo passato (`set_reviewing`) quelle del passo corrente restano
## ferme, per un motivo diverso da "Cos'è questo?": le due pause non si toccano. Un
## riferimento si può mostrare lo stesso; al ritorno riparte ciò che stava girando.

## Una riga per la scheda della risposta (il riferimento è finito da solo).
signal link_note(text: String)

const LINK_UNKNOWN := "Questo elemento non si può evidenziare: cercalo a parole nella risposta."
const LINK_SYSTEM_MENU := "Questo menu è nella barra dei menu di sistema, in cima allo schermo: il tutor non può evidenziarlo."
const LINK_NOT_VISIBLE := "Adesso questo elemento non si vede: apri il pannello o la finestra che lo contiene e riprova."
const LINK_LOST := "L'elemento evidenziato non si vede più (pannello o finestra chiusi): l'evidenziazione è stata tolta."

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
var _paused_at := 0
# Il riferimento mostrato al posto del passo ([] se nessuno); se, finito, quella del
# passo riparte e da quale posizione.
var _link: Array = []
# Si rivede un passo passato; se, al ritorno, quelle del passo ripartono e da dove.
var _reviewing := false
var _held := false
var _held_at := 0
var _restore := false
var _resume_at := 0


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
	_held = false
	_runner.stop()


## Le evidenziazioni del passo (anche *Mostra evidenziazione*): il riferimento si dimentica.
func show() -> void:
	_link = []
	if _reviewing:
		_paused = false
		_held = not _highlights.is_empty()
		_held_at = 0
		_runner.stop()
		return
	_run()


## Si apre (`on`) o si chiude la revisione di un passo passato.
func set_reviewing(on: bool) -> void:
	if on == _reviewing:
		return
	_reviewing = on
	if on:
		if not _link.is_empty():
			_held = _restore
			_held_at = _resume_at
			_restore = false
			return
		_held = _runner.is_polling() or _paused
		_held_at = _position()
		_paused = false
		_runner.stop()
		return
	var back := _held
	_held = false
	if not back:
		return
	if not _link.is_empty():
		_restore = true
		_resume_at = _held_at
	else:
		_run(_held_at)


## *Nascondi evidenziazione*: resta nascosta anche dopo "Cos'è questo?".
func hide() -> void:
	_paused = false
	_runner.stop()
	if _link.is_empty() or _restore:
		_link = []
		_dock.show_highlight_hidden()
	else:
		_link = []
		_dock.end_link_highlight(false)


## `Esc` sulla maschera: un riferimento finisce e basta; quella del passo si nasconde
## come con *Nascondi evidenziazione*, con il testo di quella tolta.
func dismissed(text: String) -> void:
	_paused = false
	if not _link.is_empty():
		_end_link(false)
		return
	_dock.show_highlight_hidden(text)


## `Esc` in una finestra qualunque dell'editor con un riferimento mostrato: chiude solo quello.
func escape_link() -> void:
	if link_shown():
		_end_link(false)


## L'evidenziazione corrente non si può mostrare: lo dice la scheda del passo se
## è quella del passo; un riferimento il cui elemento è sparito finisce, e lo dice.
func text_only(text: String) -> void:
	if _link.is_empty():
		_dock.show_text_only(text)
		return
	_end_link(false)
	link_note.emit(TutorLang.t(LINK_LOST))


## La risposta con il riferimento si è chiusa o è cambiata: il riferimento finisce.
func cancel_link() -> void:
	if not _link.is_empty():
		_end_link(false)


## Parte un tutorial nuovo: tutto si ferma e il riferimento si dimentica.
func stop() -> void:
	var had_link := not _link.is_empty()
	_link = []
	_held = false
	_runner.stop()
	if had_link:
		_dock.end_link_highlight(false)


func pause() -> void:
	_paused = _runner.is_polling()
	_paused_at = _runner.position() if _paused else 0
	_runner.stop()


func resume() -> void:
	if _paused:
		_paused = false
		_run(_paused_at)


## *Crea tutorial* è fallito prima della scaletta: il tutorial di prima resta,
## e con lui le sue evidenziazioni, fermate quando la richiesta è partita.
func start_failed() -> void:
	if not _highlights.is_empty() and not _runner.is_polling():
		show()


## Un riferimento di «Chiedi al tutor»: "" se lo si mostra, altrimenti la frase
## che dice perché non si può (e non cambia nulla).
func show_link(id: String) -> String:
	if not TutorIds.TARGETS.has(id) or TutorIds.TARGETS[id]["arg"]:
		return TutorLang.t(LINK_UNKNOWN)
	if native_menu and id.begins_with("menu."):
		return TutorLang.t(LINK_SYSTEM_MENU)
	if catalog != null:
		var hit: Variant = catalog.resolve(id, "")
		if not hit is Dictionary or hit.is_empty():
			return TutorLang.t(LINK_NOT_VISIBLE)
	if _link.is_empty():
		_restore = (_runner.is_polling() or _paused) and not _highlights.is_empty()
		_resume_at = _position()
	_link = [{"target": id, "arg": "", "text": TutorLang.t(TutorIds.TARGETS[id]["desc"])}]
	_dock.show_link_highlight()
	_run()
	return ""


## La lingua è cambiata: il testo di un riferimento viene dal catalogo, quelli del passo dal modello.
func retranslate() -> void:
	if _link.is_empty():
		return
	_link[0]["text"] = TutorLang.t(TutorIds.TARGETS[_link[0]["target"]]["desc"])
	if link_shown():
		_run()


func link_active() -> bool:
	return not _link.is_empty()


## Un riferimento è evidenziato adesso (non fermo per "Cos'è questo?").
func link_shown() -> bool:
	return link_active() and _runner.is_polling()


## Il runner ha finito la sequenza: la persona ha cliccato l'elemento del riferimento.
func finished() -> void:
	if not _link.is_empty():
		_end_link(true)


## Fine del riferimento: quella del passo riparte da dove era, se stava girando;
## `clicked` e lo stesso elemento della corrente del passo: dalla successiva.
func _end_link(clicked: bool) -> void:
	var target := str(_link[0].get("target", ""))
	_link = []
	var start := _resume_at
	if clicked and _is_target(start, target):
		start += 1
	if clicked and _held and _is_target(_held_at, target):
		_held_at += 1  # Durante una revisione: conta per quando si torna al passo.
		_held = _held_at < _highlights.size()
	var back := _restore and start < _highlights.size()
	_dock.end_link_highlight(back)
	if back:
		_run(start)
	else:
		_paused = false  # Era ferma per il riferimento, che non c'è più.
		_runner.stop()


## L'evidenziazione `index` del passo è proprio l'elemento `target`.
func _is_target(index: int, target: String) -> bool:
	return index < _highlights.size() and _highlights[index] is Dictionary \
		and str(_highlights[index].get("target", "")) == target and str(_highlights[index].get("arg", "")) == ""


## Dov'è arrivata la sequenza, anche se "Cos'è questo?" la tiene ferma.
func _position() -> int:
	if _runner.is_polling():
		return _runner.position()
	return _paused_at if _paused else 0


func _run(start := 0) -> void:
	if _before_show.is_valid():
		_before_show.call()
	var list := _link if not _link.is_empty() else _highlights
	if _explore_on.is_valid() and _explore_on.call():
		_paused = not list.is_empty()
		_paused_at = start
		return
	_runner.run(list, start)
