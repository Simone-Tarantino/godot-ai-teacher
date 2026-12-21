extends GutTest
## La finestra di «Chiedi al tutor»: non bloccante, con l'AskBox dentro, che si
## chiude senza perdere nulla, si riduce a una barra, ricorda la geometria e si
## nasconde durante le catture dell'editor. In headless la finestra è incorporata:
## si provano la logica e la struttura dei nodi.

const SCREEN := Rect2i(0, 0, 1600, 900)

var win: TutorAskWindow


func before_each() -> void:
	win = TutorAskWindow.new()
	win.screens = func() -> Array: return [SCREEN]
	add_child_autofree(win)
	watch_signals(win)


func after_each() -> void:
	TutorStyle.icon_theme = null


func _fake_theme(names: Array) -> Theme:
	var t := Theme.new()
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for n in names:
		t.set_icon(n, "EditorIcons", ImageTexture.create_from_image(img))
	return t


func _att() -> Dictionary:
	var img := Image.create(40, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color.CORNFLOWER_BLUE)
	return TutorAttachments.make("editor_shot", [img])


func _answer() -> Dictionary:
	return {"title": "Il nodo Sprite2D", "summary": "Mostra un'immagine.", "points": [], "try_it": ""}


func _chat(n: int, title := "Il nodo Sprite2D") -> TutorChat:
	var c := TutorChat.create(1765400000)
	for i in n:
		var a := _answer()
		a.title = title
		c.add_exchange("Domanda %d" % i, [], a, 1765400000 + i)
	return c


# --- Struttura ---


func test_a_non_blocking_resizable_window_with_the_ask_box_inside() -> void:
	assert_eq(win.title, "Chiedi al tutor")
	assert_false(win.visible, "hidden until opened from the dock")
	assert_false(win.exclusive, "does not block the editor")
	assert_false(win.popup_window, "does not close on a click outside")
	assert_false(win.always_on_top)
	assert_true(win.transient, "stays above the editor window")
	assert_false(win.unresizable)
	assert_gte(win.min_size.x, 300)
	assert_gte(win.min_size.y, 200)
	assert_true(win.ask_box is TutorAskBox)
	assert_true(win.is_ancestor_of(win.ask_box))
	assert_true(win.ask_box.conversation is ScrollContainer, "a long conversation scrolls")
	assert_true(win.ask_box.is_ancestor_of(win.ask_box.field), "the field stays below, outside the scroll")
	assert_false(win.ask_box.conversation.is_ancestor_of(win.ask_box.field))
	var pad := win.ask_box.get_parent() as MarginContainer
	assert_not_null(pad)
	assert_eq(pad.get_theme_constant("margin_left"), TutorStyle.px(win.palette, TutorDock.PADDING), "same padding as the dock")
	assert_false(win.ask_box.heading.visible, "the title is in the header, not twice")
	assert_eq(win.header_title.text, "Tutor")


func test_open_shows_it_centered_and_close_only_hides_it() -> void:
	win.open()
	assert_true(win.visible)
	var r := Rect2i(win.position, win.size)
	assert_true(SCREEN.encloses(r))
	assert_almost_eq(float(r.get_center().x), float(SCREEN.get_center().x), 2.0)
	win.close_requested.emit()
	assert_false(win.visible)
	assert_signal_emitted(win, "geometry_changed", "closing saves the geometry")
	assert_false(win.is_queued_for_deletion())


func test_closing_keeps_question_attachments_answer_and_link() -> void:
	watch_signals(win.ask_box)
	win.open()
	win.ask_box.field.text = "Cos'è?"
	win.ask_box.add_attachment(_att())
	win.show_answer(_answer())
	win.ask_box.field.text = "E poi?"
	win.set_busy(true)
	win.close_requested.emit()
	win.open()
	assert_eq(win.ask_box.field.text, "E poi?")
	assert_eq(win.ask_box.message_count(), 1)
	assert_true(win.ask_box.wait_row.visible, "the question in flight is still in flight")
	assert_signal_emit_count(win.ask_box, "links_dropped", 1, "only the answer itself; closing does not drop the link")


func test_open_brings_back_the_same_place() -> void:
	win.open()
	win.position = Vector2i(100, 120)
	win.close_requested.emit()
	win.open()
	assert_eq(win.position, Vector2i(100, 120))


# --- Compatta ---


func test_compact_shrinks_to_the_header_and_remembers_the_size() -> void:
	win.open()
	win.size = Vector2i(500, 640)
	win.compact_button.pressed.emit()
	assert_true(win.is_compact())
	assert_false(win.ask_box.is_visible_in_tree(), "only the header")
	assert_true(win.header.is_visible_in_tree())
	assert_lt(win.size.y, 200)
	assert_eq(win.size.x, 500, "keeps its width")
	assert_eq(win.compact_button.tooltip_text, TutorAskWindow.EXPAND_TIP)
	assert_signal_emitted(win, "geometry_changed")
	win.compact_button.pressed.emit()
	assert_false(win.is_compact())
	assert_eq(win.size, Vector2i(500, 640), "the size from before")
	assert_true(win.ask_box.is_visible_in_tree())
	assert_eq(win.compact_button.tooltip_text, TutorAskWindow.COMPACT_TIP)


func test_compact_header_says_what_is_going_on() -> void:
	win.open()
	win.set_compact(true)
	assert_false(win.header_status.visible)
	win.set_busy(true)
	assert_eq(win.header_status.text, TutorAskWindow.STATUS_BUSY)
	win.set_busy(false)
	win.show_answer(_answer())
	assert_eq(win.header_status.text, TutorAskWindow.STATUS_NEWS)
	win.set_compact(false)
	assert_false(win.header_status.visible, "expanded: the box shows it all")
	win.set_compact(true)
	assert_eq(win.header_status.text, TutorAskWindow.STATUS_ANSWER)


func test_compact_button_is_an_icon_with_a_tooltip() -> void:
	TutorStyle.icon_theme = _fake_theme(TutorAskWindow.COMPACT_ICONS + TutorAskWindow.EXPAND_ICONS)
	var w := TutorAskWindow.new()
	add_child_autofree(w)
	assert_eq(w.compact_button.text, "")
	assert_not_null(w.compact_button.icon)
	assert_eq(w.compact_button.tooltip_text, "Riduci a una barra")
	var collapse: Texture2D = w.compact_button.icon
	w.set_compact(true)
	assert_ne(w.compact_button.icon, collapse)
	assert_eq(w.compact_button.tooltip_text, "Espandi la finestra")
	assert_eq(w.compact_button.text, "Espandi", "from the bar the way back is plain to see")
	assert_ne(w.compact_button.theme_type_variation, "FlatButton", "a real button, not a flat icon")
	w.set_compact(false)
	assert_eq(w.compact_button.text, "")


# --- Risposta non vista ---


func test_an_answer_while_closed_is_news_until_opened() -> void:
	win.show_answer(_answer())
	assert_true(win.has_news())
	assert_signal_emitted_with_parameters(win, "news_changed", [true])
	win.open()
	assert_false(win.has_news())
	assert_signal_emitted_with_parameters(win, "news_changed", [false])


func test_an_answer_while_compact_is_news_until_expanded() -> void:
	win.open()
	win.set_compact(true)
	win.show_question_error("Errore di rete.")
	assert_true(win.has_news())
	win.set_compact(false)
	assert_false(win.has_news())


func test_an_answer_with_the_window_open_is_not_news() -> void:
	win.open()
	win.show_answer(_answer())
	assert_false(win.has_news())
	assert_signal_not_emitted(win, "news_changed")


func test_open_from_compact_expands() -> void:
	win.open()
	win.set_compact(true)
	win.show_answer(_answer())
	win.open()
	assert_false(win.is_compact())
	assert_false(win.has_news())


# --- Geometria salvata ---


func test_restore_puts_it_back_where_it_was() -> void:
	win.restore(Rect2i(200, 150, 480, 520), false)
	win.open()
	assert_eq(win.position, Vector2i(200, 150))
	assert_eq(win.size, Vector2i(480, 520))
	assert_eq(win.geometry(), {"rect": Rect2i(200, 150, 480, 520), "compact": false})


func test_restore_compact_opens_compact_and_remembers_the_full_size() -> void:
	win.restore(Rect2i(200, 150, 480, 520), true)
	assert_true(win.is_compact())
	win.open()
	assert_true(win.is_compact(), "nothing new to read: it stays a bar")
	assert_eq(win.position, Vector2i(200, 150))
	assert_eq(win.size.x, 480)
	assert_eq(win.geometry(), {"rect": Rect2i(200, 150, 480, 520), "compact": true})
	win.set_compact(false)
	assert_eq(win.size, Vector2i(480, 520))


func test_open_from_compact_without_news_stays_compact() -> void:
	win.open()
	win.set_compact(true)
	win.close_requested.emit()
	win.open()
	assert_true(win.visible)
	assert_true(win.is_compact())


func test_restore_off_screen_recenters() -> void:
	win.restore(Rect2i(5000, 3000, 480, 520), false)
	win.open()
	assert_true(SCREEN.encloses(Rect2i(win.position, win.size)))


func test_geometry_before_opening_keeps_the_saved_one() -> void:
	win.restore(Rect2i(200, 150, 480, 520), false)
	assert_eq(win.geometry().rect, Rect2i(200, 150, 480, 520), "not opened: nothing is lost")


func test_fits_screens() -> void:
	var screens := [Rect2i(0, 0, 1000, 800), Rect2i(1000, 0, 800, 600)]
	assert_true(TutorAskWindow.fits_screens(Rect2i(100, 100, 400, 400), screens))
	assert_true(TutorAskWindow.fits_screens(Rect2i(900, 50, 400, 400), screens), "across two screens")
	assert_true(TutorAskWindow.fits_screens(Rect2i(800, 300, 400, 900), screens), "the bottom may hang out")
	assert_false(TutorAskWindow.fits_screens(Rect2i(1900, 100, 400, 400), screens), "right of everything")
	assert_false(TutorAskWindow.fits_screens(Rect2i(100, -200, 400, 100), screens), "title above the screen")
	assert_false(TutorAskWindow.fits_screens(Rect2i(1200, 700, 400, 400), screens), "a screen that is gone")
	assert_false(TutorAskWindow.fits_screens(Rect2i(), screens), "nothing saved")


# --- Catture dell'editor ---


func test_hidden_during_an_editor_capture_and_back_after() -> void:
	win.open()
	win.hide_for_capture(true)
	assert_false(win.visible)
	win.hide_for_capture(false)
	assert_true(win.visible)
	assert_signal_not_emitted(win, "geometry_changed", "not a close")


func test_a_closed_window_stays_closed_after_a_capture() -> void:
	win.hide_for_capture(true)
	win.hide_for_capture(false)
	assert_false(win.visible)


# --- Impostazioni ---


func test_settings_outside_the_editor_have_no_saved_geometry() -> void:
	assert_eq(TutorSettings.ask_window_rect(), Rect2i())
	assert_false(TutorSettings.ask_window_compact())
	TutorSettings.set_ask_window(Rect2i(1, 2, 3, 4), true)  # fuori dall'editor: non fa nulla
	assert_eq(TutorSettings.ask_window_rect(), Rect2i())


# --- Gestione delle chat nell'intestazione ---


func test_chat_buttons_are_editor_icons_with_italian_tooltips() -> void:
	TutorStyle.icon_theme = _fake_theme(["Info", "New", "History", "Remove", "Collapse", "CollapseTree", "ExpandTree"])
	var w := TutorAskWindow.new()
	add_child_autofree(w)
	for pair in [[w.new_chat_button, "Nuova chat"], [w.chats_button, "Chat salvate"],
			[w.delete_button, "Elimina questa chat"]]:
		var b: Button = pair[0]
		assert_eq(b.text, "", pair[1])
		assert_not_null(b.icon, pair[1])
		assert_eq(b.tooltip_text, pair[1])
	# Nessuna icona dell'editor dice «compatta»: resta una parola, con il tooltip che spiega.
	assert_eq(w.compact_chat_button.text, "Compatta")
	assert_null(w.compact_chat_button.icon)
	assert_eq(w.compact_chat_button.tooltip_text, TutorAskWindow.COMPACT_CHAT_TIP)
	assert_not_null(w.header_icon.texture, "the same icon as «Chiedi al tutor» in the dock")
	assert_eq(TutorAskWindow.HEADER_ICONS, TutorDock.ASK_ICONS)


func test_without_icons_the_chat_buttons_keep_their_text() -> void:
	for b in [win.new_chat_button, win.chats_button, win.delete_button, win.compact_chat_button]:
		assert_ne(b.text, "")


func test_the_header_names_the_chat() -> void:
	win.show_chat(TutorChat.create(1))
	assert_eq(win.chat_title.text, TutorAskWindow.UNTITLED)
	assert_eq(TutorAskWindow.UNTITLED, "Nuova chat")
	var c := _chat(1, "Come si muove un nodo")
	win.show_chat(c)
	assert_eq(win.chat_title.text, "Come si muove un nodo")
	assert_eq(win.chat_title.text_overrun_behavior, TextServer.OVERRUN_TRIM_ELLIPSIS)
	assert_eq(win.ask_box.message_count(), 2)


func test_the_title_appears_with_the_first_answer() -> void:
	var c := TutorChat.create(1)
	win.show_chat(c)
	c.add_exchange("Cos'è?", [], _answer(), 2)
	win.show_answer(_answer())
	assert_eq(win.chat_title.text, "Il nodo Sprite2D")


func test_the_compact_bar_says_what_it_is_and_what_is_going_on() -> void:
	TutorStyle.icon_theme = _fake_theme(["Info", "ExpandTree", "CollapseTree"])
	var w := TutorAskWindow.new()
	w.screens = func() -> Array: return [SCREEN]
	add_child_autofree(w)
	w.open()
	w.show_chat(_chat(1, "Il personaggio non salta"))
	w.set_compact(true)
	for c in [w.header_icon, w.header_title, w.chat_title, w.compact_button]:
		assert_true(c.is_visible_in_tree(), str(c))
	assert_eq(w.header_title.text, "Tutor")
	assert_eq(w.chat_title.text, "Il personaggio non salta")
	for b in [w.new_chat_button, w.chats_button, w.delete_button, w.compact_chat_button]:
		assert_false(b.is_visible_in_tree(), "only what says what it is and how it is going")
	w.set_busy(true)
	assert_eq(w.header_status.text, TutorAskWindow.STATUS_BUSY)
	assert_eq(TutorAskWindow.STATUS_BUSY, "sta pensando…")
	w.set_busy(false)
	w.show_answer(_answer())
	assert_eq(w.header_status.text, TutorAskWindow.STATUS_NEWS)
	assert_eq(TutorAskWindow.STATUS_NEWS, "nuova risposta")
	w.set_compact(false)
	for b in [w.new_chat_button, w.chats_button, w.delete_button, w.compact_chat_button]:
		assert_true(b.is_visible_in_tree())


func test_new_chat_and_compact_ask_the_plugin() -> void:
	win.show_chat(_chat(2))
	win.new_chat_button.pressed.emit()
	assert_signal_emit_count(win, "new_chat_requested", 1)
	win.compact_chat_button.pressed.emit()
	assert_signal_emit_count(win, "compact_requested", 1)


func test_the_chat_to_delete_is_the_one_shown_when_asked() -> void:
	var c := _chat(1, "Da buttare")
	win.show_chat(c)
	win.delete_button.pressed.emit()
	win.show_chat(_chat(1, "Un'altra"))
	win.delete_dialog.confirmed.emit()
	assert_signal_emitted_with_parameters(win, "chat_delete_requested", [c.id])


func test_a_new_answer_wins_over_the_compaction_in_the_bar() -> void:
	win.open()
	win.show_chat(_chat(4))
	win.set_compact(true)
	win.show_answer(_answer())
	win.set_compacting(true)
	win.set_busy(true)
	assert_eq(win.header_status.text, TutorAskWindow.STATUS_NEWS)
	win.set_compact(false)
	win.set_compact(true)
	assert_eq(win.header_status.text, TutorAskWindow.STATUS_COMPACTING, "once seen, the compaction shows")


func test_a_failed_question_comes_back_to_the_field() -> void:
	win.open()
	win.ask_box.field.text = "Cos'è?"
	win.ask_box.send_button.pressed.emit()
	win.show_question_error("Errore di rete.")
	assert_eq(win.ask_box.field.text, "Cos'è?")
	assert_eq(win.ask_box.message_count(), 0)


func test_opening_during_an_editor_video_waits_for_its_end() -> void:
	win.hide_for_capture(true)
	win.open()
	assert_false(win.visible, "it would end up in the video")
	win.hide_for_capture(false)
	assert_true(win.visible, "opened as soon as the recording ends")
	win.open()
	win.hide_for_capture(true)
	win.open()
	assert_false(win.visible)
	win.hide_for_capture(false)
	assert_true(win.visible)


func test_the_saved_chats_menu_lists_titles_and_dates_and_opens_one() -> void:
	var c := _chat(1)
	win.show_chat(c)
	win.list_chats = func() -> Array:
		return [{"id": c.id, "title": "Il nodo Sprite2D", "updated": 1765400000},
			{"id": "chat-vecchia", "title": "", "updated": 1765300000}]
	var popup := win.chats_button.get_popup()
	popup.about_to_popup.emit()
	assert_eq(popup.item_count, 2)
	assert_string_contains(popup.get_item_text(0), "Il nodo Sprite2D")
	assert_string_contains(popup.get_item_text(0), TutorAskWindow.date_text(1765400000))
	assert_string_contains(popup.get_item_text(1), TutorAskWindow.UNTITLED)
	assert_true(popup.is_item_checked(0), "the open chat is marked")
	assert_false(popup.is_item_checked(1))
	popup.id_pressed.emit(popup.get_item_id(1))
	assert_signal_emitted_with_parameters(win, "chat_open_requested", ["chat-vecchia"])


func test_no_saved_chats_is_said_in_the_menu() -> void:
	var popup := win.chats_button.get_popup()
	popup.about_to_popup.emit()
	assert_eq(popup.item_count, 1)
	assert_eq(popup.get_item_text(0), TutorAskWindow.NO_CHATS)
	assert_true(popup.is_item_disabled(0))


func test_deleting_asks_for_confirmation_first() -> void:
	var c := _chat(1, "Da buttare")
	win.show_chat(c)
	win.delete_button.pressed.emit()
	assert_signal_not_emitted(win, "chat_delete_requested")
	assert_string_contains(win.delete_dialog.dialog_text, "«Da buttare»")
	win.delete_dialog.canceled.emit()
	assert_signal_not_emitted(win, "chat_delete_requested")
	win.delete_button.pressed.emit()
	win.delete_dialog.confirmed.emit()
	assert_signal_emitted_with_parameters(win, "chat_delete_requested", [c.id])


func test_chat_buttons_wait_for_the_answer_and_follow_the_chat() -> void:
	win.show_chat(TutorChat.create(1))
	assert_true(win.delete_button.disabled, "nothing saved yet")
	assert_true(win.compact_chat_button.disabled, "nothing to compact")
	win.show_chat(_chat(2))
	assert_false(win.delete_button.disabled)
	assert_false(win.compact_chat_button.disabled)
	win.set_busy(true)
	for b in [win.new_chat_button, win.chats_button, win.delete_button, win.compact_chat_button]:
		assert_true(b.disabled, str(b))
	win.set_busy(false)
	assert_false(win.new_chat_button.disabled)


func test_a_compaction_is_shown_with_its_divider() -> void:
	var c := _chat(4)
	win.show_chat(c)
	win.set_compacting(true)
	win.set_busy(true)
	assert_eq(win.ask_box.busy_label.text, TutorAskBox.COMPACTING + " 0 s")
	c.apply_summary("riassunto", 2)
	win.set_busy(false)
	win.set_compacting(false)
	win.show_compacted()
	assert_true(win.ask_box.messages.get_child(2).has_meta("divider"))
	assert_eq(win.ask_box.message_count(), 8)


# --- Annullamento ---


func test_the_cancel_of_the_wait_row_is_forwarded() -> void:
	win.set_busy(true)
	win.ask_box.wait_row.cancel_button.pressed.emit()
	assert_signal_emitted(win, "cancel_requested")


func test_show_cancelled_puts_the_question_back() -> void:
	win.ask_box.field.text = "Perché cade?"
	win.ask_box.send_button.pressed.emit()
	win.set_busy(true)
	win.show_cancelled()
	win.set_busy(false)
	assert_eq(win.ask_box.field.text, "Perché cade?")


func test_show_cancelled_after_the_answer_is_harmless() -> void:
	win.ask_box.field.text = "Perché cade?"
	win.ask_box.send_button.pressed.emit()
	win.show_answer({"answer": "Perché sì.", "key_points": [], "try_next": ""})
	var count := win.ask_box.message_count()
	win.show_cancelled()
	assert_eq(win.ask_box.field.text, "")
	assert_eq(win.ask_box.message_count(), count)
