extends GutTest
## «Chiedi al tutor» (nella sua finestra, TutorAskWindow): campo, invio, allegati
## (miniature, X, n/5), menu «allega», registrazione, risposta in una scheda propria,
## errori. Il pannello del tutorial c'è accanto: la domanda non dipende da lui.

const USED := ["Image", "MainMovieWrite", "PlayScene", "Load", "Stop", "Close", "Help", "Tools", "Reload",
	"GuiVisibilityHidden", "GuiVisibilityVisible", "Edit", "NextFrame", "Add"]

var dock: TutorDock
var win: TutorAskWindow
var box: TutorAskBox


func before_each() -> void:
	dock = TutorDock.new()
	add_child_autofree(dock)
	win = TutorAskWindow.new(dock.palette)  # la stessa tavolozza: si confrontano i font
	add_child_autofree(win)
	win.open()
	box = win.ask_box
	watch_signals(box)


func after_each() -> void:
	TutorStyle.icon_theme = null


func _fake_theme(names: Array) -> Theme:
	var t := Theme.new()
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for n in names:
		t.set_icon(n, "EditorIcons", ImageTexture.create_from_image(img))
	return t


func _att(kind := "editor_shot") -> Dictionary:
	var img := Image.create(40, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color.CORNFLOWER_BLUE)
	return TutorAttachments.make(kind, [img])


func _answer() -> Dictionary:
	return {"title": "Il nodo Sprite2D", "summary": "Mostra un'immagine.", "points": ["Uno.", "Due."],
		"try_it": "Prova [b]questo[/b]."}


func _menu_index(kind: String) -> int:
	var popup := box.attach_button.get_popup()
	for i in popup.item_count:
		if popup.get_item_metadata(i) == kind:
			return i
	return -1


# --- Sempre disponibile ---


func test_the_question_is_in_the_panel_with_or_without_a_tutorial():
	assert_true(box.is_visible_in_tree())
	assert_true(box.field.is_visible_in_tree())
	assert_eq(box.heading.text, "Chiedi al tutor")
	assert_ne(box.field.placeholder_text, dock.request_field.placeholder_text, "distinct from Crea tutorial")
	assert_false(box.answer_card.visible, "no answer yet")
	assert_false(box.recording_row.visible)
	assert_false(box.busy_label.visible)
	var st := TutorialState.from_outline("r", {"title": "T", "steps": [{"id": "s0", "title": "A", "learn": "a"},
		{"id": "s1", "title": "B", "learn": "b"}, {"id": "s2", "title": "C", "learn": "c"}]})
	dock.show_outline(st)
	assert_true(box.field.is_visible_in_tree(), "still there during a tutorial")


func test_engine_busy_does_not_block_the_question():
	dock.set_busy(true)
	assert_false(box.send_button.disabled)
	assert_false(box.field.editable == false)


# --- Invio ---


func test_send_emits_the_text_and_the_attachments():
	box.field.text = "  Perché il personaggio cade?  "
	box.send_button.pressed.emit()
	assert_signal_emitted_with_parameters(box, "ask_requested", ["  Perché il personaggio cade?  ", []])


func test_enter_in_the_field_sends():
	box.field.text = "Cos'è?"
	box.field.text_submitted.emit("Cos'è?")
	assert_signal_emit_count(box, "ask_requested", 1)


func test_nothing_to_send_sends_nothing():
	box.field.text = "   "
	box.send_button.pressed.emit()
	assert_signal_not_emitted(box, "ask_requested")


func test_attachments_alone_can_be_sent():
	var a := _att()
	box.add_attachment(a)
	box.send_button.pressed.emit()
	assert_signal_emitted_with_parameters(box, "ask_requested", ["", [a]])


func test_waiting_for_the_answer():
	box.set_busy(true)
	assert_true(box.send_button.disabled)
	assert_true(box.busy_label.visible)
	assert_eq(box.busy_label.text, "Il tutor sta pensando…")
	box.field.text = "Cos'è?"
	box.field.text_submitted.emit("Cos'è?")
	assert_signal_not_emitted(box, "ask_requested")
	box.set_busy(false)
	assert_false(box.send_button.disabled)
	assert_false(box.busy_label.visible)


# --- Allegati ---


func test_thumbnails_counter_and_limit():
	assert_false(box.counter.visible, "no counter without attachments")
	for i in 5:
		assert_true(box.add_attachment(_att()))
	assert_eq(box.thumbs.get_child_count(), 5)
	assert_eq(box.counter.text, "5/5")
	assert_true(box.attach_button.disabled)
	assert_eq(box.attach_button.tooltip_text, TutorAskBox.ATTACH_FULL)
	assert_false(box.add_attachment(_att()))
	assert_eq(box.status_label.text, TutorAskBox.ATTACH_FULL)


func test_x_removes_an_attachment():
	var first := _att("editor_shot")
	var second := _att("file")
	box.add_attachment(first)
	box.add_attachment(second)
	assert_eq(box.counter.text, "2/5")
	box.remove_button(0).pressed.emit()
	assert_eq(box.attachments.items(), [second])
	assert_eq(box.thumbs.get_child_count(), 1)
	assert_eq(box.counter.text, "1/5")
	assert_eq(box.remove_button(0).tooltip_text, "Togli l'allegato")


func test_video_thumbnail_says_it_is_a_video():
	var frames: Array[Image] = []
	for i in 4:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		frames.append(img)
	box.add_attachment(TutorAttachments.make("game_video", frames))
	var tip: String = box.thumbs.get_child(0).tooltip_text
	assert_eq(tip, "Video del gioco: 4 fotogrammi")


func test_menu_lists_the_five_sources_and_emits_the_kind():
	var popup := box.attach_button.get_popup()
	assert_eq(popup.item_count, 5)
	for kind in ["editor_shot", "editor_video", "game_shot", "game_video", "file"]:
		assert_ne(_menu_index(kind), -1, kind)
	popup.id_pressed.emit(popup.get_item_id(_menu_index("file")))
	assert_signal_emitted_with_parameters(box, "attach_requested", ["file"])


func test_game_sources_only_while_the_game_runs():
	var popup := box.attach_button.get_popup()
	for kind in ["game_shot", "game_video"]:
		assert_true(popup.is_item_disabled(_menu_index(kind)), kind)
		assert_eq(popup.get_item_tooltip(_menu_index(kind)), TutorAskBox.GAME_OFF)
	assert_false(popup.is_item_disabled(_menu_index("editor_shot")))
	box.set_game_ready(true)
	for kind in ["game_shot", "game_video"]:
		assert_false(popup.is_item_disabled(_menu_index(kind)), kind)
	box.set_game_ready(false)
	assert_true(popup.is_item_disabled(_menu_index("game_shot")))


func test_no_vision_disables_attach_with_an_explanation():
	box.set_vision(TutorProviders.VISION_NO, "deepseek-v4-pro")
	assert_true(box.attach_button.disabled)
	assert_string_contains(box.attach_button.tooltip_text, "deepseek-v4-pro")
	assert_string_contains(box.attach_button.tooltip_text, "non legge le immagini")
	box.set_vision(TutorProviders.VISION_UNKNOWN, "modello-a-mano")
	assert_false(box.attach_button.disabled, "a hand-written model may read images")
	assert_eq(box.attach_button.tooltip_text, TutorAskBox.ATTACH_TOOLTIP)
	box.set_vision(TutorProviders.VISION_YES, "claude-opus-5-5")
	assert_false(box.attach_button.disabled)


# --- Registrazione ---


func test_recording_shows_seconds_and_a_stop_button():
	box.set_recording("editor", 1.5)
	assert_true(box.recording_row.visible)
	assert_eq(box.recording_label.text, "Registrazione: 1,5 s")
	assert_true(box.attach_button.disabled)
	assert_true(box.send_button.disabled)
	box.stop_button.pressed.emit()
	assert_signal_emit_count(box, "stop_requested", 1)
	box.set_recording("", 0.0)
	assert_false(box.recording_row.visible)
	assert_false(box.attach_button.disabled)
	assert_false(box.send_button.disabled)


# --- Risposta ---


func test_answer_in_its_own_card_then_closed():
	box.field.text = "Cos'è?"
	box.add_attachment(_att())
	box.send_button.pressed.emit()
	box.show_answer(_answer())
	assert_true(box.answer_card.visible)
	assert_eq(box.answer_title.text, "Il nodo Sprite2D")
	assert_eq(box.answer_label.text, TutorText.to_bbcode("Mostra un'immagine.\n- Uno.\n- Due.", box.links()))
	assert_true(box.try_box.visible)
	assert_eq(box.try_label.text, TutorText.lead("Prova:", "Prova [b]questo[/b].", box.links()))
	assert_false(box.try_label.text.contains("[b]questo"), "model brackets are made harmless")
	assert_eq(box.field.text, "", "the question is done")
	assert_eq(box.attachments.count(), 0, "attachments are emptied after the answer")
	assert_eq(box.thumbs.get_child_count(), 0)
	box.close_button.pressed.emit()
	assert_false(box.answer_card.visible)


func test_answer_stays_until_another_question():
	box.show_answer(_answer())
	dock.show_outline(null)
	dock.set_busy(true)
	assert_true(box.answer_card.visible, "tutorial changes leave it")
	box.field.text = "Altra domanda"
	box.send_button.pressed.emit()
	assert_false(box.answer_card.visible, "a new question replaces it")


func test_errors_keep_the_question_and_the_attachments():
	box.field.text = "Cos'è?"
	box.add_attachment(_att())
	box.show_error("La API key non è valida o non ha i permessi.")
	assert_true(box.status_label.visible)
	assert_eq(box.status_label.text, "La API key non è valida o non ha i permessi.")
	assert_eq(box.field.text, "Cos'è?")
	assert_eq(box.attachments.count(), 1)
	box.set_busy(true)
	assert_false(box.status_label.visible, "a new attempt clears the error")


# --- Icone ---


func test_icon_buttons_with_italian_tooltips():
	TutorStyle.icon_theme = _fake_theme(USED)
	var d := TutorAskWindow.new()
	add_child_autofree(d)
	var b := d.ask_box
	b.add_attachment(_att())
	for pair in [[b.attach_button, TutorAskBox.ATTACH_TOOLTIP], [b.stop_button, "Ferma la registrazione"],
			[b.close_button, "Chiudi la risposta"], [b.remove_button(0), "Togli l'allegato"]]:
		var btn: Button = pair[0]
		assert_eq(btn.text, "", pair[1])
		assert_not_null(btn.icon, pair[1])
		assert_eq(btn.tooltip_text, pair[1])
	assert_eq(b.send_button.text, "Chiedi", "no editor icon says «send»: text stays")
	var popup := b.attach_button.get_popup()
	for i in popup.item_count:
		assert_not_null(popup.get_item_icon(i), popup.get_item_text(i))


func test_without_icons_nothing_is_empty():
	box.add_attachment(_att())
	for btn in [box.attach_button, box.stop_button, box.close_button, box.remove_button(0), box.send_button]:
		assert_ne(btn.text, "")


# --- Domanda in volo, modello senza vista, gioco non catturabile ---


func test_attach_and_remove_are_off_while_the_question_is_in_flight():
	box.add_attachment(_att())
	box.set_busy(true)
	assert_true(box.attach_button.disabled)
	assert_true(box.remove_button(0).disabled)
	box.set_busy(false)
	assert_false(box.attach_button.disabled)
	assert_false(box.remove_button(0).disabled)


func test_the_answer_empties_only_the_attachments_that_were_sent():
	var sent := _att("editor_shot")
	box.add_attachment(sent)
	box.send_button.pressed.emit()
	box.set_busy(true)
	var late := _att("file")  # una cattura partita prima dell'invio che arriva dopo
	box.add_attachment(late)
	box.set_busy(false)
	box.show_answer(_answer())
	assert_eq(box.attachments.items(), [late])


func test_no_vision_with_attachments_does_not_send():
	box.add_attachment(_att())
	box.set_vision(TutorProviders.VISION_NO, "glm-5.3")
	box.field.text = "Cosa vedi?"
	box.send_button.pressed.emit()
	assert_signal_not_emitted(box, "ask_requested")
	assert_eq(box.status_label.text, TutorAskBox.NO_VISION_SEND % "glm-5.3")
	assert_string_contains(box.status_label.text, "togli gli allegati")
	box.remove_button(0).pressed.emit()
	box.send_button.pressed.emit()
	assert_signal_emit_count(box, "ask_requested", 1, "without attachments it goes")


func test_game_capture_unavailable_is_said_in_the_menu():
	box.set_game_unavailable(TutorProbeSetup.MSG_TAKEN)
	box.set_game_ready(true)
	var popup := box.attach_button.get_popup()
	for kind in ["game_shot", "game_video"]:
		assert_true(popup.is_item_disabled(_menu_index(kind)), kind)
		assert_eq(popup.get_item_tooltip(_menu_index(kind)), TutorProbeSetup.MSG_TAKEN)


# --- Riferimenti cliccabili ---


func _linked() -> Dictionary:
	return {"title": "Il pannello [[scene_dock|Scene]]", "summary": "Premi [[scene_dock.add_node_button|il pulsante +]].",
		"points": ["Poi cerca il tipo in [[create_dialog.search|Search]].", "Un [[inventato|nome a caso]] resta testo."],
		"try_it": ""}


func test_answer_references_are_links_with_the_accent_colour() -> void:
	box.show_answer(_linked())
	var t := box.answer_label.text
	assert_string_contains(t, "[url=scene_dock.add_node_button]")
	assert_string_contains(t, "[url=create_dialog.search]")
	assert_string_contains(t, "[color=#%s]" % (dock.palette.accent as Color).to_html(false))
	assert_false(t.contains("inventato"), "unknown ids lose the marker")
	assert_string_contains(box.answer_label.get_parsed_text(), "Un nome a caso resta testo.")
	assert_eq(box.answer_title.text, "Il pannello Scene", "the title shows the visible text only")
	assert_false(box.try_box.visible, "nothing to try")
	assert_false(box.answer_label.hint_underlined, "one underline, not two")


func test_clicking_a_reference_asks_to_show_it() -> void:
	box.show_answer(_linked())
	box.answer_label.meta_clicked.emit("scene_dock.add_node_button")
	assert_signal_emitted_with_parameters(box, "link_clicked", ["scene_dock.add_node_button"])
	for bad in ["https://example.com", "scene_tree.node", "inventato", 3]:
		box.answer_label.meta_clicked.emit(bad)
	assert_signal_emit_count(box, "link_clicked", 1, "only catalog ids without argument")


func test_a_cached_answer_has_the_same_links() -> void:
	box.show_answer(_linked())
	var fresh := box.answer_label.text
	var cached: Dictionary = JSON.parse_string(JSON.stringify(_linked()))
	box.close_answer()
	box.show_answer(cached)
	assert_eq(box.answer_label.text, fresh)


func test_a_reference_that_cannot_be_shown_says_so_in_the_card() -> void:
	box.show_answer(_linked())
	assert_false(box.link_note.visible)
	box.show_link_note(TutorHighlights.LINK_NOT_VISIBLE)
	assert_true(box.link_note.is_visible_in_tree())
	assert_eq(box.link_note.text, TutorHighlights.LINK_NOT_VISIBLE)
	box.show_link_note("")
	assert_false(box.link_note.visible)
	box.show_link_note("x")
	box.show_answer(_answer())
	assert_false(box.link_note.visible, "a new answer starts clean")
	box.show_link_note("x")
	box.close_answer()
	assert_false(box.link_note.visible)


func test_theme_change_redraws_the_links_in_the_new_accent() -> void:
	box.show_answer(_linked())
	var p := TutorStyle.palette()
	p.accent = Color(0.9, 0.1, 0.1)
	box.apply_style(p)
	assert_string_contains(box.answer_label.text, "[color=#%s]" % p.accent.to_html(false))


# --- Stessa grafica della scheda del passo ---


func _panel(c: Control) -> StyleBoxFlat:
	return c.get_theme_stylebox("panel") as StyleBoxFlat


func test_answer_card_looks_like_the_step_card() -> void:
	box.show_answer(_answer())
	var a := _panel(box.answer_card)
	var s := _panel(dock.card)
	assert_eq(a.bg_color, s.bg_color)
	assert_eq(a.border_color, s.border_color)
	assert_eq(a.border_width_left, s.border_width_left)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		assert_eq(a.get_content_margin(side), s.get_content_margin(side))
	assert_eq(a.get_corner_radius(CORNER_TOP_LEFT), s.get_corner_radius(CORNER_TOP_LEFT))
	assert_eq(box.answer_col.get_theme_constant("separation"), dock.card.get_child(0).get_theme_constant("separation"))
	for pair in [[box.answer_title, dock.card.title], [box.answer_caption, dock.card.caption]]:
		assert_eq(pair[0].get_theme_font_size("font_size"), pair[1].get_theme_font_size("font_size"))
		assert_eq(pair[0].get_theme_color("font_color"), pair[1].get_theme_color("font_color"))
		assert_eq(pair[0].get_theme_font("font"), pair[1].get_theme_font("font"))
	assert_eq(box.answer_label.get_theme_font_size("normal_font_size"),
		dock.card.explanation.get_theme_font_size("normal_font_size"))
	assert_eq(box.answer_label.get_theme_constant("line_separation"),
		dock.card.explanation.get_theme_constant("line_separation"))
	var t := _panel(box.try_box)
	var h := _panel(dock.card.hint_box)
	assert_eq(t.bg_color, h.bg_color)
	assert_eq(t.border_color, h.border_color)
	assert_eq(t.get_content_margin(SIDE_LEFT), h.get_content_margin(SIDE_LEFT))
	assert_eq(box.answer_caption.text, TutorAskBox.ANSWER_CAPTION)


func test_closing_or_replacing_the_answer_drops_its_highlight() -> void:
	box.show_answer(_linked())
	assert_signal_emit_count(box, "links_dropped", 1, "a new answer replaces the old links")
	box.close_button.pressed.emit()
	assert_signal_emit_count(box, "links_dropped", 2)
	box.field.text = "Altra domanda"
	box.send_button.pressed.emit()
	assert_signal_emit_count(box, "links_dropped", 3)
