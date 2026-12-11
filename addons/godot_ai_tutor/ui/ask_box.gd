@tool
class_name TutorAskBox
extends VBoxContainer
## «Chiedi al tutor»: una domanda libera, sempre disponibile (con o senza
## tutorial in corso, anche mentre il motore lavora), con fino a 5 allegati
## (screenshot e brevi video dell'editor o del gioco, immagini dal disco).
## Sta nella finestra TutorAskWindow (non nel pannello del tutorial).
## È solo una vista: emette le intenzioni come segnali e il plugin le porta a
## TutorQuestion e a TutorCapture. La risposta compare qui sotto, in una
## scheda propria, e resta finché la persona non la chiude o fa un'altra
## domanda. Gli allegati restano in memoria e si svuotano con la risposta.
## La scheda della risposta ha la grafica della scheda del passo (TutorStyle.card):
## didascalia, titolo, testo, «Prova:» in un riquadro a parte. Gli elementi
## dell'editor che la risposta nomina come `[[id|testo]]` sono link (TutorText):
## cliccati emettono `link_clicked` e il plugin li evidenzia.

signal ask_requested(text: String, attachments: Array)
## Un riferimento della risposta cliccato: `id` è un id di TutorPrompts.link_targets.
signal link_clicked(id: String)
## La risposta mostrata si chiude o cambia: l'evidenziazione di un suo riferimento finisce.
signal links_dropped()
## kind: editor_shot, editor_video, game_shot, game_video, file.
signal attach_requested(kind: String)
signal stop_requested()

const HEADING := "Chiedi al tutor"
const PLACEHOLDER := "Fai una domanda su Godot o su quello che vedi"
const SEND := "Chiedi"
const BUSY := "Il tutor sta pensando…"
const ATTACH_LABEL := "Allega"
const ATTACH_TOOLTIP := "Allega uno screenshot, un breve video o un'immagine (al massimo 5)"
const ATTACH_FULL := "Hai già 5 allegati: togline uno per aggiungerne un altro."
const ATTACH_NO_VISION := "Il modello scelto (%s) non legge le immagini: per allegarle scegline un altro in Impostazioni."
const GAME_OFF := "Avvia il gioco dall'editor per catturarlo."
const NO_VISION_SEND := "Il modello scelto (%s) non legge le immagini: scegline un altro in Impostazioni oppure togli gli allegati."
const RECORDING := "Registrazione: %s s"
const STOP := "Ferma la registrazione"
const REMOVE := "Togli l'allegato"
const CLOSE := "Chiudi la risposta"
const ANSWER_CAPTION := "RISPOSTA DEL TUTOR"
const COUNTER := "%d/%d"
## Voci del menu «allega»: tipo, testo, icone dell'editor (verificate in Godot 4.5.1).
const MENU := [
	["editor_shot", "Screenshot dell'editor", ["Image"]],
	["editor_video", "Video dell'editor (fino a 5 s)", ["MainMovieWrite"]],
	["game_shot", "Screenshot del gioco", ["PlayScene"]],
	["game_video", "Video del gioco (fino a 5 s)", ["MainMovieWrite"]],
	["file", "Immagine dal disco (PNG o JPG)…", ["Load"]],
]
const GAME_KINDS := ["game_shot", "game_video"]
const ATTACH_ICONS := ["Image"]
const THUMB_TIPS := {"editor_shot": "Screenshot dell'editor", "game_shot": "Screenshot del gioco",
	"file": "Immagine dal disco", "editor_video": "Video dell'editor: %d fotogrammi",
	"game_video": "Video del gioco: %d fotogrammi"}
const THUMB_SIZE := 48.0

var heading := Label.new()
var field := LineEdit.new()
var attach_button := MenuButton.new()
var send_button := Button.new()
var thumbs := HFlowContainer.new()
var counter := Label.new()
var recording_row := HBoxContainer.new()
var recording_label := Label.new()
var stop_button := Button.new()
var status_label := Label.new()
var busy_label := Label.new()
var answer_card := PanelContainer.new()
var answer_col := VBoxContainer.new()
var answer_caption := Label.new()
var answer_title := Label.new()
## Frase e punti della risposta (BBCode di TutorText, con i link).
var answer_label := RichTextLabel.new()
## «Prova:», in un riquadro come il suggerimento del passo.
var try_box := PanelContainer.new()
var try_label := RichTextLabel.new()
## Una riga che dice perché un riferimento cliccato non si può evidenziare.
var link_note := Label.new()
var close_button := Button.new()
## Gli allegati della domanda in preparazione (solo in memoria).
var attachments := TutorAttachments.new()

var _p: Dictionary
var _busy := false
var _recording := ""
var _game_ready := false
var _vision := TutorProviders.VISION_YES
var _vision_model := ""
## Perché la cattura del gioco non c'è (per esempio il nome dell'autoload è occupato); "" se c'è.
var _game_unavailable := ""
## Gli allegati della domanda in volo: la risposta toglie solo questi.
var _in_flight: Array = []
## La risposta mostrata ({} se nessuna): si ridisegna al cambio di tema.
var _answer := {}
## Gli id che possono diventare link (tutti quelli senza argomento: una risposta in
## cache resta valida anche su un'altra macchina; i menu di sistema li rifiuta il clic).
var _link_ids: Array[String] = TutorPrompts.link_targets(false)


func _init(p := {}) -> void:
	heading.text = HEADING
	add_child(heading)
	field.placeholder_text = PLACEHOLDER
	field.max_length = TutorPrompts.QUESTION_MAX
	field.text_submitted.connect(func(_t: String) -> void: _on_send())
	attach_button.text = ATTACH_LABEL
	attach_button.flat = false
	var popup := attach_button.get_popup()
	for i in MENU.size():
		popup.add_item(MENU[i][1], i)
		popup.set_item_metadata(i, MENU[i][0])
	popup.id_pressed.connect(_on_menu)
	send_button.text = SEND
	send_button.pressed.connect(_on_send)
	add_child(TutorStyle.field_row(field, [attach_button, send_button]))
	var strip := HBoxContainer.new()
	thumbs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_child(thumbs)
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	strip.add_child(counter)
	add_child(strip)
	recording_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recording_row.add_child(recording_label)
	stop_button.text = STOP
	stop_button.pressed.connect(stop_requested.emit)
	recording_row.add_child(stop_button)
	add_child(recording_row)
	for l in [status_label, busy_label]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1
		add_child(l)
	busy_label.text = BUSY
	_build_answer_card()
	add_child(answer_card)
	apply_style(p if not p.is_empty() else TutorStyle.palette())
	answer_card.visible = false
	recording_row.visible = false
	busy_label.visible = false
	_set_status("")
	_refresh()


## Colori, font e icone (anche al cambio di tema dell'editor).
func apply_style(p: Dictionary) -> void:
	_p = p
	TutorStyle.label(heading, p, "section")
	TutorStyle.label(counter, p, "caption")
	TutorStyle.label(busy_label, p, "dim")
	TutorStyle.label(recording_label, p, "body")
	recording_label.add_theme_color_override("font_color", p.error)
	status_label.add_theme_color_override("font_color", p.error)
	TutorStyle.card(answer_card, answer_col, p)
	TutorStyle.label(answer_caption, p, "caption")
	TutorStyle.label(answer_title, p, "title")
	TutorStyle.label(answer_label, p, "body")
	TutorStyle.label(try_label, p, "body")
	TutorStyle.label(link_note, p, "caption")
	TutorStyle.tip_box(try_box, p)
	if not _answer.is_empty():
		_render_answer()
	TutorStyle.primary_button(send_button, p)
	TutorStyle.icon_button(attach_button, ATTACH_ICONS, _attach_tooltip())
	TutorStyle.icon_button(stop_button, ["Stop"], STOP)
	TutorStyle.icon_button(close_button, ["Close"], CLOSE)
	var popup := attach_button.get_popup()
	for i in MENU.size():
		popup.set_item_icon(i, TutorStyle.editor_icon(MENU[i][2]))
	for i in thumbs.get_child_count():
		TutorStyle.icon_button(remove_button(i), ["Close"], REMOVE)
	_refresh()


# --- Chiamati dal plugin ---


## false (e lo si dice) se l'elenco è pieno o l'allegato è vuoto.
func add_attachment(a: Dictionary) -> bool:
	if attachments.is_full():
		_set_status(ATTACH_FULL)
		return false
	if not attachments.add(a):
		return false
	_set_status("")
	_rebuild_thumbs()
	return true


func remove_attachment(index: int) -> void:
	attachments.remove(index)
	_rebuild_thumbs()


## La X dell'allegato `index`.
func remove_button(index: int) -> Button:
	return thumbs.get_child(index).get_meta("remove") as Button


## TutorProviders.reads_images del modello attivo, e il suo nome per il tooltip.
func set_vision(state: int, model: String) -> void:
	_vision = state
	_vision_model = model
	_refresh()


## La cattura del gioco non è possibile: le voci del gioco restano spente con `reason` come tooltip.
func set_game_unavailable(reason: String) -> void:
	_game_unavailable = reason
	_refresh()


func set_game_ready(ready: bool) -> void:
	_game_ready = ready
	_refresh()


## kind "" a registrazione finita.
func set_recording(kind: String, seconds: float) -> void:
	_recording = kind
	recording_row.visible = kind != ""
	recording_label.text = RECORDING % ("%.1f" % seconds).replace(".", ",")
	_refresh()


func set_busy(busy: bool) -> void:
	_busy = busy
	busy_label.visible = busy
	if busy:
		_set_status("")
	_refresh()


## La risposta (forma di StepSchema.question_schema): la domanda è conclusa,
## campo e allegati si svuotano.
func show_answer(data: Dictionary) -> void:
	links_dropped.emit()
	_answer = data.duplicate(true)
	_render_answer()
	show_link_note("")
	answer_card.visible = true
	field.text = ""
	for a in _in_flight:
		attachments.remove_same(a)
	_in_flight = []
	_rebuild_thumbs()
	_set_status("")


## Un errore della domanda o di una cattura: domanda e allegati restano per riprovare.
func show_error(message: String) -> void:
	_set_status(message)


func close_answer() -> void:
	links_dropped.emit()
	answer_card.visible = false
	_answer = {}
	answer_title.text = ""
	answer_label.text = ""
	try_label.text = ""
	show_link_note("")


## Perché il riferimento cliccato non si può evidenziare ("" toglie la riga).
func show_link_note(text: String) -> void:
	link_note.text = text
	link_note.visible = text != ""


## Gli id e il colore dei link della risposta (vedi TutorText.to_bbcode).
func links() -> Dictionary:
	return {"ids": _link_ids, "color": _p.get("accent", TutorStyle.FALLBACK.accent)}


# --- Internals ---


## Come la scheda del passo: didascalia (con *Chiudi* a destra), titolo, testo,
## riquadro «Prova:», riga del riferimento non evidenziabile.
func _build_answer_card() -> void:
	var top := HBoxContainer.new()
	answer_caption.text = ANSWER_CAPTION
	answer_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	answer_caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(answer_caption)
	close_button.text = "Chiudi"
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close_answer)
	top.add_child(close_button)
	answer_col.add_child(top)
	for l in [answer_caption, answer_title, link_note]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1
	answer_col.add_child(answer_title)
	for r in [answer_label, try_label]:
		TutorStyle.rich_block(r)
		r.meta_underlined = true
		r.hint_underlined = false  # Il link è già sottolineato: niente seconda riga tratteggiata.
		r.meta_clicked.connect(_on_meta_clicked)
	answer_col.add_child(answer_label)
	try_box.add_child(try_label)
	answer_col.add_child(try_box)
	answer_col.add_child(link_note)
	answer_card.add_child(answer_col)


func _render_answer() -> void:
	var parts := TutorText.explain_parts(_answer, links())
	answer_title.text = parts.title
	answer_title.visible = parts.title != ""
	answer_label.text = parts.body
	answer_label.visible = parts.body != ""
	try_label.text = parts.try_it
	try_box.visible = parts.try_it != ""


## Solo gli id ammessi: il tag lo scrive TutorText, ma il clic si controlla di nuovo.
func _on_meta_clicked(meta: Variant) -> void:
	if meta is String and _link_ids.has(meta):
		link_clicked.emit(meta)


func _on_send() -> void:
	if _busy or _recording != "":
		return
	if field.text.strip_edges() == "" and attachments.count() == 0:
		return
	if attachments.count() > 0 and _vision == TutorProviders.VISION_NO:
		_set_status(NO_VISION_SEND % _vision_model)
		return
	close_answer()
	_set_status("")
	_in_flight = attachments.items()
	ask_requested.emit(field.text, _in_flight.duplicate())


func _on_menu(id: int) -> void:
	if id >= 0 and id < MENU.size():
		attach_requested.emit(MENU[id][0])


func _rebuild_thumbs() -> void:
	for c in thumbs.get_children():
		thumbs.remove_child(c)
		c.queue_free()
	var items := attachments.items()
	for i in items.size():
		thumbs.add_child(_thumb(items[i], i))
	_refresh()


func _thumb(a: Dictionary, index: int) -> Control:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 0)
	var kind := str(a.kind)
	var tip: String = THUMB_TIPS.get(kind, "")
	if kind in TutorAttachments.VIDEO_KINDS:
		tip = tip % (a.frames as Array).size()
	item.tooltip_text = tip
	var pic := TextureRect.new()
	pic.texture = a.get("thumb")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2.ONE * TutorStyle.px(_p, THUMB_SIZE)
	pic.tooltip_text = tip
	item.add_child(pic)
	var x := Button.new()
	x.text = "X"
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.pressed.connect(remove_attachment.bind(index))
	TutorStyle.icon_button(x, ["Close"], REMOVE)
	item.add_child(x)
	item.set_meta("remove", x)
	return item


func _attach_tooltip() -> String:
	if _vision == TutorProviders.VISION_NO:
		return ATTACH_NO_VISION % _vision_model
	if attachments.is_full():
		return ATTACH_FULL
	return ATTACH_TOOLTIP


func _refresh() -> void:
	var n := attachments.count()
	counter.text = COUNTER % [n, TutorAttachments.MAX]
	counter.visible = n > 0
	attach_button.disabled = _vision == TutorProviders.VISION_NO or attachments.is_full() or _recording != "" \
		or _busy
	for i in thumbs.get_child_count():
		remove_button(i).disabled = _busy
	attach_button.tooltip_text = _attach_tooltip()
	send_button.disabled = _busy or _recording != ""
	var popup := attach_button.get_popup()
	for i in MENU.size():
		var game: bool = MENU[i][0] in GAME_KINDS
		var off := game and (_game_unavailable != "" or not _game_ready)
		popup.set_item_disabled(i, off)
		popup.set_item_tooltip(i, (_game_unavailable if _game_unavailable != "" else GAME_OFF) if off else "")


func _set_status(text: String) -> void:
	status_label.text = text
	status_label.visible = text != ""
