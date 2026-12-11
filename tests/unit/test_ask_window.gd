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
	var scroll: Node = win.ask_box.get_parent()
	while scroll != null and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	assert_not_null(scroll, "a long answer scrolls")
	var pad := win.ask_box.get_parent() as MarginContainer
	assert_not_null(pad)
	assert_eq(pad.get_theme_constant("margin_left"), TutorStyle.px(win.palette, TutorDock.PADDING), "same padding as the dock")
	assert_false(win.ask_box.heading.visible, "the title is in the header, not twice")
	assert_eq(win.header_title.text, "Chiedi al tutor")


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
	assert_true(win.ask_box.answer_card.visible)
	assert_true(win.ask_box.busy_label.visible, "the question in flight is still in flight")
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
