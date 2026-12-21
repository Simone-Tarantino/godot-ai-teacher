@tool
class_name TutorAskBox
extends VBoxContainer
## «Chiedi al tutor» come chat: la conversazione in alto (domande della persona e
## risposte del tutor, in ordine, le più recenti in basso; scorre da sola in fondo
## all'arrivo di un messaggio), il campo di scrittura e gli allegati in basso,
## sempre visibili. Invio manda, Maiusc+Invio va a capo. Domande libere, sempre
## disponibili (con o senza tutorial in corso, anche mentre il motore lavora), con
## fino a 5 allegati (screenshot e brevi video dell'editor o del gioco, immagini
## dal disco). Sta nella finestra TutorAskWindow.
## È solo una vista: emette le intenzioni come segnali e il plugin le porta a
## TutorQuestion e a TutorCapture. Gli allegati restano in memoria e si svuotano
## con la risposta. Ogni risposta è una scheda (TutorAnswerCard) con la grafica
## della scheda del passo; gli elementi dell'editor che nomina come `[[id|testo]]`
## sono link (TutorText): cliccati emettono `link_clicked` e il plugin li
## evidenzia, anche nelle chat ricaricate da disco.

## `effort`: "low", "medium" o "high" (TutorEffortPicker).
signal ask_requested(text: String, attachments: Array, effort: String)
## Annulla della riga d'attesa: la domanda in volo va fermata.
signal cancel_requested()
## Un riferimento di una risposta cliccato: `id` è un id di TutorPrompts.link_targets.
signal link_clicked(id: String)
## Le risposte mostrate cambiano (risposta nuova, domanda nuova, altra chat):
## l'evidenziazione di un riferimento finisce.
signal links_dropped()
## kind: editor_shot, editor_part, editor_video, game_shot, game_part, game_video, file.
signal attach_requested(kind: String)
signal stop_requested()
## Cliccata la miniatura di un allegato non ancora inviato: `what` è il suo nome.
signal preview_requested(attachment: Dictionary, what: String)
## L'elenco degli allegati da inviare è cambiato (aggiunto, tolto, inviato).
signal attachments_changed()

const USAGE := "Questa chat: %s token (%s inviati, %s ricevuti)"
const USAGE_PARTIAL := "Questa chat: almeno %s token (%s inviati, %s ricevuti)"
const HEADING := "Chiedi al tutor"
const PLACEHOLDER := "Fai una domanda su Godot o su quello che vedi (Maiusc+Invio per andare a capo)"
const EMPTY := "Chiedi quello che vuoi su Godot o su ciò che vedi nell'editor: il tutor risponde qui e si ricorda della conversazione."
const SEND := "Chiedi"
const BUSY := "Il tutor sta pensando…"
const COMPACTING := "Compatto la conversazione…"
const ATTACH_LABEL := "Allega"
const ATTACH_TOOLTIP := "Allega uno screenshot, un breve video o un'immagine (al massimo 5)"
const ATTACH_FULL := "Hai già 5 allegati: togline uno per aggiungerne un altro."
const ATTACH_NO_VISION := "Il modello scelto (%s) non legge le immagini: per allegarle scegline un altro in Impostazioni."
const GAME_OFF := "Avvia il gioco dall'editor per catturarlo."
const NO_VISION_SEND := "Il modello scelto (%s) non legge le immagini: scegline un altro in Impostazioni oppure togli gli allegati."
const RECORDING := "Registrazione: %s s"
const STOP := "Ferma la registrazione"
const REMOVE := "Togli l'allegato"
const PREVIEW_TIP := "%s. Clic per vederlo grande"
const QUESTION_CAPTION := "LA TUA DOMANDA"
const ATTACHED := "Allegati: %s"
const COMPACTED_LINE := "Conversazione compattata fin qui"
const COUNTER := "%d/%d"
## Voci del menu «allega»: tipo, testo, icone dell'editor (verificate in Godot 4.5.1).
const MENU := [
	["editor_shot", "Screenshot dell'editor", ["Image"]],
	["editor_part", "Parte dell'editor…", ["RegionEdit"]],
	["editor_video", "Video dell'editor (fino a 5 s)", ["MainMovieWrite"]],
	["game_shot", "Screenshot del gioco", ["PlayScene"]],
	["game_part", "Parte del gioco…", ["RegionEdit"]],
	["game_video", "Video del gioco (fino a 5 s)", ["MainMovieWrite"]],
	["file", "Immagine dal disco (PNG o JPG)…", ["Load"]],
]
const GAME_KINDS := ["game_shot", "game_part", "game_video"]
const ATTACH_ICONS := ["Image"]
const THUMB_TIPS := {"editor_shot": "Screenshot dell'editor", "game_shot": "Screenshot del gioco",
	"file": "Immagine dal disco", "editor_video": "Video dell'editor: %d fotogrammi",
	"game_video": "Video del gioco: %d fotogrammi"}
## Tooltip delle immagini ritagliate (allegati con "part").
const PART_TIPS := {"editor_shot": "Parte dell'editor", "game_shot": "Parte del gioco"}
const THUMB_SIZE := 48.0
## Altezza minima del campo (righe visibili prima che cresca con il testo).
const FIELD_HEIGHT := 56.0
## Per quanti fotogrammi dopo un messaggio nuovo la vista lo insegue in fondo (l'altezza
## delle schede arriva con l'impaginazione); poi lo segue solo se era già in fondo.
const FOLLOW_FRAMES := 3


## Una domanda della persona nella conversazione: testo, miniature degli allegati
## (solo in questa sessione) o, ricaricata da disco, l'elenco di cosa aveva allegato.
class UserBubble extends PanelContainer:
	var col := VBoxContainer.new()
	var caption := Label.new()
	var text_label := Label.new()
	var thumbs := HFlowContainer.new()
	var attachments_label := Label.new()
	var _kinds: Array

	func _init(text: String, kinds: Array, pictures: Array) -> void:
		_kinds = kinds
		text_label.text = text
		text_label.visible = text != ""
		for l in [caption, text_label, attachments_label]:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 1
			col.add_child(l)
		for t in pictures:
			var pic := TextureRect.new()
			pic.texture = t
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			thumbs.add_child(pic)
		thumbs.visible = not pictures.is_empty()
		col.add_child(thumbs)
		attachments_label.visible = pictures.is_empty() and not kinds.is_empty()
		add_child(col)
		retranslate()

	func retranslate() -> void:
		caption.text = TutorLang.t(QUESTION_CAPTION)
		attachments_label.text = TutorLang.t(ATTACHED) % TutorAttachments.label_of(_kinds) if not _kinds.is_empty() else ""

	func apply_style(p: Dictionary) -> void:
		var s := TutorStyle.box(p, p["box"], Color(0, 0, 0, 0), TutorStyle.CARD_MARGIN * 0.7)
		add_theme_stylebox_override("panel", s)
		col.add_theme_constant_override("separation", TutorStyle.px(p, 4))
		TutorStyle.label(caption, p, "caption")
		TutorStyle.label(text_label, p, "body")
		TutorStyle.label(attachments_label, p, "caption")
		for pic in thumbs.get_children():
			(pic as Control).custom_minimum_size = Vector2.ONE * TutorStyle.px(p, THUMB_SIZE)


var heading := Label.new()
## La conversazione: scorre, il resto della finestra resta fermo.
var conversation := ScrollContainer.new()
## I messaggi, in ordine: UserBubble, TutorAnswerCard e la riga della compattazione.
var messages := VBoxContainer.new()
## Dentro la conversazione: i messaggi e, sotto, «Il tutor sta pensando…».
var _content := VBoxContainer.new()
var empty_label := Label.new()
## L'unica cornice della riga di scrittura: sopra il campo, sotto «allega» e *Chiedi*.
var frame := PanelContainer.new()
var field := TextEdit.new()
var attach_button := MenuButton.new()
var send_button := Button.new()
var thumbs := HFlowContainer.new()
var counter := Label.new()
var recording_row := HBoxContainer.new()
var recording_label := Label.new()
var stop_button := Button.new()
var status_label := Label.new()
var notice_label := Label.new()
var wait_row := TutorWaitRow.new()
## La scritta della riga d'attesa (è wait_row.label).
var busy_label: Label = wait_row.label
var effort_picker := TutorEffortPicker.new()
## I token spesi per la chat; nascosta finché non ce ne sono.
var usage_label := Label.new()
var _usage: TokenUsage = null
## Gli allegati della domanda in preparazione (solo in memoria).
var attachments := TutorAttachments.new()

var _p: Dictionary
var _busy := false
var _compacting := false
var _recording := ""
var _recording_seconds := 0.0
var _game_ready := false
var _vision := TutorProviders.VISION_YES
var _vision_model := ""
## Perché la cattura del gioco non c'è (per esempio il nome dell'autoload è occupato); "" se c'è.
var _game_unavailable := ""
## Gli allegati e il testo della domanda in volo: la risposta toglie solo questi.
var _in_flight: Array = []
var _in_flight_text := ""
## La scheda di cui è stato cliccato un riferimento (lì va la riga «non si può evidenziare»).
var _link_card: TutorAnswerCard = null
## Gli id che possono diventare link (tutti quelli senza argomento: una risposta in
## cache resta valida anche su un'altra macchina; i menu di sistema li rifiuta il clic).
var _link_ids: Array[String] = TutorPrompts.link_targets(false)
## Fino a questo fotogramma la vista insegue il fondo (un messaggio nuovo è appena arrivato).
var _follow_until := -1
## La vista era in fondo all'ultimo spostamento: se la conversazione si allunga ci resta.
var _at_bottom := true
## La domanda in volo, già nella conversazione: resta con la risposta, se ne va con un errore.
var _pending: UserBubble = null


func _init(p := {}) -> void:
	add_child(heading)
	conversation.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	conversation.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(messages)
	conversation.add_child(_content)
	conversation.get_v_scroll_bar().changed.connect(_on_scroll_range)
	conversation.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _at_bottom = _is_at_bottom())
	for l in [empty_label, status_label, notice_label]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 1
	usage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	usage_label.custom_minimum_size.x = 1
	add_child(empty_label)
	add_child(conversation)
	_content.add_child(wait_row)
	wait_row.cancel_pressed.connect(cancel_requested.emit)
	for l in [status_label, notice_label]:
		add_child(l)
	recording_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recording_row.add_child(recording_label)
	stop_button.pressed.connect(stop_requested.emit)
	recording_row.add_child(stop_button)
	add_child(recording_row)
	var strip := HBoxContainer.new()
	thumbs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_child(thumbs)
	counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	strip.add_child(counter)
	add_child(strip)
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.scroll_fit_content_height = true
	field.gui_input.connect(_on_field_input)
	field.text_changed.connect(_cap_field)
	attach_button.flat = false
	var popup := attach_button.get_popup()
	for i in MENU.size():
		popup.add_item("", i)  # Il testo lo mette _set_texts().
		popup.set_item_metadata(i, MENU[i][0])
	popup.id_pressed.connect(_on_menu)
	send_button.pressed.connect(_on_send)
	_build_frame()
	add_child(usage_label)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	_set_texts()
	apply_style(p if not p.is_empty() else TutorStyle.palette())
	recording_row.visible = false
	_set_status("")
	show_notice("")
	_refresh()


## I testi fissi, nella lingua in uso.
func _set_texts() -> void:
	heading.text = TutorLang.t(HEADING)
	empty_label.text = TutorLang.t(EMPTY)
	wait_row.retranslate()
	effort_picker.retranslate()
	show_usage(_usage)
	field.placeholder_text = TutorLang.t(PLACEHOLDER)
	send_button.text = TutorLang.t(SEND)
	TutorStyle.set_text(stop_button, TutorLang.t(STOP))
	TutorStyle.set_text(attach_button, TutorLang.t(ATTACH_LABEL))
	var popup := attach_button.get_popup()
	for i in MENU.size():
		popup.set_item_text(i, TutorLang.t(MENU[i][1]))


func _build_frame() -> void:
	# Il campo non ha un riquadro proprio: lo è la cornice, che ne segue il focus.
	for state in ["normal", "focus", "read_only"]:
		field.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	field.focus_entered.connect(_style_frame)
	field.focus_exited.connect(_style_frame)
	var col := VBoxContainer.new()
	col.add_child(field)
	var row := HBoxContainer.new()
	row.add_child(attach_button)
	row.add_spacer(false)
	row.add_child(effort_picker)
	row.add_child(send_button)
	col.add_child(row)
	frame.add_child(col)
	# Un clic sul bordo o tra i pulsanti scrive nel campo, come in un campo solo.
	frame.gui_input.connect(_on_frame_input)
	add_child(frame)


func _style_frame() -> void:
	frame.add_theme_stylebox_override("panel", TutorStyle.input_frame(_p, field.has_focus()))


## Colori, font e icone (anche al cambio di tema dell'editor).
func apply_style(p: Dictionary) -> void:
	_p = p
	TutorStyle.label(heading, p, "section")
	TutorStyle.label(counter, p, "caption")
	TutorStyle.label(usage_label, p, "caption")
	wait_row.apply_style(p)
	TutorStyle.label(empty_label, p, "dim")
	TutorStyle.label(recording_label, p, "body")
	TutorStyle.label(notice_label, p, "caption")
	recording_label.add_theme_color_override("font_color", p.error)
	status_label.add_theme_color_override("font_color", p.error)
	notice_label.add_theme_color_override("font_color", p.warning)
	messages.add_theme_constant_override("separation", TutorStyle.px(p, TutorStyle.CARD_GAP * 2))
	field.custom_minimum_size.y = TutorStyle.px(p, FIELD_HEIGHT)
	for m in messages.get_children():
		_style_message(m)
	TutorStyle.primary_button(send_button, p)
	TutorStyle.icon_button(attach_button, ATTACH_ICONS, _attach_tooltip())
	# Stessa altezza e stesso centro: entrambi riempiono la riga (icon_button li restringerebbe).
	for b in [attach_button, send_button]:
		b.size_flags_vertical = Control.SIZE_FILL
	_style_frame()
	TutorStyle.icon_button(stop_button, ["Stop"], TutorLang.t(STOP))
	var popup := attach_button.get_popup()
	for i in MENU.size():
		popup.set_item_icon(i, TutorStyle.editor_icon(MENU[i][2]))
	for i in thumbs.get_child_count():
		TutorStyle.icon_button(remove_button(i), ["Close"], TutorLang.t(REMOVE))
	_refresh()


# --- Chiamati dal plugin ---


## La lingua è cambiata: si riscrive ciò che è a schermo (non i testi della persona e del modello).
func retranslate() -> void:
	_set_texts()
	for l in [status_label, notice_label]:
		l.text = TutorLang.again(l.text)
	if recording_row.visible:
		_refresh_recording()
	for m in messages.get_children():
		if m is UserBubble or m is TutorAnswerCard:
			m.retranslate()
		elif m.has_meta("divider"):
			(m.get_meta("divider_label") as Label).text = TutorLang.t(COMPACTED_LINE)
	_fill_thumbs()
	apply_style(_p)


## false (e lo si dice) se l'elenco è pieno o l'allegato è vuoto.
func add_attachment(a: Dictionary) -> bool:
	if attachments.is_full():
		_set_status(TutorLang.t(ATTACH_FULL))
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


## La miniatura (cliccabile) dell'allegato `index`.
func thumb_button(index: int) -> Button:
	return thumbs.get_child(index).get_meta("thumb") as Button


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
	_recording_seconds = seconds
	_refresh_recording()
	_refresh()


func set_busy(busy: bool) -> void:
	_busy = busy
	if busy:
		wait_row.start(COMPACTING if _compacting else BUSY)
	else:
		wait_row.stop()
	if busy:
		_set_status("")
		_on_scroll_range()
	_refresh()


## La richiesta in volo è una compattazione (cambia la scritta dell'attesa).
func set_compacting(on: bool) -> void:
	_compacting = on
	wait_row.set_text(COMPACTING if on else BUSY)


## La risposta (forma di StepSchema.question_schema) entra nella conversazione sotto la
## domanda che l'ha chiesta, che da quel momento è definitiva.
func show_answer(data: Dictionary) -> void:
	links_dropped.emit()
	_clear_link_notes()
	_pending = null
	_add_card(data)
	_in_flight = []
	_in_flight_text = ""
	_set_status("")


## Il turno non è andato (errore del modello, cancello rifiutato): la domanda lascia la
## conversazione e torna nel campo con i suoi allegati, per riprovare; quello che la persona
## ha scritto nel frattempo resta sotto. L'errore si vede sotto la conversazione.
func fail_question(message: String) -> void:
	if _pending != null:
		messages.remove_child(_pending)
		_pending.queue_free()
		_pending = null
		var typed := field.text
		field.text = _in_flight_text + ("\n" + typed if typed.strip_edges() != "" else "")
		_cap_field()
		var later := attachments.items()
		attachments.clear()
		for a in _in_flight + later:
			attachments.add(a)
		_in_flight = []
		_in_flight_text = ""
		_rebuild_thumbs()
		empty_label.visible = message_count() == 0
	_set_status(message)


## Tutta la chat `chat` (TutorChat), con la riga dove è stata compattata.
## `drop_links` false: è la stessa chat ridisegnata (dopo una compattazione).
func show_chat(chat: TutorChat, drop_links := true) -> void:
	if drop_links:
		links_dropped.emit()
	_link_card = null
	_pending = null
	for c in messages.get_children():
		messages.remove_child(c)
		c.queue_free()
	for i in chat.messages.size():
		if i == chat.compacted and i > 0:
			_add_message(_divider())
		var m: Dictionary = chat.messages[i]
		if m.get("role") == "user":
			_add_message(UserBubble.new(str(m.get("text", "")), m.get("attachments", []), m.get("_thumbs", [])))
		else:
			_add_card(m.get("data", {}))
	empty_label.visible = chat.is_empty()
	show_usage(chat.usage)


## `usage`: i token spesi per la chat mostrata.
func show_usage(usage: TokenUsage) -> void:
	_usage = usage
	usage_label.visible = usage != null and not usage.is_empty()
	usage_label.text = usage.text(USAGE, USAGE_PARTIAL) if usage_label.visible else ""


## Quanti messaggi (domande e risposte) ci sono nella conversazione.
func message_count() -> int:
	var n := 0
	for c in messages.get_children():
		if c is UserBubble or c is TutorAnswerCard:
			n += 1
	return n


## Le schede delle risposte, in ordine.
func cards() -> Array[TutorAnswerCard]:
	var out: Array[TutorAnswerCard] = []
	for c in messages.get_children():
		if c is TutorAnswerCard:
			out.append(c)
	return out


## L'ultima risposta, o null.
func last_card() -> TutorAnswerCard:
	var all := cards()
	return all[-1] if not all.is_empty() else null


## Un errore della domanda o di una cattura: domanda e allegati restano per riprovare.
func show_error(message: String) -> void:
	_set_status(message)


## Un avviso che non è un errore (compattazione non riuscita): resta fino alla prossima domanda.
func show_notice(text: String) -> void:
	notice_label.text = text
	notice_label.visible = text != ""


## Perché il riferimento cliccato non si può evidenziare ("" toglie la riga): sotto la
## risposta di cui è stato cliccato (o l'ultima).
func show_link_note(text: String) -> void:
	_clear_link_notes()
	var card := _link_card if is_instance_valid(_link_card) else last_card()
	if card != null:
		card.show_link_note(text)


## Gli id e il colore dei link delle risposte (vedi TutorText.to_bbcode).
func links() -> Dictionary:
	return {"ids": _link_ids, "color": _p.get("accent", TutorStyle.FALLBACK.accent)}


# --- Internals ---


func _refresh_recording() -> void:
	recording_label.text = TutorLang.t(RECORDING) % TutorLang.decimal(_recording_seconds)


func _add_message(c: Control) -> void:
	messages.add_child(c)
	_style_message(c)
	empty_label.visible = false
	_follow_until = Engine.get_process_frames() + FOLLOW_FRAMES
	_on_scroll_range()


func _add_card(data: Dictionary) -> void:
	var card := TutorAnswerCard.new()
	card.meta_clicked.connect(_on_meta_clicked.bind(card))
	card.data = data.duplicate(true)
	_add_message(card)


func _style_message(c: Node) -> void:
	if c is TutorAnswerCard:
		(c as TutorAnswerCard).apply_style(_p, links())
	elif c is UserBubble:
		(c as UserBubble).apply_style(_p)
	elif c.has_meta("divider"):
		TutorStyle.label(c.get_meta("divider_label"), _p, "caption")


func _divider() -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = TutorLang.t(COMPACTED_LINE)
	for i in 2:
		var line := HSeparator.new()
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(line)
	row.add_child(label)
	row.move_child(label, 1)
	row.set_meta("divider", true)
	row.set_meta("divider_label", label)
	return row


## La conversazione ha cambiato altezza: la vista va in fondo solo subito dopo un messaggio
## nuovo o se era già in fondo; chi sta rileggendo una risposta vecchia resta dov'è.
func _on_scroll_range() -> void:
	if _at_bottom or Engine.get_process_frames() <= _follow_until:
		conversation.scroll_vertical = int(conversation.get_v_scroll_bar().max_value)
	_at_bottom = _is_at_bottom()


func _is_at_bottom() -> bool:
	var bar := conversation.get_v_scroll_bar()
	return bar.value >= bar.max_value - bar.page - 2.0


func _clear_link_notes() -> void:
	for c in cards():
		c.show_link_note("")


static func _thumbs_of(list: Array) -> Array:
	var out: Array = []
	for a in list:
		if a is Dictionary and a.get("thumb") is Texture2D:
			out.append(a.thumb)
	return out


## Solo gli id ammessi: il tag lo scrive TutorText, ma il clic si controlla di nuovo.
func _on_meta_clicked(meta: Variant, card: TutorAnswerCard) -> void:
	if meta is String and _link_ids.has(meta):
		_link_card = card
		link_clicked.emit(meta)


func _on_frame_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		field.grab_focus()


## Invio manda, Maiusc+Invio va a capo (lo fa il campo).
func _on_field_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo or k.shift_pressed:
		return
	if k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
		if field.is_inside_tree():
			field.accept_event()
		_on_send()


func _cap_field() -> void:
	if field.text.length() > TutorPrompts.QUESTION_MAX:
		field.text = field.text.left(TutorPrompts.QUESTION_MAX)
		field.set_caret_line(field.get_line_count() - 1)
		field.set_caret_column(field.get_line(field.get_line_count() - 1).length())


func _on_send() -> void:
	if _busy or _recording != "":
		return
	if field.text.strip_edges() == "" and attachments.count() == 0:
		return
	if attachments.count() > 0 and _vision == TutorProviders.VISION_NO:
		_set_status(TutorLang.message(NO_VISION_SEND, [_vision_model]))
		return
	links_dropped.emit()
	_clear_link_notes()
	_set_status("")
	show_notice("")
	_in_flight = attachments.items()
	_in_flight_text = field.text
	# La domanda entra subito nella conversazione; campo e allegati tornano liberi.
	_pending = UserBubble.new(TutorPrompts.clean_question(_in_flight_text), TutorAttachments.kinds_of(_in_flight),
		_thumbs_of(_in_flight))
	_add_message(_pending)
	field.text = ""
	for a in _in_flight:
		attachments.remove_same(a)
	_rebuild_thumbs()
	ask_requested.emit(_in_flight_text, _in_flight.duplicate(), effort_picker.effort())


func _on_menu(id: int) -> void:
	if id >= 0 and id < MENU.size():
		attach_requested.emit(MENU[id][0])


func _rebuild_thumbs() -> void:
	_fill_thumbs()
	_refresh()
	attachments_changed.emit()


func _fill_thumbs() -> void:
	for c in thumbs.get_children():
		thumbs.remove_child(c)
		c.queue_free()
	var items := attachments.items()
	for i in items.size():
		thumbs.add_child(_thumb(items[i], i))


func _thumb(a: Dictionary, index: int) -> Control:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 0)
	var kind := str(a.kind)
	var name_text: String = (PART_TIPS if a.get("part", false) else THUMB_TIPS).get(kind, "")
	var tip := TutorLang.message(name_text, [(a.frames as Array).size()]) if kind in TutorAttachments.VIDEO_KINDS \
		else TutorLang.t(name_text)
	item.tooltip_text = tip
	var pic := Button.new()
	pic.icon = a.get("thumb")
	pic.custom_minimum_size = Vector2.ONE * TutorStyle.px(_p, THUMB_SIZE)
	pic.tooltip_text = TutorLang.t(PREVIEW_TIP) % tip
	pic.accessibility_name = tip
	TutorStyle.picture_button(pic, _p)
	pic.pressed.connect(preview_requested.emit.bind(a, tip))
	item.add_child(pic)
	item.set_meta("thumb", pic)
	var x := Button.new()
	x.text = "X"
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.pressed.connect(remove_attachment.bind(index))
	TutorStyle.icon_button(x, ["Close"], TutorLang.t(REMOVE))
	item.add_child(x)
	item.set_meta("remove", x)
	return item


func _attach_tooltip() -> String:
	if _vision == TutorProviders.VISION_NO:
		return TutorLang.t(ATTACH_NO_VISION) % _vision_model
	if attachments.is_full():
		return TutorLang.t(ATTACH_FULL)
	return TutorLang.t(ATTACH_TOOLTIP)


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
		popup.set_item_tooltip(i, (TutorLang.again(_game_unavailable) if _game_unavailable != "" else TutorLang.t(GAME_OFF)) if off else "")


func _set_status(text: String) -> void:
	status_label.text = text
	status_label.visible = text != ""
