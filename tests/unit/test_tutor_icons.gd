extends GutTest
## Pulsanti a icona: con un'icona del tema dell'editor (qui un tema finto) il
## pulsante mostra solo l'icona, con il testo di prima come tooltip; senza
## icona resta il testo. Nessun pulsante resta mai vuoto.

## Tutte le icone che il plugin usa (verificate nel tema di Godot 4.5.1).
const USED := ["Help", "GuiVisibilityHidden", "GuiVisibilityVisible", "Tools", "Reload", "Edit", "NextFrame",
	"ImportCheck", "Add", "Info", "Close", "GuiTreeArrowRight", "GuiTreeArrowDown", "CollapseTree", "ExpandTree", "Stop",
	"New", "History", "Remove", "Play", "Pause", "Back", "Forward", "Save"]


func _fake_theme(names: Array) -> Theme:
	var t := Theme.new()
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for n in names:
		t.set_icon(n, "EditorIcons", ImageTexture.create_from_image(img))
	return t


func after_each() -> void:
	TutorStyle.icon_theme = null


func test_icon_found_gives_an_icon_only_button_with_tooltip() -> void:
	TutorStyle.icon_theme = _fake_theme(["Tools"])
	var b := Button.new()
	b.text = "Impostazioni"
	TutorStyle.icon_button(b, ["Nope", "Tools"])
	assert_not_null(b.icon)
	assert_eq(b.icon, TutorStyle.icon_theme.get_icon("Tools", "EditorIcons"), "first existing name")
	assert_eq(b.text, "")
	assert_eq(b.tooltip_text, "Impostazioni")
	assert_eq(b.accessibility_name, "Impostazioni")
	assert_eq(b.theme_type_variation, "FlatButton", "hover and pressed states like the editor toolbar")
	assert_eq(b.custom_minimum_size, Vector2(TutorStyle.ICON_SIZE, TutorStyle.ICON_SIZE), "square target")
	TutorStyle.icon_button(b, ["Tools"])
	assert_eq(b.tooltip_text, "Impostazioni", "applying twice (theme change) keeps the label")
	b.free()


func test_no_icon_keeps_the_text() -> void:
	var b := Button.new()
	b.text = "Impostazioni"
	TutorStyle.icon_button(b, ["Tools"], "Apri le impostazioni")
	assert_null(b.icon)
	assert_eq(b.text, "Impostazioni")
	assert_eq(b.tooltip_text, "Apri le impostazioni")
	TutorStyle.icon_theme = _fake_theme(["Other"])
	TutorStyle.icon_button(b, ["Tools"])
	assert_eq(b.text, "Impostazioni", "missing from the theme: still text")
	b.free()


func test_icon_with_text_keeps_the_text() -> void:
	TutorStyle.icon_theme = _fake_theme(["ImportCheck"])
	var b := Button.new()
	b.text = "Verifica"
	TutorStyle.icon_with_text(b, ["ImportCheck"])
	assert_not_null(b.icon)
	assert_eq(b.text, "Verifica")
	b.free()


func _all_buttons(n: Node, out: Array) -> Array:
	if n is Button:
		out.append(n)
	for c in n.get_children(true):
		_all_buttons(c, out)
	return out


func _code_step() -> Dictionary:
	return {"id": "s0", "title": "T", "learn": "l", "status": "pending", "detail": {"explanation": "x", "kind": "code",
		"instructions": ["Fai."], "highlights": [], "check": {"type": "ai_code"},
		"code": {"script_path": "res://p.gd", "goal": "g", "concepts": []}}}


func _build() -> Array:
	var dock := TutorDock.new()
	add_child_autofree(dock)
	var st := TutorialState.from_outline("r", {"title": "T", "steps": [{"id": "s0", "title": "A", "learn": ""},
		{"id": "s1", "title": "B", "learn": ""}]})
	dock.show_outline(st)
	dock.show_step(_code_step())
	var bubble := ExploreBubble.new()
	add_child_autofree(bubble)
	var win := TutorAskWindow.new()
	add_child_autofree(win)
	return [dock, bubble, win]


func _check_no_blank_buttons() -> void:
	var parts := _build()
	for root in parts:
		for b in _all_buttons(root, []):
			if b.get_parent() is AcceptDialog or b.get_parent().get_parent() is AcceptDialog:
				continue
			assert_true(b.text != "" or b.icon != null, "blank button: %s" % b.get_path())
			if b.text == "":
				assert_ne(b.tooltip_text, "", "icon-only without tooltip: %s" % b.get_path())


func test_no_button_is_blank_with_icons() -> void:
	TutorStyle.icon_theme = _fake_theme(USED)
	_check_no_blank_buttons()


func test_no_button_is_blank_without_icons() -> void:
	_check_no_blank_buttons()


func test_which_buttons_become_icons_and_which_keep_text() -> void:
	TutorStyle.icon_theme = _fake_theme(USED)
	var parts := _build()
	var dock: TutorDock = parts[0]
	var bubble: ExploreBubble = parts[1]
	for id in ["settings", "highlight_toggle", "skip", "detail_retry", "retry", "reword"]:
		var b := dock.get_button(id)
		assert_eq(b.text, "", id)
		assert_not_null(b.icon, id)
		assert_ne(b.tooltip_text, "", id)
	assert_eq(dock.get_button("skip").tooltip_text, "Salta passo")
	assert_eq(dock.get_button("retry").tooltip_text, "Riprova")
	for id in ["verify", "observed", "create", "reword_send"]:
		assert_ne(dock.get_button(id).text, "", id + " keeps its text")
		assert_not_null(dock.get_button(id).icon, id + " with an icon in front")
	for id in ["different", "hint", "solution"]:
		assert_ne(dock.get_button(id).text, "", id + ": no fitting icon, text")
		assert_null(dock.get_button(id).icon, id)
	assert_eq(dock.explore_switch.text, "")
	assert_true(dock.explore_switch.toggle_mode)
	assert_string_contains(dock.explore_switch.tooltip_text, "Cos'è questo?")
	for b in [dock.ask_button, dock.record_stop_button]:
		assert_eq(b.text, "")
		assert_not_null(b.icon)
	assert_eq(dock.ask_button.tooltip_text, "Chiedi al tutor")
	assert_ne(dock.ask_button.icon, dock.explore_switch.icon, "«Chiedi al tutor» is not «Cos'è questo?»")
	assert_eq(dock.ask_button.icon, TutorStyle.icon_theme.get_icon(TutorDock.ASK_ICONS[0], "EditorIcons"))
	assert_eq(dock.ask_button.accessibility_name, "Chiedi al tutor")
	var win: TutorAskWindow = parts[2]
	assert_eq(win.compact_button.text, "")
	assert_not_null(win.compact_button.icon)
	for b in [bubble.deep_button, bubble.close_button, bubble.regen_button]:
		assert_eq(b.text, "")
		assert_not_null(b.icon)
	assert_eq(bubble.deep_button.tooltip_text, "Approfondisci")
	assert_eq(bubble.close_button.tooltip_text, "Chiudi")
	assert_ne(bubble.send_button.text, "")
	var toggle := dock.get_button("outline_toggle")
	assert_eq(toggle.text, "Passi")
	assert_eq(toggle.tooltip_text, "Mostra tutti i passi")
	var right: Texture2D = toggle.icon
	toggle.pressed.emit()
	assert_eq(toggle.tooltip_text, "Nascondi i passi")
	assert_ne(toggle.icon, right, "arrow turns down when open")


func _icons_of(buttons: Array) -> Array:
	return buttons.filter(func(b: Button) -> bool: return b.icon != null).map(func(b: Button) -> Texture2D: return b.icon)


func test_no_two_actions_share_an_icon_in_the_same_row() -> void:
	TutorStyle.icon_theme = _fake_theme(USED)
	var parts := _build()
	var dock: TutorDock = parts[0]
	var bubble: ExploreBubble = parts[1]
	var rows := [
		[dock.explore_switch, dock.ask_button, dock.record_stop_button, dock.get_button("highlight_toggle"),
			dock.get_button("settings")],
		["verify", "observed", "different", "hint", "solution", "skip"].map(func(id: String) -> Button: return dock.get_button(id)),
		[bubble.deep_button, bubble.regen_button, bubble.close_button],
	]
	# verify e observed non compaiono mai insieme (tipi di passo diversi): stessa icona ammessa.
	rows[1].remove_at(1)
	for row in rows:
		var icons := _icons_of(row)
		var unique := {}
		for i in icons:
			unique[i] = true
		assert_eq(unique.size(), icons.size(), str(row))
	assert_ne(dock.get_button("reword").icon, dock.get_button("detail_retry").icon, "regenerate is not retry")


func test_explore_toggle_still_emits_and_syncs_silently() -> void:
	TutorStyle.icon_theme = _fake_theme(USED)
	var dock: TutorDock = _build()[0]
	watch_signals(dock)
	dock.explore_switch.button_pressed = true
	assert_signal_emitted_with_parameters(dock, "explore_toggled", [true])
	dock.set_explore(false)
	assert_false(dock.explore_switch.button_pressed)
	assert_signal_emit_count(dock, "explore_toggled", 1)
