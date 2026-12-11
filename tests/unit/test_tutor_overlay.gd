extends GutTest

const BOUNDS := Rect2(0, 0, 800, 600)

var _ov: TutorOverlay
var _root_size: Vector2i


func before_all() -> void:
	# In GUT headless la finestra principale è 64x64: serve spazio per i bersagli.
	_root_size = get_tree().root.size
	get_tree().root.size = Vector2i(800, 600)


func after_all() -> void:
	get_tree().root.size = _root_size


func before_each() -> void:
	_ov = TutorOverlay.new()


func after_each() -> void:
	if is_instance_valid(_ov):
		_ov.clear()
		_ov.free()


func _target(rect: Rect2, parent: Node = null) -> Control:
	var c := Control.new()
	c.position = rect.position
	c.size = rect.size
	if parent == null:
		add_child_autofree(c)
	else:
		parent.add_child(c)
	return c


func _area(rects: Array[Rect2]) -> float:
	var total := 0.0
	for r in rects:
		total += r.get_area()
	return total


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _click(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = true
	_send(e)
	var up: InputEventMouseButton = e.duplicate()
	up.pressed = false
	_send(up)


func _key(keycode: Key, unicode := 0) -> void:
	var e := InputEventKey.new()
	e.keycode = keycode
	e.physical_keycode = keycode
	e.unicode = unicode
	e.pressed = true
	_send(e)
	var up: InputEventKey = e.duplicate()
	up.pressed = false
	_send(up)


# --- cutout geometry ---------------------------------------------------------

func test_cutout_is_whole_target_grown_by_padding_when_local_rect_empty():
	var r := TutorOverlay.cutout_rect(Rect2(100, 50, 30, 20), Rect2(), 4.0, BOUNDS)
	assert_eq(r, Rect2(96, 46, 38, 28))

func test_cutout_uses_local_rect_relative_to_target():
	var r := TutorOverlay.cutout_rect(Rect2(100, 50, 300, 200), Rect2(10, 20, 40, 30), 2.0, BOUNDS)
	assert_eq(r, Rect2(108, 68, 44, 34))

func test_cutout_is_clamped_to_window():
	var r := TutorOverlay.cutout_rect(Rect2(0, 0, 30, 20), Rect2(), 4.0, BOUNDS)
	assert_eq(r, Rect2(0, 0, 34, 24))
	r = TutorOverlay.cutout_rect(Rect2(780, 590, 50, 50), Rect2(), 4.0, BOUNDS)
	assert_eq(r, Rect2(776, 586, 24, 14))

func test_cutout_outside_window_has_no_area():
	var r := TutorOverlay.cutout_rect(Rect2(900, 700, 30, 20), Rect2(), 4.0, BOUNDS)
	assert_false(r.has_area())


# --- dim pieces --------------------------------------------------------------

func test_dim_without_holes_is_whole_area():
	assert_eq(TutorOverlay.subtract_rects(BOUNDS, []), [BOUNDS] as Array[Rect2])

func test_dim_around_one_hole_covers_everything_else():
	var hole := Rect2(100, 100, 50, 40)
	var pieces := TutorOverlay.subtract_rects(BOUNDS, [hole])
	assert_almost_eq(_area(pieces), BOUNDS.get_area() - hole.get_area(), 0.01)
	for p in pieces:
		assert_true(BOUNDS.encloses(p), "piece inside area")
		assert_false(p.intersects(hole), "piece outside hole")

func test_dim_clips_hole_partly_outside_area():
	var pieces := TutorOverlay.subtract_rects(BOUNDS, [Rect2(-10, -10, 20, 20)])
	assert_almost_eq(_area(pieces), BOUNDS.get_area() - 100.0, 0.01)

func test_dim_with_overlapping_holes_counts_union_once():
	var a := Rect2(100, 100, 100, 100)
	var b := Rect2(150, 150, 100, 100)
	var pieces := TutorOverlay.subtract_rects(BOUNDS, [a, b])
	assert_almost_eq(_area(pieces), BOUNDS.get_area() - (10000.0 + 10000.0 - 2500.0), 0.01)
	for p in pieces:
		assert_false(p.intersects(a) or p.intersects(b))

func test_dim_ignores_empty_holes():
	assert_eq(TutorOverlay.subtract_rects(BOUNDS, [Rect2()]), [BOUNDS] as Array[Rect2])


# --- hit test (pure) ---------------------------------------------------------

func test_blocks_point_outside_cutout_and_holes_only():
	var cut := Rect2(100, 100, 40, 30)
	var keep: Array[Rect2] = [Rect2(600, 0, 200, 600)]
	assert_false(TutorOverlay.blocks_point(Vector2(110, 110), cut, keep))
	assert_false(TutorOverlay.blocks_point(Vector2(700, 300), cut, keep))
	assert_true(TutorOverlay.blocks_point(Vector2(10, 10), cut, keep))
	assert_true(TutorOverlay.blocks_point(Vector2(300, 300), cut, keep))


# --- bubble placement --------------------------------------------------------

func _assert_bubble_ok(pos: Vector2, size: Vector2, cut: Rect2, must_avoid := true) -> void:
	var r := Rect2(pos, size)
	assert_true(BOUNDS.encloses(r), "bubble %s inside window" % r)
	if must_avoid:
		assert_false(r.intersects(cut), "bubble %s does not cover cutout %s" % [r, cut])

func test_bubble_goes_below_when_there_is_room():
	var cut := Rect2(100, 100, 40, 30)
	var pos := TutorOverlay.bubble_position(Vector2(200, 80), cut, BOUNDS, 8.0)
	assert_eq(pos, Vector2(100, 138))
	_assert_bubble_ok(pos, Vector2(200, 80), cut)

func test_bubble_goes_above_target_at_bottom():
	var cut := Rect2(100, 560, 40, 30)
	var pos := TutorOverlay.bubble_position(Vector2(200, 80), cut, BOUNDS, 8.0)
	assert_eq(pos, Vector2(100, 472))
	_assert_bubble_ok(pos, Vector2(200, 80), cut)

func test_bubble_goes_beside_full_height_target():
	var left := Rect2(0, 0, 200, 600)
	var pos := TutorOverlay.bubble_position(Vector2(200, 80), left, BOUNDS, 8.0)
	_assert_bubble_ok(pos, Vector2(200, 80), left)
	assert_gt(pos.x, left.end.x)
	var right := Rect2(600, 0, 200, 600)
	pos = TutorOverlay.bubble_position(Vector2(200, 80), right, BOUNDS, 8.0)
	_assert_bubble_ok(pos, Vector2(200, 80), right)
	assert_lt(pos.x + 200, right.position.x)

func test_bubble_is_shifted_inside_near_window_edge():
	var cut := Rect2(760, 100, 30, 30)
	var pos := TutorOverlay.bubble_position(Vector2(200, 80), cut, BOUNDS, 8.0)
	_assert_bubble_ok(pos, Vector2(200, 80), cut)

func test_bubble_stays_inside_window_for_any_cutout():
	var size := Vector2(240, 90)
	for x in range(0, 800, 37):
		for y in range(0, 600, 29):
			var cut := Rect2(x, y, 40, 30).intersection(BOUNDS)
			_assert_bubble_ok(TutorOverlay.bubble_position(size, cut, BOUNDS, 8.0), size, cut)

func test_bubble_stays_inside_window_when_there_is_no_room():
	var cut := Rect2(20, 20, 760, 560)
	var pos := TutorOverlay.bubble_position(Vector2(200, 80), cut, BOUNDS, 8.0)
	_assert_bubble_ok(pos, Vector2(200, 80), cut, false)


# --- lifecycle ---------------------------------------------------------------

func test_show_target_parents_overlay_to_target_window_on_top():
	var t := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(t, Rect2(), "Clicca qui", [])
	var win := t.get_window()
	assert_eq(_ov.get_parent(), win)
	assert_true(_ov.is_active())
	assert_eq(_ov.get_index(true), win.get_child_count(true) - 1, "last child: drawn and picked on top")
	assert_eq(_ov.mouse_filter, Control.MOUSE_FILTER_STOP)

func test_has_point_passes_clicks_in_cutout_and_keep_clickable():
	var t := _target(Rect2(100, 100, 40, 30))
	var panel := _target(Rect2(500, 0, 200, 300))
	_ov.show_target(t, Rect2(), "Clicca qui", [panel])
	assert_false(_ov._has_point(Vector2(110, 110)), "cutout lets clicks through")
	assert_false(_ov._has_point(Vector2(98, 98)), "padding is part of the cutout")
	assert_false(_ov._has_point(Vector2(600, 100)), "keep_clickable lets clicks through")
	assert_true(_ov._has_point(Vector2(10, 10)), "elsewhere is blocked")
	assert_true(_ov._has_point(Vector2(300, 400)), "elsewhere is blocked")

func test_keep_clickable_in_other_window_is_ignored():
	var w := Window.new()
	w.size = Vector2i(200, 200)
	add_child_autofree(w)
	var panel := _target(Rect2(0, 0, 200, 200), w)
	var t := _target(Rect2(300, 300, 40, 30))
	_ov.show_target(t, Rect2(), "x", [panel])
	assert_true(_ov._has_point(Vector2(50, 50)))

func test_clear_detaches_and_stops_blocking():
	var t := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(t, Rect2(), "x", [])
	_ov.clear()
	assert_null(_ov.get_parent())
	assert_false(_ov.is_active())
	assert_false(_ov._has_point(Vector2(10, 10)))
	assert_eq(_ov.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_false(_ov.is_processing())

func test_target_moved_to_other_window_emits_lost():
	var w := Window.new()
	w.size = Vector2i(300, 200)
	add_child_autofree(w)
	var t := _target(Rect2(400, 300, 40, 30))
	_ov.show_target(t, Rect2(), "x", [])
	watch_signals(_ov)
	t.reparent(w)
	await wait_process_frames(2)
	assert_signal_emit_count(_ov, "target_lost", 1)
	assert_null(_ov.get_parent())

func test_freed_target_stops_blocking_before_next_frame():
	var t := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(t, Rect2(), "x", [])
	t.free()
	assert_false(_ov._has_point(Vector2(10, 10)))

func test_freed_target_emits_lost_on_next_frame_and_detaches():
	var t := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(t, Rect2(), "x", [])
	watch_signals(_ov)
	t.free()
	await wait_process_frames(2)
	assert_signal_emit_count(_ov, "target_lost", 1)
	assert_null(_ov.get_parent())
	assert_false(_ov._has_point(Vector2(10, 10)))

func test_hidden_target_emits_lost():
	var t := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(t, Rect2(), "x", [])
	watch_signals(_ov)
	t.hide()
	await wait_process_frames(2)
	assert_signal_emit_count(_ov, "target_lost", 1)
	assert_null(_ov.get_parent())

func test_target_leaving_tree_emits_lost():
	var t := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(t, Rect2(), "x", [])
	watch_signals(_ov)
	remove_child(t)
	await wait_process_frames(2)
	assert_signal_emit_count(_ov, "target_lost", 1)
	assert_null(_ov.get_parent())
	t.free()

func test_target_in_dialog_window_parents_there_and_closing_window_emits_lost():
	var w := Window.new()
	w.size = Vector2i(300, 200)
	add_child_autofree(w)
	var t := _target(Rect2(20, 20, 40, 30), w)
	_ov.show_target(t, Rect2(), "x", [])
	assert_eq(_ov.get_parent(), w)
	watch_signals(_ov)
	w.hide()
	await wait_process_frames(2)
	assert_signal_emit_count(_ov, "target_lost", 1)
	assert_null(_ov.get_parent())

func test_freeing_dialog_window_with_overlay_emits_lost():
	var w := Window.new()
	w.size = Vector2i(300, 200)
	add_child(w)
	var t := _target(Rect2(20, 20, 40, 30), w)
	_ov.show_target(t, Rect2(), "x", [])
	var lost := [0]
	_ov.target_lost.connect(func(): lost[0] += 1)
	w.free()
	assert_false(is_instance_valid(_ov), "overlay is freed with its window")
	assert_eq(lost[0], 1)

func test_invalid_targets_emit_lost_without_attaching():
	var freed := Control.new()
	freed.free()
	var orphan := Control.new()
	for c in [null, freed, orphan]:
		watch_signals(_ov)
		_ov.show_target(c, Rect2(), "x", [])
		assert_signal_emit_count(_ov, "target_lost", 1)
		assert_null(_ov.get_parent())
		assert_false(_ov.is_active())
		clear_signal_watcher()
	orphan.free()

func test_show_target_twice_retargets_cleanly():
	var w := Window.new()
	w.size = Vector2i(300, 200)
	add_child_autofree(w)
	var a := _target(Rect2(20, 20, 40, 30), w)
	var b := _target(Rect2(400, 300, 40, 30))
	_ov.show_target(a, Rect2(), "x", [])
	_ov.show_target(b, Rect2(), "y", [])
	assert_eq(_ov.get_parent(), b.get_window())
	assert_eq(w.get_children(true).count(_ov), 0, "left the old window")
	watch_signals(_ov)
	a.free()
	await wait_process_frames(2)
	assert_signal_not_emitted(_ov, "target_lost", "old target no longer watched")
	_click(Vector2(410, 310))
	await wait_process_frames(1)
	assert_signal_emit_count(_ov, "target_clicked", 1)

func test_click_in_cutout_emits_clicked_and_reaches_target():
	var t := Button.new()
	t.position = Vector2(100, 100)
	t.size = Vector2(40, 30)
	add_child_autofree(t)
	var pressed := [0]
	t.pressed.connect(func(): pressed[0] += 1)
	_ov.show_target(t, Rect2(), "x", [])
	watch_signals(_ov)
	_click(Vector2(110, 110))
	await wait_process_frames(1)
	assert_signal_emit_count(_ov, "target_clicked", 1)
	assert_eq(pressed[0], 1, "click falls through to the target")

func test_click_outside_cutout_is_blocked_and_not_reported():
	var t := _target(Rect2(100, 100, 40, 30))
	var other := Button.new()
	other.position = Vector2(300, 300)
	other.size = Vector2(40, 30)
	add_child_autofree(other)
	var pressed := [0]
	other.pressed.connect(func(): pressed[0] += 1)
	_ov.show_target(t, Rect2(), "x", [])
	watch_signals(_ov)
	_click(Vector2(310, 310))
	await wait_process_frames(1)
	assert_signal_not_emitted(_ov, "target_clicked")
	assert_eq(pressed[0], 0, "click outside is blocked")

func test_escape_dismisses_without_target_lost_and_other_keys_reach_target():
	var t := LineEdit.new()
	t.position = Vector2(100, 100)
	t.size = Vector2(120, 30)
	add_child_autofree(t)
	_ov.show_target(t, Rect2(), "Scrivi qui", [])
	t.grab_focus()
	watch_signals(_ov)
	_key(KEY_A, 97)
	await wait_process_frames(1)
	assert_eq(t.text, "a", "typing in the highlighted field works")
	assert_signal_not_emitted(_ov, "dismissed")
	_key(KEY_ESCAPE)
	await wait_process_frames(1)
	assert_signal_emit_count(_ov, "dismissed", 1)
	assert_signal_not_emitted(_ov, "target_lost")
	assert_null(_ov.get_parent())
	assert_false(_ov.is_active())

func test_escape_is_consumed_and_does_not_close_the_dialog():
	var d := AcceptDialog.new()
	add_child_autofree(d)
	d.popup(Rect2i(0, 0, 400, 300))
	var t := LineEdit.new()
	t.position = Vector2(20, 20)
	t.size = Vector2(120, 30)
	d.add_child(t)
	await wait_process_frames(2)
	_ov.show_target(t, Rect2(), "x", [])
	t.grab_focus()
	watch_signals(_ov)
	_key(KEY_ESCAPE)
	await wait_process_frames(2)
	assert_signal_emit_count(_ov, "dismissed", 1)
	assert_true(d.visible, "Esc used to dismiss the highlight does not close the dialog")
	_key(KEY_ESCAPE)
	await wait_process_frames(2)
	assert_false(d.visible, "with the mask gone, Esc reaches the dialog again")

func test_dialog_close_on_escape_is_restored_on_every_detach():
	var d := AcceptDialog.new()
	add_child_autofree(d)
	d.popup(Rect2i(0, 0, 400, 300))
	var t := _target(Rect2(20, 20, 40, 30), d)
	_ov.show_target(t, Rect2(), "x", [])
	assert_false(d.dialog_close_on_escape)
	_ov.clear()
	assert_true(d.dialog_close_on_escape, "restored by clear()")
	_ov.show_target(t, Rect2(), "x", [])
	d.hide()
	await wait_process_frames(2)
	assert_true(d.dialog_close_on_escape, "restored when the target is lost")
	d.dialog_close_on_escape = false
	d.popup(Rect2i(0, 0, 400, 300))
	_ov.show_target(t, Rect2(), "x", [])
	_ov.clear()
	assert_false(d.dialog_close_on_escape, "original value kept")

func test_no_redraw_while_nothing_changes():
	var t := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(t, Rect2(), "x", [])
	await wait_process_frames(3)
	watch_signals(_ov)
	await wait_process_frames(3)
	assert_signal_not_emitted(_ov, "draw")
	t.position = Vector2(300, 200)
	await wait_process_frames(3)
	assert_signal_emitted(_ov, "draw")

func test_geometry_follows_target_every_frame():
	var t := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(t, Rect2(), "x", [])
	t.position = Vector2(400, 300)
	await wait_process_frames(2)
	assert_true(_ov._has_point(Vector2(110, 110)), "old place is blocked now")
	assert_false(_ov._has_point(Vector2(410, 310)), "new place lets clicks through")

func test_bubble_does_not_block_and_shows_text_with_escape_hint():
	var t := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(t, Rect2(), "Clicca il pulsante", [])
	await wait_process_frames(2)
	var bubble := _ov.get_bubble()
	assert_eq(bubble.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_string_contains(_ov.get_bubble_text(), "Clicca il pulsante")
	assert_string_contains(_ov.get_bubble_text(), TutorOverlay.ESC_HINT)
	assert_false(bubble.get_rect().intersects(Rect2(96, 96, 48, 38)), "bubble beside the cutout")

func test_dialog_fallback_switch_disables_blocking_only_in_dialogs():
	var w := Window.new()
	w.size = Vector2i(300, 200)
	add_child_autofree(w)
	var t := _target(Rect2(20, 20, 40, 30), w)
	_ov.block_clicks_in_dialogs = false
	_ov.show_target(t, Rect2(), "x", [])
	assert_true(_ov.is_active())
	assert_eq(_ov.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_false(_ov._has_point(Vector2(200, 150)))
	var main := _target(Rect2(100, 100, 40, 30))
	_ov.show_target(main, Rect2(), "x", [])
	assert_eq(_ov.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_true(_ov._has_point(Vector2(10, 10)))

func test_overlay_covers_whole_accept_dialog_not_just_its_content():
	var d := AcceptDialog.new()
	add_child_autofree(d)
	d.popup(Rect2i(0, 0, 400, 300))
	var t := _target(Rect2(20, 20, 40, 30))
	t.reparent(d)
	await wait_process_frames(2)
	_ov.show_target(t, Rect2(), "x", [])
	await wait_process_frames(2)
	assert_eq(_ov.get_rect(), Rect2(Vector2.ZERO, Vector2(d.size)))
	assert_true(_ov._has_point(Vector2(d.size) - Vector2(5, 5)), "dialog buttons area is blocked too")
