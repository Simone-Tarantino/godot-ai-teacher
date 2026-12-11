extends GutTest
## Parti del catalogo che non richiedono l'editor: i resolver veri si
## verificano con il doctor (docs/manual-test.md, "Catalogo dei bersagli").


func test_unknown_id_resolves_to_nothing() -> void:
	assert_eq(TargetCatalog.new().resolve("no.such_id", ""), {})


func test_every_target_id_has_a_resolver() -> void:
	for id in TutorIds.TARGETS:
		assert_true(TargetCatalog.RESOLVERS.has(id), id)


func test_clip_inside_view_is_unchanged() -> void:
	var r := Rect2(10, 10, 50, 20)
	assert_eq(TargetCatalog.clip_to_view(r, Rect2(0, 0, 200, 200)), r)


func test_clip_partly_visible_with_center_inside_is_clipped() -> void:
	var r := Rect2(10, 180, 50, 40)
	assert_eq(TargetCatalog.clip_to_view(r, Rect2(0, 0, 200, 210)), Rect2(10, 180, 50, 30))


func test_clip_center_outside_view_is_empty() -> void:
	# Proprietà scorsa sotto il bordo dell'Inspector: nessun bersaglio.
	assert_false(TargetCatalog.clip_to_view(Rect2(10, 190, 50, 40), Rect2(0, 0, 200, 200)).has_area())
	assert_false(TargetCatalog.clip_to_view(Rect2(10, 400, 50, 20), Rect2(0, 0, 200, 200)).has_area())
	assert_false(TargetCatalog.clip_to_view(Rect2(10, -40, 50, 20), Rect2(0, 0, 200, 200)).has_area())


func test_clip_empty_rect_is_empty() -> void:
	assert_false(TargetCatalog.clip_to_view(Rect2(10, 10, 0, 0), Rect2(0, 0, 200, 200)).has_area())


func test_same_window_for_controls_in_one_window() -> void:
	var parent := Control.new()
	var child := Button.new()
	parent.add_child(child)
	add_child_autofree(parent)
	assert_true(TargetCatalog.same_window(parent, child))


func test_control_inside_child_window_is_not_in_parent_window() -> void:
	# Come CreateDialog, finestra figlia del pannello Scene.
	var dock := Control.new()
	var dialog := Window.new()
	var field := LineEdit.new()
	dialog.add_child(field)
	dock.add_child(dialog)
	add_child_autofree(dock)
	assert_true(dock.is_ancestor_of(field))
	assert_false(TargetCatalog.same_window(dock, field))


func test_same_window_outside_tree_is_false() -> void:
	var a := Control.new()
	var b := Control.new()
	assert_false(TargetCatalog.same_window(a, b))
	a.free()
	b.free()


## Catalogo con resolver finti: id -> controllo.
class FakeResolveCatalog extends TargetCatalog:
	var map := {}

	func resolve(id: String, _arg: String) -> Dictionary:
		return {"control": map[id], "rect": Rect2()} if map.has(id) else {}


func test_identify_exact_matches_only_the_control_itself() -> void:
	var dock := VBoxContainer.new()
	var button := Button.new()
	var field := LineEdit.new()
	dock.add_child(button)
	dock.add_child(field)
	add_child_autofree(dock)
	var cat := FakeResolveCatalog.new()
	cat.map = {"scene_dock": dock, "scene_dock.add_node_button": button}
	assert_eq(cat.identify_exact(button), "scene_dock.add_node_button")
	assert_eq(cat.identify_exact(dock), "scene_dock")
	assert_eq(cat.identify_exact(field), "")
	assert_eq(cat.identify(field), "scene_dock", "identify still matches the ancestor")
