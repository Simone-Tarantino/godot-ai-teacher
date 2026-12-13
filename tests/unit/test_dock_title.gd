extends GutTest
## TutorDockTitle: il nome che l'editor ha registrato segue la lingua, senza spostare il pannello.
## FakeEditor si comporta come Godot 4.5.1: registra il nome all'aggiunta, mette il pannello
## in fondo al riquadro e, quando ridisegna le schede, rimette i nomi registrati.


class FakeEditor:
	var slots: Array[TabContainer] = []
	var titles := {}

	func add_control_to_dock(slot: int, c: Control) -> void:
		titles[c] = str(c.name)
		slots[slot].add_child(c)
		slots[slot].current_tab = slots[slot].get_tab_count() - 1
		redraw()

	func remove_control_from_docks(c: Control) -> void:
		titles.erase(c)
		c.get_parent().remove_child(c)

	func redraw() -> void:
		for c in titles:
			var tabs := c.get_parent() as TabContainer
			if tabs != null:
				tabs.set_tab_title(tabs.get_tab_idx_from_control(c), titles[c])


var editor: FakeEditor
var dock: TutorDock
var title: TutorDockTitle


func before_each() -> void:
	editor = FakeEditor.new()
	for n in TutorDockTitle.SLOTS:
		var tabs := TabContainer.new()
		tabs.name = n
		add_child_autofree(tabs)
		editor.slots.append(tabs)
	dock = TutorDock.new()
	title = TutorDockTitle.new()


func after_each() -> void:
	TutorLang.use("it")


func _other(slot: int, n: String) -> void:
	var c := Control.new()
	c.name = n
	editor.add_control_to_dock(slot, c)


func _tab_titles(slot: int) -> Array:
	var tabs := editor.slots[slot]
	return range(tabs.get_tab_count()).map(func(i: int) -> String: return tabs.get_tab_title(i))


func _switch_to_english() -> void:
	TutorLang.use("en")
	dock.retranslate()


func test_the_editor_learns_the_new_name_and_the_dock_stays_in_place():
	for slot in editor.slots.size():
		TutorLang.use("it")
		dock.retranslate()
		if dock.get_parent() != null:
			editor.remove_control_from_docks(dock)
		_other(slot, "A%d" % slot)
		title.add(editor, dock, slot)
		_other(slot, "B%d" % slot)
		editor.slots[slot].current_tab = 0
		dock.request_field.text = "a metà"
		_switch_to_english()
		assert_true(title.update())
		assert_false(title.moving)
		editor.redraw()
		assert_eq(_tab_titles(slot), ["A%d" % slot, "Teacher", "B%d" % slot], "also after the editor redraws the tabs")
		assert_eq(editor.titles[dock], "Teacher")
		assert_eq(editor.slots[slot].current_tab, 0, "the tab in view stays")
		assert_eq(dock.request_field.text, "a metà")


func test_the_dock_in_view_stays_in_view():
	title.add(editor, dock, 5)
	_other(5, "B")
	editor.slots[5].current_tab = 0
	_switch_to_english()
	title.update()
	assert_eq(editor.slots[5].get_current_tab_control(), dock)


func test_the_same_name_moves_nothing():
	title.add(editor, dock, 5)
	assert_false(title.update())


func test_a_floating_or_closed_dock_waits_until_it_is_docked_again():
	title.add(editor, dock, 5)
	var window := MarginContainer.new()
	add_child_autofree(window)
	dock.reparent(window)
	_switch_to_english()
	assert_false(title.update())
	assert_eq(dock.get_parent(), window, "left where the person put it")
	dock.reparent(editor.slots[2])
	assert_true(title.update())
	editor.redraw()
	assert_eq(_tab_titles(2), ["Teacher"])
