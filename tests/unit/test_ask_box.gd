extends GutTest
## «Chiedi al tutor» (nella sua finestra, TutorAskWindow): campo, invio, allegati
## (miniature, X, n/5), menu «allega», registrazione, risposta in una scheda propria,
## errori. Il pannello del tutorial c'è accanto: la domanda non dipende da lui.

const USED := ["Image", "MainMovieWrite", "PlayScene", "Load", "Stop", "Close", "Help", "Tools", "Reload",
	"GuiVisibilityHidden", "GuiVisibilityVisible", "Edit", "NextFrame", "Add", "RegionEdit"]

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
	assert_eq(box.message_count(), 0, "no answer yet")
	assert_false(box.recording_row.visible)
	assert_false(box.wait_row.visible)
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
	assert_signal_emitted_with_parameters(box, "ask_requested", ["  Perché il personaggio cade?  ", [], "medium"])


func test_enter_in_the_field_sends():
	box.field.text = "Cos'è?"
	_enter()
	assert_signal_emit_count(box, "ask_requested", 1)


func test_nothing_to_send_sends_nothing():
	box.field.text = "   "
	box.send_button.pressed.emit()
	assert_signal_not_emitted(box, "ask_requested")


func test_attachments_alone_can_be_sent():
	var a := _att()
	box.add_attachment(a)
	box.send_button.pressed.emit()
	assert_signal_emitted_with_parameters(box, "ask_requested", ["", [a], "medium"])


func test_waiting_for_the_answer():
	box.set_busy(true)
	assert_true(box.send_button.disabled)
	assert_true(box.wait_row.visible)
	assert_eq(box.busy_label.text, "Il tutor sta pensando… 0 s")
	box.field.text = "Cos'è?"
	_enter()
	assert_signal_not_emitted(box, "ask_requested")
	box.set_busy(false)
	assert_false(box.send_button.disabled)
	assert_false(box.wait_row.visible)


# --- Riga di scrittura: un'unica cornice ---


func test_the_field_and_its_buttons_share_one_frame() -> void:
	var frame := box.frame
	assert_true(frame.is_ancestor_of(box.field))
	assert_true(frame.is_ancestor_of(box.attach_button))
	assert_true(frame.is_ancestor_of(box.send_button))
	for state in ["normal", "focus", "read_only"]:
		assert_true(box.field.get_theme_stylebox(state) is StyleBoxEmpty, "no second box: %s" % state)
	var s := frame.get_theme_stylebox("panel") as StyleBoxFlat
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		assert_gt(s.get_border_width(side), 0)


func test_attach_and_send_have_the_same_height_and_centre() -> void:
	for with_icons in [false, true]:
		TutorStyle.icon_theme = _fake_theme(USED) if with_icons else null
		box.apply_style(box._p)
		await wait_process_frames(3)
		var a := box.attach_button.get_global_rect()
		var s := box.send_button.get_global_rect()
		var f := box.field.get_global_rect()
		assert_almost_eq(a.size.y, s.size.y, 0.5, "same height")
		assert_almost_eq(a.get_center().y, s.get_center().y, 0.5, "same centre")
		assert_gte(a.position.y, f.end.y, "below the field")
		assert_lt(a.end.x, s.position.x, "attach on the left")
		assert_almost_eq(s.end.x, f.end.x, 1.0, "send on the right edge")


func test_the_frame_takes_the_accent_border_with_the_focus() -> void:
	box.field.grab_focus()
	assert_eq((box.frame.get_theme_stylebox("panel") as StyleBoxFlat).border_color, box._p.accent)
	box.send_button.grab_focus()
	assert_ne((box.frame.get_theme_stylebox("panel") as StyleBoxFlat).border_color, box._p.accent)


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


func test_the_thumbnail_of_a_part_says_so() -> void:
	var img := Image.create(40, 20, false, Image.FORMAT_RGBA8)
	box.add_attachment(TutorAttachments.make_part("editor_shot", img, Rect2i(0, 0, 20, 10)))
	assert_eq(box.thumbs.get_child(0).tooltip_text, "Parte dell'editor")


func test_menu_lists_the_sources_and_emits_the_kind():
	var popup := box.attach_button.get_popup()
	assert_eq(popup.item_count, 7)
	for kind in ["editor_shot", "editor_part", "editor_video", "game_shot", "game_part", "game_video", "file"]:
		assert_ne(_menu_index(kind), -1, kind)
	popup.id_pressed.emit(popup.get_item_id(_menu_index("file")))
	assert_signal_emitted_with_parameters(box, "attach_requested", ["file"])


func test_game_sources_only_while_the_game_runs():
	var popup := box.attach_button.get_popup()
	for kind in ["game_shot", "game_part", "game_video"]:
		assert_true(popup.is_item_disabled(_menu_index(kind)), kind)
		assert_eq(popup.get_item_tooltip(_menu_index(kind)), TutorAskBox.GAME_OFF)
	assert_false(popup.is_item_disabled(_menu_index("editor_shot")))
	box.set_game_ready(true)
	for kind in ["game_shot", "game_part", "game_video"]:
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


# --- Risposta e conversazione ---


func _enter(shift := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_ENTER
	ev.pressed = true
	ev.shift_pressed = shift
	box.field.gui_input.emit(ev)


func _chat(n: int, attachments := []) -> TutorChat:
	var c := TutorChat.create(1)
	for i in n:
		c.add_exchange("Domanda %d" % i, attachments if i == 0 else [], _linked() if i == 0 else _answer(), 1)
	return c


func test_the_question_shows_up_at_once_with_the_tutor_thinking_below():
	box.field.text = "Cos'è?"
	box.add_attachment(_att())
	box.send_button.pressed.emit()
	assert_eq(box.message_count(), 1)
	var bubble: TutorAskBox.UserBubble = box.messages.get_child(0)
	assert_eq(bubble.text_label.text, "Cos'è?")
	assert_eq(bubble.thumbs.get_child_count(), 1)
	assert_eq(box.field.text, "", "the field is free at once")
	assert_eq(box.attachments.count(), 0)
	assert_eq(box.thumbs.get_child_count(), 0)
	box.set_busy(true)
	assert_true(box.wait_row.visible)
	assert_true(box.conversation.is_ancestor_of(box.busy_label), "under the question, in the conversation")


func test_a_failed_turn_gives_the_question_back_to_the_field():
	box.field.text = "Cos'è?"
	var a := _att()
	box.add_attachment(a)
	box.send_button.pressed.emit()
	box.set_busy(true)
	box.field.text = "intanto scrivo"
	box.set_busy(false)
	box.fail_question("La API key non è valida o non ha i permessi.")
	assert_eq(box.message_count(), 0, "only complete turns stay in the conversation")
	assert_eq(box.field.text, "Cos'è?\nintanto scrivo", "nothing typed is lost")
	assert_eq(box.attachments.items(), [a])
	assert_eq(box.status_label.text, "La API key non è valida o non ha i permessi.")
	assert_true(box.status_label.visible)
	box.fail_question("di nuovo")
	assert_eq(box.field.text, "Cos'è?\nintanto scrivo", "nothing in flight: only the error")


func test_the_answer_joins_the_conversation_under_the_question():
	box.field.text = "Cos'è?"
	var a := _att()
	box.add_attachment(a)
	box.send_button.pressed.emit()
	box.show_answer(_answer())
	assert_eq(box.message_count(), 2)
	var card := box.last_card()
	assert_not_null(card)
	assert_true(card.visible)
	assert_eq(card.title.text, "Il nodo Sprite2D")
	assert_eq(card.body.text, TutorText.to_bbcode("Mostra un'immagine.\n- Uno.\n- Due.", box.links()))
	assert_true(card.try_box.visible)
	assert_eq(card.try_label.text, TutorText.lead("Prova:", "Prova [b]questo[/b].", box.links()))
	assert_false(card.try_label.text.contains("[b]questo"), "model brackets are made harmless")
	var bubble := box.messages.get_child(0)
	assert_true(bubble is TutorAskBox.UserBubble)
	assert_eq(bubble.text_label.text, "Cos'è?")
	assert_eq(bubble.thumbs.get_child_count(), 1, "the thumbnail of what was sent")
	assert_eq(box.field.text, "", "the question is done")
	assert_eq(box.attachments.count(), 0, "attachments are emptied after the answer")
	assert_eq(box.thumbs.get_child_count(), 0)


func test_a_new_question_keeps_the_earlier_answers():
	box.field.text = "Prima"
	box.send_button.pressed.emit()
	box.show_answer(_answer())
	box.field.text = "Seconda"
	box.send_button.pressed.emit()
	box.show_answer(_linked())
	assert_eq(box.message_count(), 4)
	assert_eq(box.cards().size(), 2)
	assert_true(box.cards()[0].visible, "the conversation stays readable")


func test_text_typed_while_waiting_is_not_lost():
	box.field.text = "Prima"
	box.send_button.pressed.emit()
	assert_eq(box.field.text, "")
	box.field.text = "Sto già scrivendo la prossima"
	box.show_answer(_answer())
	assert_eq(box.field.text, "Sto già scrivendo la prossima")


func test_enter_sends_and_shift_enter_goes_to_a_new_line():
	box.field.text = "Cos'è?"
	_enter(true)
	assert_signal_not_emitted(box, "ask_requested")
	_enter()
	assert_signal_emit_count(box, "ask_requested", 1)


func test_the_field_is_capped_like_before():
	box.field.text = "a".repeat(TutorPrompts.QUESTION_MAX + 20)
	box.field.text_changed.emit()
	assert_eq(box.field.text.length(), TutorPrompts.QUESTION_MAX)


func test_errors_keep_the_question_and_the_attachments():
	box.field.text = "Cos'è?"
	box.add_attachment(_att())
	box.show_error("La API key non è valida o non ha i permessi.")  # per esempio una cattura
	assert_true(box.status_label.visible)
	assert_eq(box.status_label.text, "La API key non è valida o non ha i permessi.")
	assert_eq(box.field.text, "Cos'è?")
	assert_eq(box.attachments.count(), 1)
	box.set_busy(true)
	assert_false(box.status_label.visible, "a new attempt clears the error")


func test_an_empty_chat_says_what_to_do():
	assert_eq(box.message_count(), 0)
	assert_true(box.empty_label.visible)
	assert_eq(box.empty_label.text, TutorAskBox.EMPTY)
	box.show_answer(_answer())
	assert_false(box.empty_label.visible)
	box.show_chat(TutorChat.create(1))
	assert_true(box.empty_label.visible, "a new chat is empty again")
	assert_eq(box.message_count(), 0)


func test_a_reloaded_chat_shows_every_message_and_its_links_work():
	var saved := TutorChat.from_dict(_chat(3).to_dict())
	box.show_chat(saved)
	assert_eq(box.message_count(), 6)
	var first := box.cards()[0]
	assert_string_contains(first.body.text, "[url=scene_dock.add_node_button]")
	first.body.meta_clicked.emit("scene_dock.add_node_button")
	assert_signal_emitted_with_parameters(box, "link_clicked", ["scene_dock.add_node_button"])
	first.body.meta_clicked.emit("inventato")
	assert_signal_emit_count(box, "link_clicked", 1, "only catalog ids without argument")


func test_a_reloaded_question_says_which_attachments_it_had():
	var saved := TutorChat.from_dict(_chat(1, [_att(), _att("file")]).to_dict())
	box.show_chat(saved)
	var bubble: TutorAskBox.UserBubble = box.messages.get_child(0)
	assert_eq(bubble.thumbs.get_child_count(), 0, "no images on disk")
	assert_true(bubble.attachments_label.visible)
	assert_eq(bubble.attachments_label.text, TutorAskBox.ATTACHED % "1 screenshot dell'editor, 1 immagine dal disco")


func test_a_compacted_chat_has_a_divider_and_stays_readable():
	var c := _chat(5)
	c.apply_summary("riassunto", 4)
	box.show_chat(c)
	assert_eq(box.message_count(), 10, "everything is still on screen")
	var divider := box.messages.get_child(4)
	assert_true(divider.has_meta("divider"))
	assert_eq(divider.get_meta("divider_label").text, TutorAskBox.COMPACTED_LINE)
	assert_eq(TutorAskBox.COMPACTED_LINE, "Conversazione compattata fin qui")


func test_showing_another_chat_drops_the_highlight():
	box.show_answer(_linked())
	box.show_chat(_chat(1))
	assert_signal_emit_count(box, "links_dropped", 2)
	box.show_chat(_chat(1), false)
	assert_signal_emit_count(box, "links_dropped", 2, "a re-render after a compaction keeps it")


func _frames(n := 6) -> void:
	for i in n:
		await get_tree().process_frame


func test_the_view_follows_the_newest_message():
	box.show_chat(_chat(12))
	await _frames()
	var bar := box.conversation.get_v_scroll_bar()
	assert_gt(bar.max_value, bar.page, "the conversation is longer than the window")
	assert_almost_eq(float(box.conversation.scroll_vertical), bar.max_value - bar.page, 2.0)


func test_reading_an_old_answer_the_view_stays_put():
	box.show_chat(_chat(12))
	await _frames()
	box.conversation.scroll_vertical = 0
	await _frames()
	var first := box.cards()[0]
	first.body.meta_clicked.emit("scene_dock")
	box.show_link_note(TutorHighlights.LINK_NOT_VISIBLE)  # la scheda si allunga
	await _frames()
	assert_eq(box.conversation.scroll_vertical, 0, "no jump to the bottom")
	box.field.text = "Nuova"
	box.send_button.pressed.emit()
	box.show_answer(_answer())
	await _frames()
	var bar := box.conversation.get_v_scroll_bar()
	assert_almost_eq(float(box.conversation.scroll_vertical), bar.max_value - bar.page, 2.0, "a new message: down")


func test_compacting_says_so_while_waiting():
	box.set_compacting(true)
	box.set_busy(true)
	assert_eq(box.busy_label.text, TutorAskBox.COMPACTING + " 0 s")
	box.set_compacting(false)
	box.set_busy(true)
	assert_eq(box.busy_label.text, TutorAskBox.BUSY + " 0 s")


func test_a_notice_is_shown_until_the_next_question():
	box.show_notice(TutorQuestion.COMPACT_FAILED)
	assert_true(box.notice_label.visible)
	assert_eq(box.notice_label.text, TutorQuestion.COMPACT_FAILED)
	box.field.text = "Altra"
	box.send_button.pressed.emit()
	assert_false(box.notice_label.visible)


# --- Icone ---


func test_icon_buttons_with_italian_tooltips():
	TutorStyle.icon_theme = _fake_theme(USED)
	var d := TutorAskWindow.new()
	add_child_autofree(d)
	var b := d.ask_box
	b.add_attachment(_att())
	for pair in [[b.attach_button, TutorAskBox.ATTACH_TOOLTIP], [b.stop_button, "Ferma la registrazione"],
			[b.remove_button(0), "Togli l'allegato"]]:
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
	for btn in [box.attach_button, box.stop_button, box.remove_button(0), box.send_button]:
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
	for kind in ["game_shot", "game_part", "game_video"]:
		assert_true(popup.is_item_disabled(_menu_index(kind)), kind)
		assert_eq(popup.get_item_tooltip(_menu_index(kind)), TutorProbeSetup.MSG_TAKEN)


# --- Riferimenti cliccabili ---


func _linked() -> Dictionary:
	return {"title": "Il pannello [[scene_dock|Scene]]", "summary": "Premi [[scene_dock.add_node_button|il pulsante +]].",
		"points": ["Poi cerca il tipo in [[create_dialog.search|Search]].", "Un [[inventato|nome a caso]] resta testo."],
		"try_it": ""}


func test_answer_references_are_links_with_the_accent_colour() -> void:
	box.show_answer(_linked())
	var card := box.last_card()
	var t := card.body.text
	assert_string_contains(t, "[url=scene_dock.add_node_button]")
	assert_string_contains(t, "[url=create_dialog.search]")
	assert_string_contains(t, "[color=#%s]" % (dock.palette.accent as Color).to_html(false))
	assert_false(t.contains("inventato"), "unknown ids lose the marker")
	assert_string_contains(card.body.get_parsed_text(), "Un nome a caso resta testo.")
	assert_eq(card.title.text, "Il pannello Scene", "the title shows the visible text only")
	assert_false(card.try_box.visible, "nothing to try")
	assert_false(card.body.hint_underlined, "one underline, not two")


func test_clicking_a_reference_asks_to_show_it() -> void:
	box.show_answer(_linked())
	box.last_card().body.meta_clicked.emit("scene_dock.add_node_button")
	assert_signal_emitted_with_parameters(box, "link_clicked", ["scene_dock.add_node_button"])
	for bad in ["https://example.com", "scene_tree.node", "inventato", 3]:
		box.last_card().body.meta_clicked.emit(bad)
	assert_signal_emit_count(box, "link_clicked", 1, "only catalog ids without argument")


func test_a_cached_answer_has_the_same_links() -> void:
	box.show_answer(_linked())
	var fresh := box.last_card().body.text
	var cached: Dictionary = JSON.parse_string(JSON.stringify(_linked()))
	box.show_answer(cached)
	assert_eq(box.last_card().body.text, fresh)


func test_a_reference_that_cannot_be_shown_says_so_in_its_card() -> void:
	box.show_answer(_linked())
	box.show_answer(_answer())
	var first := box.cards()[0]
	var last := box.last_card()
	assert_false(first.link_note.visible)
	first.body.meta_clicked.emit("scene_dock")
	box.show_link_note(TutorHighlights.LINK_NOT_VISIBLE)
	assert_true(first.link_note.is_visible_in_tree(), "under the answer that was clicked")
	assert_eq(first.link_note.text, TutorHighlights.LINK_NOT_VISIBLE)
	assert_false(last.link_note.visible)
	box.show_link_note("")
	assert_false(first.link_note.visible)
	box.show_link_note("x")
	box.show_answer(_answer())
	assert_false(first.link_note.visible, "a new answer starts clean")
	assert_false(box.last_card().link_note.visible)


func test_theme_change_redraws_the_links_in_the_new_accent() -> void:
	box.show_answer(_linked())
	var p := TutorStyle.palette()
	p.accent = Color(0.9, 0.1, 0.1)
	box.apply_style(p)
	assert_string_contains(box.last_card().body.text, "[color=#%s]" % p.accent.to_html(false))


# --- Stessa grafica della scheda del passo, un solo sfondo per blocco ---


func _panel(c: Control) -> StyleBoxFlat:
	return c.get_theme_stylebox("panel") as StyleBoxFlat


func test_answer_card_looks_like_the_step_card() -> void:
	box.show_answer(_answer())
	var card := box.last_card()
	var a := _panel(card)
	var s := _panel(dock.card)
	assert_eq(a.bg_color, s.bg_color)
	assert_eq(a.border_color, s.border_color)
	assert_eq(a.border_width_left, s.border_width_left)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		assert_eq(a.get_content_margin(side), s.get_content_margin(side))
	assert_eq(a.get_corner_radius(CORNER_TOP_LEFT), s.get_corner_radius(CORNER_TOP_LEFT))
	assert_eq(card.col.get_theme_constant("separation"), dock.card.get_child(0).get_theme_constant("separation"))
	for pair in [[card.title, dock.card.title], [card.caption, dock.card.caption]]:
		assert_eq(pair[0].get_theme_font_size("font_size"), pair[1].get_theme_font_size("font_size"))
		assert_eq(pair[0].get_theme_color("font_color"), pair[1].get_theme_color("font_color"))
		assert_eq(pair[0].get_theme_font("font"), pair[1].get_theme_font("font"))
	assert_eq(card.body.get_theme_font_size("normal_font_size"),
		dock.card.explanation.get_theme_font_size("normal_font_size"))
	assert_eq(card.body.get_theme_constant("line_separation"),
		dock.card.explanation.get_theme_constant("line_separation"))
	var t := _panel(card.try_box)
	var h := _panel(dock.card.hint_box)
	assert_eq(t.bg_color, h.bg_color)
	assert_eq(t.border_color, h.border_color)
	assert_eq(t.get_content_margin(SIDE_LEFT), h.get_content_margin(SIDE_LEFT))
	assert_eq(card.caption.text, TutorAnswerCard.CAPTION)
	assert_eq(TutorAnswerCard.CAPTION, "RISPOSTA DEL TUTOR")


## Il tema dell'editor dà ai RichTextLabel uno sfondo proprio: dentro una scheda o un
## riquadro diventerebbe un secondo riquadro. I testi non ne hanno nessuno.
func _no_background(r: RichTextLabel, what: String) -> void:
	for state in ["normal", "focus"]:
		assert_true(r.has_theme_stylebox_override(state), "%s %s" % [what, state])
		assert_true(r.get_theme_stylebox(state) is StyleBoxEmpty, "%s %s" % [what, state])


func test_try_it_is_a_single_box_and_the_body_has_no_box_of_its_own() -> void:
	box.show_answer(_answer())
	var card := box.last_card()
	_no_background(card.try_label, "Prova")
	_no_background(card.body, "body")
	var tip := card.try_box.get_theme_stylebox("panel") as StyleBoxFlat
	assert_eq(tip.bg_color.a, 0.0, "no box inside the card")
	assert_eq(tip.border_width_left, 0, "no second accent bar")
	assert_gt(tip.border_width_top, 0, "only a thin line above")


func test_the_step_card_texts_have_no_box_of_their_own_either() -> void:
	for r in [dock.card.explanation, dock.card.hint_label, dock.card.feedback_label]:
		_no_background(r, str(r.name))


func test_a_new_answer_a_new_question_or_another_chat_drop_the_highlight() -> void:
	box.show_answer(_linked())
	assert_signal_emit_count(box, "links_dropped", 1, "a new answer replaces the old links")
	box.field.text = "Altra domanda"
	box.send_button.pressed.emit()
	assert_signal_emit_count(box, "links_dropped", 2)
	box.show_chat(TutorChat.create(1))
	assert_signal_emit_count(box, "links_dropped", 3)


# --- Effort e annullamento ---


func test_ask_carries_the_chosen_effort():
	box.effort_picker.select(2)
	box.effort_picker.item_selected.emit(2)
	box.field.text = "Perché?"
	box.send_button.pressed.emit()
	assert_signal_emitted_with_parameters(box, "ask_requested", ["Perché?", [], "high"])
	box.effort_picker.select(1)
	box.effort_picker.item_selected.emit(1)


func test_cancel_button_while_waiting_asks_to_cancel():
	box.set_busy(true)
	assert_true(box.wait_row.cancel_button.is_visible_in_tree())
	box.wait_row.cancel_button.pressed.emit()
	assert_signal_emitted(box, "cancel_requested")


func test_waiting_counter_advances_and_compacting_keeps_it():
	box.set_busy(true)
	box.wait_row._tick()
	box.wait_row._tick()
	assert_eq(box.busy_label.text, "Il tutor sta pensando… 2 s")
	box.set_compacting(true)
	assert_eq(box.busy_label.text, TutorAskBox.COMPACTING + " 2 s")
