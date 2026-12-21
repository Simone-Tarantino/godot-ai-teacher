@tool
class_name TutorAskWindow
extends Window
## La finestra di «Chiedi al tutor»: contiene il TutorAskBox (lo stesso del
## pannello di prima, spostato qui) e non blocca l'editor. Non è esclusiva, non
## si chiude cliccando fuori e non sta sempre in primo piano: è *transient*
## rispetto alla finestra dell'editor, quindi resta sopra l'editor senza
## fermarlo. Si sposta, si ridimensiona e si riduce a una barra compatta con
## il suo pulsante (non si usa la riduzione a icona del sistema).
##
## Chiuderla (X) la nasconde soltanto: domanda, allegati, conversazione e domanda
## in volo restano, e un riferimento evidenziato non si spegne. Se una risposta
## arriva mentre è chiusa o compatta, `news_changed(true)` lo dice (il pannello
## lo mostra sull'icona) finché non la si rivede aperta per intero.
## L'intestazione porta l'icona del tutor, «Tutor», il titolo della chat corrente
## e i comandi delle chat (nuova, chat salvate, elimina con conferma, compatta):
## sono intenzioni (segnali) che il plugin porta a TutorQuestion. Compatta, la
## finestra è una barra con icona, «Tutor», titolo, stato e il pulsante «Espandi».
## Posizione, dimensione e stato compatto li salva il plugin (TutorSettings) a
## partire da `geometry()`; `restore()` li rimette, ricentrando la finestra se
## è fuori dagli schermi attuali.

## Una risposta (o un errore della domanda) non ancora vista: true; vista: false.
signal news_changed(unseen: bool)
## Spostata a mano tra compatta e intera, o chiusa: è il momento di salvarne la geometria.
signal geometry_changed()
signal new_chat_requested()
signal chat_open_requested(id: String)
signal chat_delete_requested(id: String)
signal compact_requested()
## Annulla durante l'attesa: la richiesta in volo (domanda o compattazione) va fermata.
signal cancel_requested()

const TITLE := "Chiedi al tutor"
const HEADER_TEXT := "Tutor"
const UNTITLED := "Nuova chat"
const COMPACT_TIP := "Riduci a una barra"
const EXPAND_TIP := "Espandi la finestra"
const EXPAND_TEXT := "Espandi"
const COMPACT_ICONS := ["CollapseTree"]
const EXPAND_ICONS := ["ExpandTree"]
## L'icona del tutor: la stessa di «Chiedi al tutor» nel pannello (TutorDock.ASK_ICONS).
const HEADER_ICONS := ["Info"]
## Comandi delle chat: testo (tooltip) e icone dell'editor (verificate in Godot 4.5.1).
const NEW_CHAT := "Nuova chat"
const NEW_CHAT_ICONS := ["New"]
const CHATS := "Chat salvate"
const CHATS_ICONS := ["History"]
const DELETE := "Elimina questa chat"
const DELETE_ICONS := ["Remove"]
## Nessuna icona dell'editor dice «compatta» (verificato in 4.5.1): resta una parola.
const COMPACT_CHAT := "Compatta"
const COMPACT_CHAT_TIP := "Compatta la conversazione: i messaggi vecchi diventano un riepilogo per il tutor, a schermo restano tutti"
const NO_CHATS := "Nessuna chat salvata"
const DELETE_TITLE := "Elimina la chat"
const DELETE_TEXT := "Eliminare la chat «%s»? Il file sul disco viene cancellato e non si può recuperare."
const DELETE_OK := "Elimina"
const STATUS_BUSY := "sta pensando…"
const STATUS_COMPACTING := "compatta la conversazione…"
const STATUS_ANSWER := "nessuna novità"
const STATUS_NEWS := "nuova risposta"
## Dimensioni (prima della scala dell'editor).
const DEFAULT_SIZE := Vector2(440, 600)
const MIN_SIZE := Vector2(320, 260)
## La parte alta della finestra (dove si afferra) che deve stare in uno schermo
## perché una posizione salvata sia ancora buona.
const GRIP_HEIGHT := 32

var ask_box: TutorAskBox
## Intestazione: icona, «Tutor», titolo della chat, stato (solo da compatta), comandi
## delle chat (solo da intera) e pulsante per ridurre/espandere.
var header := HBoxContainer.new()
var header_icon := TextureRect.new()
var header_title := Label.new()
var chat_title := Label.new()
var header_status := Label.new()
var compact_chat_button := Button.new()
var new_chat_button := Button.new()
var chats_button := MenuButton.new()
var delete_button := Button.new()
var compact_button := Button.new()
var delete_dialog := ConfirmationDialog.new()
## L'anteprima di un allegato non ancora inviato.
var preview: TutorPreviewWindow
## Colori e font in uso (TutorStyle.palette()).
var palette: Dictionary
## Seam per i test: () -> Array di Rect2i, gli schermi dove la finestra può stare.
var screens: Callable = _screens
## () -> Array di {"id", "title", "updated"}: le chat salvate (TutorQuestion.list_chats).
var list_chats: Callable = _no_chats

var _background := PanelContainer.new()
var _pad := MarginContainer.new()
var _compact := false
var _unseen := false
var _busy := false
var _compacting := false
## La chat mostrata (la stessa di TutorQuestion: il titolo arriva con la prima risposta).
var _chat: TutorChat = null
## Gli id delle voci del menu delle chat salvate.
var _menu_ids: Array[String] = []
## La dimensione da intera (si ricorda mentre è compatta).
var _full_size := Vector2i.ZERO
## Già posizionata almeno una volta (da restore() o al primo open()).
var _placed := false
var _pending_rect := Rect2i()
## Nascosta per una cattura dell'editor: va rimostrata alla fine.
var _hidden_for_capture := false
## Una cattura dell'editor è in corso: aprirla adesso la metterebbe nell'immagine.
var _capturing := false
## Chiesta durante una cattura: si apre alla fine.
var _open_after_capture := false
## La chat che la conferma in corso elimina (quella mostrata quando la si è chiesta).
var _delete_id := ""


## `p`: la tavolozza (TutorStyle.palette()); vuota = quella del tema dell'editor.
func _init(p := {}) -> void:
	name = "TutorAskWindow"
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	visible = false
	transient = true
	exclusive = false
	popup_window = false
	always_on_top = false
	unresizable = false
	wrap_controls = false
	palette = p if not p.is_empty() else TutorStyle.palette()
	_build()
	_apply_sizes()
	close_requested.connect(_on_close_requested)
	visibility_changed.connect(_on_visibility_changed)


func _build() -> void:
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_background)
	var col := VBoxContainer.new()
	_background.add_child(col)
	header_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	header_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(header_icon)
	header_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(header_title)
	chat_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_status.size_flags_horizontal = Control.SIZE_SHRINK_END
	# Il titolo si accorcia con «…»; lo stato è breve e resta intero.
	chat_title.clip_text = true
	chat_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for l in [chat_title, header_status]:
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(l)
	for b in [compact_chat_button, new_chat_button, chats_button, delete_button]:
		header.add_child(b)
	compact_chat_button.pressed.connect(compact_requested.emit)
	new_chat_button.pressed.connect(new_chat_requested.emit)
	delete_button.pressed.connect(_ask_delete)
	chats_button.flat = false
	chats_button.get_popup().about_to_popup.connect(_fill_chats_menu)
	chats_button.get_popup().id_pressed.connect(_on_chat_chosen)
	compact_button.pressed.connect(func() -> void: set_compact(not _compact, true))
	header.add_child(compact_button)
	var header_pad := MarginContainer.new()
	header_pad.add_child(header)
	col.add_child(header_pad)
	_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ask_box = TutorAskBox.new(palette)
	ask_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Il titolo c'è già nell'intestazione (e nella barra della finestra).
	ask_box.heading.visible = false
	_pad.add_child(ask_box)
	col.add_child(_pad)
	delete_dialog.dialog_autowrap = true
	delete_dialog.transient = true
	delete_dialog.confirmed.connect(_on_delete_confirmed)
	add_child(delete_dialog)
	preview = TutorPreviewWindow.new(palette)
	add_child(preview)
	ask_box.preview_requested.connect(preview.open)
	ask_box.attachments_changed.connect(_on_attachments_changed)
	ask_box.cancel_requested.connect(cancel_requested.emit)
	preview.remove_requested.connect(_remove_attachment)
	_set_texts()
	_apply_style()


## I testi fissi, nella lingua in uso (titolo della chat, stato e tooltip: `_refresh_header`).
func _set_texts() -> void:
	title = TutorLang.t(TITLE)
	header_title.text = TutorLang.t(HEADER_TEXT)
	for pair in [[compact_chat_button, COMPACT_CHAT], [new_chat_button, NEW_CHAT], [chats_button, CHATS],
			[delete_button, DELETE]]:
		TutorStyle.set_text(pair[0], TutorLang.t(pair[1]))
	delete_dialog.title = TutorLang.t(DELETE_TITLE)
	delete_dialog.ok_button_text = TutorLang.t(DELETE_OK)
	delete_dialog.cancel_button_text = TutorLang.t("Annulla")


func _apply_style() -> void:
	var margin := TutorStyle.px(palette, TutorDock.PADDING)
	for side in ["left", "right", "top", "bottom"]:
		_pad.add_theme_constant_override("margin_" + side, margin)
		(header.get_parent() as MarginContainer).add_theme_constant_override("margin_" + side,
			margin if side != "bottom" else 0)
	var bg := TutorStyle.box(palette, palette.base, Color(0, 0, 0, 0), 0)
	bg.set_corner_radius_all(0)  # Riempie la finestra: niente angoli arrotondati.
	_background.add_theme_stylebox_override("panel", bg)
	TutorStyle.label(header_title, palette, "section")
	TutorStyle.label(chat_title, palette, "heading")
	TutorStyle.label(header_status, palette, "caption")
	header_icon.texture = TutorStyle.editor_icon(HEADER_ICONS)
	header_icon.visible = header_icon.texture != null
	header_icon.custom_minimum_size = Vector2.ONE * TutorStyle.px(palette, 16)
	for pair in [[new_chat_button, NEW_CHAT_ICONS, NEW_CHAT], [chats_button, CHATS_ICONS, CHATS],
			[delete_button, DELETE_ICONS, DELETE]]:
		TutorStyle.icon_button(pair[0], pair[1], TutorLang.t(pair[2]))
	compact_chat_button.tooltip_text = TutorLang.t(COMPACT_CHAT_TIP)
	compact_chat_button.flat = true
	compact_chat_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_refresh_header()
	ask_box.apply_style(palette)
	preview.apply_style(palette)


## Il tema dell'editor è cambiato (per esempio da scuro a chiaro): si rilegge.
func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and Engine.is_editor_hint() and ask_box != null:
		palette = TutorStyle.palette()
		_apply_style()


func _apply_sizes() -> void:
	min_size = _scaled(MIN_SIZE)
	if _full_size == Vector2i.ZERO:
		_full_size = _scaled(DEFAULT_SIZE)
	size = _full_size


func _scaled(v: Vector2) -> Vector2i:
	return Vector2i(TutorStyle.px(palette, v.x), TutorStyle.px(palette, v.y))


# --- Chiamati dal plugin ---


## La lingua è cambiata: finestra, conversazione, anteprima e conferma aperta.
func retranslate() -> void:
	_set_texts()
	delete_dialog.dialog_text = TutorLang.again(delete_dialog.dialog_text)
	ask_box.retranslate()
	preview.retranslate()
	_apply_style()


## Rimette la geometria salvata (TutorSettings): `rect` vuoto = nessuna, la
## finestra si centra alla prima apertura. Si applica alla prossima `open()`.
func restore(rect: Rect2i, compact: bool) -> void:
	_pending_rect = rect
	var least := _scaled(MIN_SIZE)
	if rect.size.x > 0 and rect.size.y > 0:
		if _compact:
			set_compact(false)
		_full_size = Vector2i(maxi(rect.size.x, least.x), maxi(rect.size.y, least.y))
		size = _full_size
	_placed = false
	if compact != _compact:
		set_compact(compact)


## Apre la finestra o la porta in primo piano. Compatta resta compatta, a meno
## che ci sia una risposta da leggere: allora si riespande. Il campo della
## domanda prende il focus.
func open() -> void:
	if _capturing:
		_open_after_capture = true
		return
	if _compact and _unseen:
		set_compact(false, true)
	if not visible:
		_place()
		show()
	if is_inside_tree() and visible:
		grab_focus()
		if ask_box.field.is_visible_in_tree():
			ask_box.field.grab_focus()
	_set_unseen(false)


## Il rettangolo da salvare (posizione e dimensione da intera) e lo stato compatto.
func geometry() -> Dictionary:
	if not _placed:  # Mai aperta in questa sessione: resta quella salvata.
		return {"rect": _pending_rect, "compact": _compact}
	return {"rect": Rect2i(position, Vector2i(size.x, _full_size.y) if _compact else size), "compact": _compact}


func is_compact() -> bool:
	return _compact


## C'è una risposta (o un errore della domanda) non ancora vista.
func has_news() -> bool:
	return _unseen


## Compatta: solo l'intestazione (titolo, stato, pulsante); intera: torna la
## dimensione di prima. `by_hand`: l'ha chiesto la persona (si salva).
func set_compact(on: bool, by_hand := false) -> void:
	if on == _compact:
		return
	if on:
		_full_size = size
	_compact = on
	_pad.visible = not on
	if on:
		var h := int(ceil(_background.get_combined_minimum_size().y))
		min_size = Vector2i(_scaled(MIN_SIZE).x, h)
		max_size = Vector2i(16384, h)
		size = Vector2i(size.x, h)
	else:
		max_size = Vector2i.ZERO
		min_size = _scaled(MIN_SIZE)
		size = _full_size
		if visible:
			_set_unseen(false)
	_refresh_header()
	if by_hand:
		geometry_changed.emit()


## Domanda in volo: il riquadro la mostra come prima, l'intestazione compatta la dice;
## intanto non si cambia chat.
func set_busy(busy: bool) -> void:
	_busy = busy
	ask_box.set_busy(busy)
	preview.remove_button.disabled = busy
	_refresh_header()


## La richiesta in volo è una compattazione.
func set_compacting(on: bool) -> void:
	_compacting = on
	ask_box.set_compacting(on)
	_refresh_header()


## La chat da mostrare (nuova, riaperta, ripresa all'avvio): tutta la conversazione.
func show_chat(chat: TutorChat) -> void:
	_chat = chat
	ask_box.show_chat(chat)
	_refresh_header()


## La chat è stata compattata: si ridisegna con la riga divisoria (i link restano).
func show_compacted() -> void:
	if _chat != null:
		ask_box.show_chat(_chat, false)
	_refresh_header()


## Un avviso (compattazione non riuscita, salvataggio): resta fino alla prossima domanda.
func show_notice(message: String) -> void:
	ask_box.show_notice(message)


## La risposta arriva alla conversazione; se la finestra è chiusa o compatta resta da vedere.
func show_answer(data: Dictionary) -> void:
	ask_box.show_answer(data)
	_note_news()


## La richiesta è stata annullata: la domanda torna nel campo con i suoi allegati. Se non
## ce n'è una in volo (si è annullata una compattazione automatica, a risposta già data)
## non cambia nulla. Non è una novità da vedere: l'ha voluto la persona.
func show_cancelled() -> void:
	ask_box.fail_question("")


## Un errore della domanda: come la risposta, va visto.
func show_question_error(message: String) -> void:
	ask_box.fail_question(message)
	_note_news()


## Una cattura dell'editor sta per iniziare (true) o è finita (false): la
## finestra non deve finire nell'immagine né coprire l'editor.
func hide_for_capture(on: bool) -> void:
	_capturing = on
	if on:
		if visible:
			_hidden_for_capture = true
			preview.close()
			hide()
		return
	if _hidden_for_capture:
		_hidden_for_capture = false
		show()
	if _open_after_capture:
		_open_after_capture = false
		open()


## Vero se `saved` (coordinate dello schermo) ha la parte alta su uno degli
## `screens`: altrimenti la finestra non si potrebbe afferrare e va ricentrata.
static func fits_screens(saved: Rect2i, screen_rects: Array) -> bool:
	if saved.size.x <= 0 or saved.size.y <= 0:
		return false
	var grip := Rect2i(saved.position, Vector2i(saved.size.x, mini(GRIP_HEIGHT, saved.size.y)))
	for s in screen_rects:
		var r: Rect2i = s
		var i := r.intersection(grip)
		if i.size.x * 2 >= grip.size.x and i.size.y == grip.size.y:
			return true
	return false


# --- Internals ---


func _place() -> void:
	if _placed:
		return
	_placed = true
	var rect := _pending_rect
	_pending_rect = Rect2i()
	if fits_screens(rect, screens.call()):
		position = rect.position
		size = Vector2i(rect.size.x, size.y) if _compact else _full_size
		return
	_center()


func _center() -> void:
	var area := Rect2i()
	var all: Array = screens.call()
	if is_inside_tree() and not is_embedded() and DisplayServer.get_name() != "headless":
		var main := get_tree().root
		area = Rect2i(main.position, main.size)
	elif not all.is_empty():
		area = all[0]
	if area.size.x <= 0:
		return
	var s := size
	s = Vector2i(mini(s.x, area.size.x), mini(s.y, area.size.y))
	size = s
	position = area.position + (area.size - s) / 2


## Gli schermi: quelli del sistema per una finestra a sé, l'area dell'editor
## per una finestra incorporata (Single Window Mode, headless).
func _screens() -> Array:
	var out: Array = []
	if is_inside_tree() and not is_embedded() and DisplayServer.get_name() != "headless":
		for i in DisplayServer.get_screen_count():
			out.append(DisplayServer.screen_get_usable_rect(i))
	elif is_inside_tree() and get_parent() != null:
		out.append(Rect2i(Vector2i.ZERO, Vector2i(get_parent().get_viewport().get_visible_rect().size)))
	return out


static func _no_chats() -> Array:
	return []


## Data e ora (TutorLang.date), nell'ora locale.
static func date_text(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	var t := Time.get_datetime_dict_from_unix_time(unix + bias * 60)
	return TutorLang.date(t)


func _fill_chats_menu() -> void:
	var popup := chats_button.get_popup()
	popup.clear()
	_menu_ids.clear()
	var all: Variant = list_chats.call() if list_chats.is_valid() else []
	if not all is Array or all.is_empty():
		popup.add_item(TutorLang.t(NO_CHATS), 0)
		popup.set_item_disabled(0, true)
		return
	for e in all:
		if not e is Dictionary:
			continue
		var i := _menu_ids.size()
		var t := str(e.get("title", ""))
		popup.add_radio_check_item("%s — %s" % [t if t != "" else TutorLang.t(UNTITLED), date_text(int(e.get("updated", 0)))], i)
		popup.set_item_checked(popup.get_item_index(i), _chat != null and str(e.get("id", "")) == _chat.id)
		_menu_ids.append(str(e.get("id", "")))


func _on_chat_chosen(id: int) -> void:
	if id >= 0 and id < _menu_ids.size():
		chat_open_requested.emit(_menu_ids[id])


func _ask_delete() -> void:
	if _chat == null or _chat.is_empty():
		return
	_delete_id = _chat.id
	delete_dialog.dialog_text = TutorLang.message(DELETE_TEXT, [_chat.title if _chat.title != "" else TutorLang.t(UNTITLED)])
	if is_inside_tree() and visible:
		delete_dialog.popup_centered()


func _on_delete_confirmed() -> void:
	if _delete_id != "":
		chat_delete_requested.emit(_delete_id)
		_delete_id = ""


## L'anteprima segue il suo allegato: tolto o inviato, si chiude.
func _on_attachments_changed() -> void:
	if _index_of(preview.attachment()) < 0:
		preview.close()


func _remove_attachment(a: Dictionary) -> void:
	var i := _index_of(a)
	if i >= 0:
		ask_box.remove_attachment(i)


## La posizione proprio di `a` (non di uno uguale) tra gli allegati da inviare, o -1.
func _index_of(a: Dictionary) -> int:
	var items := ask_box.attachments.items()
	for i in items.size():
		if is_same(items[i], a):
			return i
	return -1


func _on_close_requested() -> void:
	preview.close()
	hide()
	geometry_changed.emit()


func _on_visibility_changed() -> void:
	if visible and not _compact:
		_set_unseen(false)


func _note_news() -> void:
	if not visible or _compact:
		_set_unseen(true)
	_refresh_header()


func _set_unseen(on: bool) -> void:
	if on != _unseen:
		_unseen = on
		_refresh_header()
		news_changed.emit(on)


func _refresh_header() -> void:
	var tip := TutorLang.t(EXPAND_TIP if _compact else COMPACT_TIP)
	compact_button.set_meta(TutorStyle.ICON_META, tip)
	TutorStyle.icon_button(compact_button, EXPAND_ICONS if _compact else COMPACT_ICONS, tip)
	if _compact:
		# Dalla barra la via del ritorno si vede: un pulsante vero, con icona e scritta.
		compact_button.text = TutorLang.t(EXPAND_TEXT)
		compact_button.theme_type_variation = ""
		compact_button.custom_minimum_size = Vector2.ZERO
	chat_title.text = _chat.title if _chat != null and _chat.title != "" else TutorLang.t(UNTITLED)
	chat_title.tooltip_text = chat_title.text
	for b in [compact_chat_button, new_chat_button, chats_button, delete_button]:
		b.visible = not _compact
		b.disabled = _busy
	var empty := _chat == null or _chat.is_empty()
	delete_button.disabled = _busy or empty
	compact_chat_button.disabled = _busy or _chat == null or not _chat.can_compact(TutorChat.KEEP_MANUAL)
	var status := ""
	if _compact:
		# Una risposta da leggere conta più della compattazione che parte subito dopo.
		if _busy and not _compacting:
			status = STATUS_BUSY
		elif _unseen:
			status = STATUS_NEWS
		elif _busy:
			status = STATUS_COMPACTING
		elif ask_box.message_count() > 0:
			status = STATUS_ANSWER
	header_status.text = TutorLang.t(status)
	header_status.visible = status != ""
	header_status.add_theme_color_override("font_color", palette.accent if _unseen else palette.dim)
