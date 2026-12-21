extends GutTest
## Ciò che è a schermo, in inglese: ogni vista piena di contenuti non mostra italiano, e una
## vista costruita in una lingua e passata all'altra è identica a una nata in quella.

const ICONS := ["Help", "GuiVisibilityHidden", "GuiVisibilityVisible", "Tools", "Reload", "Edit", "NextFrame",
	"ImportCheck", "Add", "Info", "Close", "GuiTreeArrowRight", "GuiTreeArrowDown", "CollapseTree", "ExpandTree", "Stop",
	"New", "History", "Remove", "Play", "Pause", "Back", "Forward", "Save", "Image", "RegionEdit", "MainMovieWrite", "Load"]
const PROPERTIES := ["text", "tooltip_text", "placeholder_text", "title", "dialog_text", "accessibility_name",
	"ok_button_text", "cancel_button_text"]


class FakeCatalog:
	var exact := {}

	func identify_exact(c: Control) -> String:
		return exact.get(c, "")

	func identify(c: Control) -> String:
		return exact.get(c, "")


func after_each() -> void:
	TutorLang.use("it")
	TutorStyle.icon_theme = null


func _icons() -> Theme:
	var t := Theme.new()
	for n in ICONS:
		t.set_icon(n, "EditorIcons", ImageTexture.create_from_image(Image.create(16, 16, false, Image.FORMAT_RGBA8)))
	return t


## Tutti i testi di `node` e dei suoi figli, anche nascosti: percorso e proprietà -> testo.
func _texts(node: Node, at := "", out := {}) -> Dictionary:
	for p in PROPERTIES:
		if p in node and node.get(p) is String and node.get(p) != "":
			out["%s:%s" % [at, p]] = node.get(p)
	var popup: PopupMenu = node as PopupMenu
	if popup != null:
		for i in popup.item_count:
			out["%s:item%d" % [at, i]] = popup.get_item_text(i) + "|" + popup.get_item_tooltip(i)
	var children := node.get_children(true)
	for i in children.size():
		_texts(children[i], "%s/%d" % [at, i], out)
	return out


## I testi che sono ancora italiani: una chiave della tabella, anche già composta, o lettere italiane.
func _italian(texts: Dictionary) -> Array:
	var out: Array = []
	var accents := RegEx.create_from_string("[àèéìòù«»]")
	var keys: Array = []
	for key in TutorLangEn.TABLE:
		if TutorLangEn.TABLE[key] == key:
			continue
		var pattern := ""
		for part in RegEx.create_from_string("%[sd]").sub(key, "\u0001", true).split("\u0001"):
			pattern += (".*" if pattern != "" else "") + RegEx.create_from_string("([\\\\.^$|?*+()\\[\\]{}])").sub(part, "\\$1", true)
		# Un modello quasi tutto segnaposto riconoscerebbe qualunque testo.
		if key.replace("%s", "").replace("%d", "").length() > 5 or not key.contains("%"):
			keys.append(RegEx.create_from_string("(?s)^(?:%s)$" % pattern))
	for at in texts:
		for line in str(texts[at]).split("|"):
			if accents.search(line) != null or keys.any(func(r: RegEx) -> bool: return r.search(line) != null):
				out.append("%s = %s" % [at, texts[at]])
	return out


# --- Le viste, piene ---


func _state() -> TutorialState:
	var steps: Array = []
	for i in 5:
		steps.append({"id": "s%d" % i, "title": "Title %d" % i, "learn": "topic %d" % i})
	var st := TutorialState.from_outline("A character", {"title": "2D character", "steps": steps})
	for i in 4:
		st.steps[i].status = ["done", "done_differently", "skipped", "seen"][i]
		st.steps[i].detail = {"kind": "action", "explanation": "Old one.", "highlights": []}
	st.steps[0].detail = _code_detail()
	st.steps[4].detail = _code_detail()
	st.current = 4
	return st


func _code_detail() -> Dictionary:
	return {"kind": "code", "explanation": "A body moves.", "instructions": ["Open it.", "Write it."],
		"highlights": [{"target": "x", "arg": "", "text": "The dock"}], "check": {"type": "ai_code"},
		"code": {"script_path": "res://p.gd", "goal": "move", "concepts": ["velocity"]}}


func _answer(title: String) -> Dictionary:
	return {"title": title, "summary": "It is [[scene_dock|a dock]].", "points": ["One.", "Two."], "try_it": "Press it."}


func _in_tabs(dock: TutorDock) -> Node:
	var tabs := TabContainer.new()
	add_child_autofree(tabs)
	tabs.add_child(dock)
	return tabs


func _dock_empty() -> Node:
	var dock := TutorDock.new()
	var tabs := _in_tabs(dock)
	dock.show_warnings(false, false)
	dock.show_notice(TutorLang.t(TutorFlow.MSG_BUSY))
	dock.show_error(TutorLang.message(ClaudeClient.ERR_REJECTED, ["bad model"]))
	return tabs


func _dock_step() -> Node:
	var dock := TutorDock.new()
	var tabs := _in_tabs(dock)
	var st := _state()
	dock.show_outline(st)
	dock.show_step(st.current_step())
	dock.show_hint(2, "Use velocity.")
	dock.show_solution({"files": [{"path": "res://p.gd", "action": "create", "content": "extends Node", "why": "It moves."}],
		"notes": "Type it."})
	dock.show_feedback(TutorLang.t("Il nodo c'è."), true)
	dock.show_highlight_hidden("The dock")
	dock.show_exported("/tmp/x/step.md")
	dock.set_recording("editor", 2.5)
	dock.set_ask_news(true)
	return tabs


func _dock_review() -> Node:
	var dock := TutorDock.new()
	var tabs := _in_tabs(dock)
	var st := _state()
	dock.show_outline(st)
	dock.show_step(st.current_step())
	dock.open_review(0)
	st.steps[4].status = "skipped"
	st.current = 5
	dock.show_outline(st)
	return tabs


func _dock_waiting() -> Node:
	var dock := TutorDock.new()
	var tabs := _in_tabs(dock)
	var st := _state()
	st.steps[4].detail = {}
	dock.show_outline(st)
	dock.set_busy(true)
	return tabs


func _dock_finished() -> Node:
	var dock := TutorDock.new()
	var tabs := _in_tabs(dock)
	var st := _state()
	st.steps[4].status = "done"
	st.current = 5
	dock.show_outline(st)
	dock.show_finished()
	dock.recap.show_challenge({"title": "Two keys", "goal": "Add a jump.", "done_when": ["It jumps."]})
	dock.recap.show_feedback("No jump.", false)
	return tabs


func _dock_finished_plain() -> Node:
	var tabs := _dock_finished()
	(tabs.get_child(0) as TutorDock).recap.show_challenge({})
	return tabs


func _attachment(kind: String, frames := 1, part := false) -> Dictionary:
	var images: Array = []
	for i in frames:
		images.append(Image.create(20, 10, false, Image.FORMAT_RGBA8))
	var a := TutorAttachments.make(kind, images)
	if part:
		a["part"] = true
	return a


func _window() -> TutorAskWindow:
	var w := TutorAskWindow.new()
	w.screens = func() -> Array: return [Rect2i(0, 0, 1600, 900)]
	add_child_autofree(w)
	return w


func _window_chat() -> Node:
	var w := _window()
	w.list_chats = func() -> Array: return [{"id": "a", "title": "A node", "updated": 1765400000}, {"id": "b", "title": "", "updated": 0}]
	var chat := TutorChat.create(1765400000)
	for i in 4:
		chat.add_exchange("Question %d" % i, [_attachment("editor_shot"), _attachment("game_video", 3)] if i == 0 else [],
			_answer("A node"), 1765400000)
	var d := chat.to_dict()
	chat = TutorChat.from_dict(d)  # Ricaricata: gli allegati diventano un elenco.
	chat.apply_summary("Summary", 2)
	w.show_chat(chat)
	for a in [["editor_shot", 1, false], ["editor_shot", 1, true], ["game_video", 3, false], ["game_shot", 1, false], ["file", 1, false]]:
		w.ask_box.add_attachment(_attachment(a[0], a[1], a[2]))
	w.ask_box.add_attachment(_attachment("file"))
	w.ask_box.set_vision(TutorProviders.VISION_NO, "deepseek-flash")
	w.ask_box.set_game_unavailable(TutorLang.t(TutorProbeSetup.MSG_TAKEN))
	w.ask_box.set_recording("game", 1.5)
	w.ask_box.show_link_note(TutorLang.t("Questo elemento non si può evidenziare: cercalo a parole nella risposta."))
	w.show_notice(TutorLang.t("La conversazione è ancora corta: non c'è niente da compattare."))
	w._ask_delete()
	w.chats_button.about_to_popup.emit()
	w.preview.open(_attachment("game_video", 3), TutorLang.message("Video del gioco: %d fotogrammi", [3]))
	return w


func _window_empty() -> Node:
	var w := _window()
	w.ask_box.set_game_ready(false)
	w.set_compacting(true)
	w.set_busy(true)
	w.set_compact(true)
	w.chats_button.about_to_popup.emit()
	return w


func _window_news() -> Node:
	var w := _window()
	w.set_compact(true)
	w.show_question_error(TutorLang.message(TutorAskBox.NO_VISION_SEND, ["m"]))
	return w


func _settings() -> Node:
	var d := TutorSettingsDialog.new()
	add_child_autofree(d)
	d.open_with({"provider": "openai", "level": "programmer", "cache_size": 7, "memory_size": 3, "language": "it"})
	return d


func _consent() -> Node:
	var d := TutorConsentDialog.new()
	add_child_autofree(d)
	d.set_provider("zai")
	return d


func _crop() -> Node:
	var w := TutorCropWindow.new()
	add_child_autofree(w)
	return w


func _bubble() -> Node:
	var b := ExploreBubble.new()
	add_child_autofree(b)
	b.show_status(TutorLang.t(ClaudeClient.ERR_UNREADABLE))
	return b


func _explore() -> Node:
	var root := Control.new()
	root.size = Vector2(300, 200)
	add_child_autofree(root)
	var known := Button.new()
	known.text = "+"
	known.size = Vector2(40, 30)
	root.add_child(known)
	var catalog := FakeCatalog.new()
	catalog.exact[known] = "scene_dock.add_node_button"
	var mode := ExploreMode.new()
	mode.search_root = root
	root.add_child(mode)
	mode.setup(catalog, null, null, [])
	mode.active = true
	mode.click_at(Vector2(10, 10))
	root.set_meta("mode", mode)
	return root


func _views() -> Dictionary:
	return {"dock empty": _dock_empty, "dock step": _dock_step, "dock review": _dock_review, "dock waiting": _dock_waiting,
		"dock finished": _dock_finished, "dock recap": _dock_finished_plain, "window chat": _window_chat, "window empty": _window_empty, "window news": _window_news,
		"settings": _settings, "consent": _consent, "crop": _crop, "bubble": _bubble, "explore": _explore}


func _retranslate(view: Node) -> void:
	if view is TabContainer:
		view = view.get_child(0)
	elif view.has_meta("mode"):
		view = view.get_meta("mode")
	view.call("retranslate")


func _with_and_without_icons(check: Callable) -> void:
	for theme in [null, _icons()]:
		TutorStyle.icon_theme = theme
		var views := _views()
		for view_name in views:
			await check.call("%s%s" % [view_name, " (icons)" if theme != null else ""], views[view_name])


# --- Prove ---


func test_the_search_for_italian_works():
	assert_eq(_italian(_texts(_dock_step())).is_empty(), false)
	assert_eq(_italian({"a": "Impostazioni", "b": "Suggerimento 2 di 3:", "c": "Settings"}).size(), 2)


func test_no_view_shows_italian_in_english():
	TutorLang.use("en")
	await _with_and_without_icons(func(label: String, build: Callable) -> void:
		var view: Node = build.call()
		assert_gt(_texts(view).size(), 0, label)
		assert_eq(_italian(_texts(view)), [], label))


func test_switching_gives_the_same_view_as_starting_in_that_language():
	for pair in [["it", "en"], ["en", "it"]]:
		await _with_and_without_icons(func(label: String, build: Callable) -> void:
			TutorLang.use(pair[1])
			var expected := _texts(build.call())
			TutorLang.use(pair[0])
			var view: Node = build.call()
			TutorLang.use(pair[1])
			_retranslate(view)
			var got := _texts(view)
			assert_eq(got.size(), expected.size(), label)
			for at in expected:
				if got.get(at) != expected[at]:
					fail_test("%s, %s -> %s: %s is «%s», expected «%s»" % [label, pair[0], pair[1], at, got.get(at), expected[at]])
			for at in got:
				if not expected.has(at):
					fail_test("%s, %s -> %s: unexpected %s = «%s»" % [label, pair[0], pair[1], at, got[at]]))


func test_switching_keeps_the_tutorial_and_what_the_person_wrote():
	var dock: TutorDock = _dock_step().get_child(0)
	dock.request_field.text = "La mia richiesta"
	dock.different_field.text = "Ho fatto così"
	dock.card.toggle_reword()
	dock.card.reword_field.text = "non capisco"
	TutorLang.use("en")
	dock.retranslate()
	assert_eq(dock.request_field.text, "La mia richiesta")
	assert_eq(dock.different_field.text, "Ho fatto così")
	assert_true(dock.card.reword_box.visible)
	assert_eq(dock.card.reword_field.text, "non capisco")
	assert_eq(dock.step_title.text, "Title 4", "the step stays as the model wrote it")
	assert_eq(dock.name, &"Teacher")
	assert_eq((dock.get_parent() as TabContainer).get_tab_title(0), "Teacher")
	var review: TutorDock = _dock_review().get_child(0)
	TutorLang.use("it")
	review.retranslate()
	assert_true(review.is_reviewing(), "the review stays open")
	var w: TutorAskWindow = _window_empty()
	w.ask_box.field.text = "Domanda a metà"
	TutorLang.use("en")
	w.retranslate()
	assert_true(w.is_compact())
	assert_eq(w.ask_box.field.text, "Domanda a metà")
	assert_eq(w.header_status.text, "compacting the conversation…")


func test_the_settings_dialog_returns_the_chosen_language():
	var d: TutorSettingsDialog = _settings()
	watch_signals(d)
	assert_eq(d.language_option.get_item_text(0), "Automatica (lingua del sistema)")
	assert_eq(d.language_option.selected, 2, "the saved one is selected")
	assert_eq([d.language_option.get_item_text(1), d.language_option.get_item_text(2)], ["English", "Italiano"])
	d.key_field.text = "sk-typed"
	d.language_option.select(1)
	TutorLang.use("en")
	d.retranslate()
	assert_eq(d.language_option.selected, 1)
	assert_eq(d.key_field.text, "sk-typed", "typed values survive")
	d.confirmed.emit()
	assert_eq(get_signal_parameters(d, "saved")[0].language, "en")
	d.open_with({"language": "boh"})
	assert_eq(d.language_option.selected, 0, "unknown: automatic")


func test_engine_messages_follow_the_language():
	var dock: TutorDock = _dock_empty().get_child(0)
	dock.show_notice(TutorLang.t("L'avanzamento salvato non era leggibile: si riparte da zero."))
	TutorLang.use("en")
	dock.retranslate()
	assert_eq(dock.message_label.text, "Your saved progress couldn't be read: starting over.")
	assert_eq(dock.error_label.text, "Request rejected: bad model")


# --- Attesa ed effort ---


func test_wait_row_effort_and_cancelled_follow_the_language():
	var dock: TutorDock = add_child_autofree(TutorDock.new())
	dock.set_busy(true)
	dock.wait_row.set_attempt(2)
	dock.show_effort("high")
	assert_eq(dock.wait_row.elapsed_text(), "Attendi la risposta… 0 s · secondo tentativo")
	TutorLang.use("en")
	dock.retranslate()
	assert_eq(dock.wait_row.elapsed_text(), "Waiting for the answer… 0 s · second attempt")
	assert_eq(dock.wait_row.cancel_button.text, "Cancel")
	assert_eq(dock.effort_label.text, "Effort: High")
	assert_eq(dock.effort_picker.get_item_text(1), "Medium")
	dock.set_busy(false)
	dock.show_cancelled(true)
	assert_eq(dock.message_label.text, "Request canceled.")
	TutorLang.use("it")
	dock.retranslate()
	assert_eq(dock.message_label.text, "Richiesta annullata.")
	assert_eq(dock.effort_label.text, "Effort: Alto")
