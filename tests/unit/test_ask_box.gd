extends GutTest
## «Chiedi al tutor» nel pannello: campo, invio, allegati (miniature, X, n/5),
## menu «allega», registrazione, risposta in una scheda propria, errori.

const USED := ["Image", "MainMovieWrite", "PlayScene", "Load", "Stop", "Close", "Help", "Tools", "Reload",
	"GuiVisibilityHidden", "GuiVisibilityVisible", "Edit", "NextFrame", "Add"]

var dock: TutorDock
var box: TutorAskBox


func before_each() -> void:
	dock = TutorDock.new()
	add_child_autofree(dock)
	box = dock.ask_box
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
	assert_eq(box.answer_label.text, TutorText.explain(_answer()))
	assert_false(box.answer_label.text.contains("[b]questo"), "model brackets are made harmless")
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
	var d := TutorDock.new()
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
