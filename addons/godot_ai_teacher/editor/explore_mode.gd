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
## e sul fumetto (ExploreBubble: pulsanti e campo del commento). La rotellina e
## i gesti del trackpad passano, così si può scorrere; anche la tastiera passa,
## tranne `Esc`, che chiude il campo del commento se ha il focus e altrimenti
## spegne la modalità. Le finestre di dialogo non sono coperte in questa versione.
## L'icona del fumetto chiede una nuova spiegazione con un commento facoltativo:
## TutorAI la ricorda al posto di quella di prima (vedi regenerate_explanation).

## La modalità si è spenta (Esc, interruttore o pannello nascosto).
signal deactivated()

const MSG_ASKING := "Sto chiedendo al modello…"
const MSG_NEEDS_CLAUDE := "Questo elemento non è nel catalogo: per spiegarlo serve il modello."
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
var _interceptor: ExploreInterceptor = null
var _bubble: ExploreBubble = null
var _target: Control = null
var _id := ""
var _info := {}
# L'ultima spiegazione riuscita (forma di TutorAI.explain, o {"summary"} del catalogo, o il
# vecchio {"text"}), quella da rigenerare; {} nessuna.
var _shown := {}
var _shown_deep := false
# La spiegazione mostrata è quella del catalogo (o il suo testo rigenerato), non una appena chiesta.
var _from_catalog := false
# L'avviso o l'errore mostrato al posto della spiegazione; "" se c'è quella.
var _message := ""
# Cresce a ogni click, chiusura e richiesta: una risposta vecchia si ignora.
var _serial := 0
var _quiet := false


## `catalog` ha `identify(control) -> String`; `ai` ha `explain(info, deep)` e
## `regenerate_explanation(info, deep, previous, comment)` awaitable e
## `explanation_override(id) -> String` (TutorAI); `overlay` (maschera del tutorial) serve solo a toglierla quando la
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


## La maschera del tutorial è stata ricreata (la finestra che la ospitava è
## stata distrutta): si usa quella nuova.
func set_overlay(overlay) -> void:
	_overlay = overlay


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
	return _bubble.get_text() if is_instance_valid(_bubble) else ""


func get_bubble() -> ExploreBubble:
	return _bubble


func get_deep_button() -> Button:
	return _bubble.deep_button if is_instance_valid(_bubble) else null


## La lingua è cambiata: pulsanti, avvisi e descrizione del catalogo si riscrivono; una
## spiegazione del modello resta nella lingua in cui è nata.
func retranslate() -> void:
	if not is_instance_valid(_bubble):
		return
	_bubble.retranslate()
	if _from_catalog:
		_shown = _catalog_explanation()
	if _message != "":
		_set_text(TutorLang.again(_message))
	elif not _shown.is_empty():
		_bubble.set_rich(TutorText.explain(_shown))
		_update()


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
	_info = describe_control(c)
	_id = str(_catalog.identify_exact(c)) if _catalog != null else ""
	_shown = {}
	_from_catalog = false
	_bubble.reset()
	_bubble.visible = true
	if TutorIds.TARGETS.has(_id):
		_show_explanation(_catalog_explanation(), false)
		_from_catalog = true
		return
	# Non è un controllo del catalogo: Claude riceve anche il pannello del
	# catalogo che lo contiene, se c'è (il più interno).
	_id = ""
	var panel := str(_catalog.identify(c)) if _catalog != null else ""
	if TutorIds.TARGETS.has(panel):
		_info["panel"] = {"id": panel, "desc": TutorLang.t(TutorIds.TARGETS[panel].desc)}
	_set_text(TutorLang.t(MSG_NEEDS_CLAUDE))
	_request(false)
	_update()


func close_bubble() -> void:
	_serial += 1
	_target = null
	if is_instance_valid(_bubble):
		_bubble.visible = false
	if is_instance_valid(_interceptor):
		_interceptor.set_frame(Rect2())


## Il controllo visibile più in alto che contiene `global_pos`, scelto come fa
## Godot con i click: figli dall'ultimo al primo, il primo che contiene il punto
## (in profondità), altrimenti il controllo stesso; null se nessuno. Non si
## scende nei nodi di `exclude` né, fuori dal loro rettangolo, nei controlli
## che ritagliano i figli (per esempio ScrollContainer). I controlli con
## `MOUSE_FILTER_IGNORE` non sono candidati (il click non li raggiungerebbe),
## i loro figli sì.
static func find_control_at(root: Control, global_pos: Vector2, exclude: Array = []) -> Control:
	if root == null or not root.visible or exclude.has(root):
		return null
	var inside := root.get_global_rect().has_point(global_pos)
	if root.clip_contents and not inside:
		return null
	var children := root.get_children(true)
	for i in range(children.size() - 1, -1, -1):
		if children[i] is Control:
			var hit := find_control_at(children[i], global_pos, exclude)
			if hit != null:
				return hit
	return root if inside and root.mouse_filter != Control.MOUSE_FILTER_IGNORE else null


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
	_bubble.fit(minf(BUBBLE_MAX_WIDTH * scale, maxf(bounds.size.x - 2.0 * GAP, 1.0)))
	_bubble.position = TutorOverlay.bubble_position(_bubble.size, frame, bounds, GAP)


func _request(deep: bool) -> void:
	var info := _info.duplicate(true)
	if deep and _id != "":
		info["id"] = _id
	_through_gate(func(serial: int) -> void: _ask(info, deep, serial), _set_text)


## Una nuova spiegazione di quella mostrata, con il commento della persona. Per
## un controllo del catalogo c'è il suo id, e la spiegazione di prima può essere
## la sua descrizione.
func _regenerate(comment: String) -> void:
	if _shown.is_empty():
		return
	var info := _info.duplicate(true)
	if _id != "":
		info["id"] = _id
	var previous := TutorText.explain_plain(_shown)
	var deep := _shown_deep
	_through_gate(func(serial: int) -> void: _ask(info, deep, serial, previous, comment), _bubble.show_status)


## Passa dal cancello di API key e consenso; un rifiuto arriva a `on_refused`
## solo se nel frattempo non è cambiato niente.
func _through_gate(ask: Callable, on_refused: Callable) -> void:
	_serial += 1
	var serial := _serial
	var intent := ask.bind(serial)
	var refused := func(message: String) -> void:
		if serial == _serial and active:
			on_refused.call(message)
	if _gate.is_valid():
		_gate.call(intent, refused)
	else:
		intent.call()


## Con `previous` è una rigenerazione: se fallisce torna il testo di prima e
## l'errore va nella riga sotto, con il commento ancora lì per riprovare.
func _ask(info: Dictionary, deep: bool, serial: int, previous := "", comment := "") -> void:
	if serial != _serial or not active or _ai == null:
		return
	_set_text(TutorLang.t(MSG_ASKING))
	_bubble.show_status("")
	_bubble.set_waiting(true)
	var r: Variant
	var effort := "high" if deep else "low"
	if previous != "":
		r = await _ai.regenerate_explanation(info, deep, previous, comment, effort)
	else:
		r = await _ai.explain(info, deep, effort)
	if serial != _serial or not active:
		return
	_bubble.set_waiting(false)
	var ok: bool = r is Dictionary and r.get("ok") == true and r.get("data") is Dictionary \
		and TutorText.explain_plain(r.data) != ""
	var error: String = r.error if r is Dictionary and r.get("error") is String and r.error != "" \
		else TutorLang.t(ClaudeClient.ERR_UNREADABLE)
	if ok:
		_bubble.close_comment()
		_show_explanation(r.data, deep)
		# Dopo la spiegazione ampia non serve più; dopo un errore resta per riprovare.
		_bubble.deep_button.visible = not deep
	elif previous != "":
		_message = ""
		_bubble.set_rich(TutorText.explain(_shown))
		_update()
		_bubble.show_status(error)
	else:
		_set_text(error)


## La descrizione di serie del controllo `_id`, o quella che la persona ha fatto rigenerare al suo posto.
func _catalog_explanation() -> Dictionary:
	var data: Dictionary = _ai.explanation_override(_id) if _ai != null and _ai.has_method("explanation_override") else {}
	return data if not data.is_empty() else {"summary": TutorLang.t(TutorIds.TARGETS[_id].desc)}


func _show_explanation(data: Dictionary, deep: bool) -> void:
	_shown = data
	_shown_deep = deep
	_from_catalog = false
	_message = ""
	_bubble.regen_button.visible = true
	_bubble.set_rich(TutorText.explain(data))
	_update()


func _root() -> Control:
	return search_root if is_instance_valid(search_root) else EditorInterface.get_base_control()


func _root_ok() -> bool:
	var r := _root()
	return r != null and r.is_inside_tree()


## Un messaggio nostro o un errore, come blocco di testo semplice.
func _set_text(text: String) -> void:
	_message = text
	_bubble.set_rich(TutorText.to_bbcode(text))
	_update()


func _on_escape() -> void:
	if is_instance_valid(_bubble) and _bubble.is_editing():
		_bubble.close_comment()
	else:
		set_active(false)


func _build_interceptor() -> void:
	_interceptor = ExploreInterceptor.new()
	_interceptor.keep = _keep
	_interceptor.clicked.connect(click_at)
	# Differito: l'intercettatore non si libera dentro il proprio `_input`.
	_interceptor.escape_pressed.connect(_on_escape, CONNECT_DEFERRED)
	_bubble = ExploreBubble.new()
	_bubble.deep_pressed.connect(_request.bind(true))
	_bubble.close_pressed.connect(close_bubble)
	_bubble.regenerate_requested.connect(_regenerate)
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
