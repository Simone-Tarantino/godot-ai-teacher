extends GutTest


class FakeCatalog:
	var resolvable := {}
	var control := Control.new()

	func resolve(id: String, _arg: String) -> Dictionary:
		return {"control": control, "rect": Rect2()} if resolvable.has(id) else {}


class FakeOverlay:
	signal target_clicked()
	signal target_lost()
	signal dismissed()

	var shown: Array = []
	var clears := 0

	func show_target(control, local_rect: Rect2, text: String, keep_clickable: Array[Control]) -> void:
		shown.append({"control": control, "rect": local_rect, "text": text, "keep": keep_clickable})

	func clear() -> void:
		clears += 1

	func last_text() -> String:
		return shown[-1].text if not shown.is_empty() else ""


class FakeOverlayWithoutDismiss:
	signal target_clicked()
	signal target_lost()

	func show_target(_c, _r: Rect2, _t: String, _k: Array[Control]) -> void:
		pass

	func clear() -> void:
		pass


var catalog: FakeCatalog
var overlay: FakeOverlay
var runner: HighlightRunner
var texts: Array = []


func before_each() -> void:
	catalog = FakeCatalog.new()
	overlay = FakeOverlay.new()
	runner = HighlightRunner.new()
	add_child_autofree(runner)
	runner.setup(catalog, overlay, [])
	texts = []
	runner.text_only.connect(func(t: String) -> void: texts.append(t))


func after_each() -> void:
	catalog.control.free()


func _hl(target: String, text: String) -> Dictionary:
	return {"target": target, "arg": "", "text": text}


func _three() -> Array:
	return [_hl("a", "A"), _hl("b", "B"), _hl("c", "C")]


func test_shows_first_highlight() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	assert_eq(overlay.shown.size(), 1)
	assert_eq(overlay.last_text(), "A")
	assert_eq(overlay.shown[0].control, catalog.control)


func test_click_advances_to_next() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	overlay.target_clicked.emit()
	assert_eq(overlay.last_text(), "B")
	overlay.target_clicked.emit()
	assert_eq(overlay.last_text(), "C")


func test_unresolvable_current_falls_back_to_previous_resolvable() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	overlay.target_clicked.emit()
	overlay.target_clicked.emit()
	assert_eq(overlay.last_text(), "C")
	# La persona ha chiuso la finestra: "c" e "b" non si risolvono più.
	catalog.resolvable = {"a": true}
	runner.poll()
	assert_eq(overlay.last_text(), "A")
	assert_eq(texts, [])


func test_nothing_resolvable_clears_overlay_and_emits_text_only() -> void:
	catalog.resolvable = {}
	runner.run(_three())
	assert_eq(overlay.shown.size(), 0)
	assert_gt(overlay.clears, 0)
	assert_eq(texts, ["A"])
	# Un poll successivo nello stesso stato non ripete il segnale.
	runner.poll()
	assert_eq(texts, ["A"])


func test_becomes_resolvable_later_is_shown_on_poll() -> void:
	catalog.resolvable = {}
	runner.run(_three())
	assert_eq(overlay.shown.size(), 0)
	catalog.resolvable = {"a": true}
	runner.poll()
	assert_eq(overlay.shown.size(), 1)
	assert_eq(overlay.last_text(), "A")
	# Già mostrato: un altro poll non lo rimostra.
	runner.poll()
	assert_eq(overlay.shown.size(), 1)


func test_after_last_click_overlay_is_cleared() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	overlay.target_clicked.emit()
	overlay.target_clicked.emit()
	var clears_before := overlay.clears
	overlay.target_clicked.emit()
	assert_gt(overlay.clears, clears_before)
	assert_eq(overlay.shown.size(), 3)
	runner.poll()
	assert_eq(overlay.shown.size(), 3)
	assert_eq(texts, [])


func test_target_lost_triggers_reevaluation() -> void:
	catalog.resolvable = {"a": true, "b": true}
	runner.run(_three())
	overlay.target_clicked.emit()
	assert_eq(overlay.last_text(), "B")
	catalog.resolvable = {"a": true}
	overlay.target_lost.emit()
	assert_eq(overlay.last_text(), "A")


func test_stop_clears_overlay_and_ignores_further_clicks() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	var clears_before := overlay.clears
	runner.stop()
	assert_gt(overlay.clears, clears_before)
	overlay.target_clicked.emit()
	overlay.target_lost.emit()
	runner.poll()
	assert_eq(overlay.shown.size(), 1)
	assert_eq(texts, [])


func test_run_while_running_restarts_with_new_list() -> void:
	catalog.resolvable = {"a": true, "b": true, "x": true}
	runner.run(_three())
	overlay.target_clicked.emit()
	runner.run([_hl("x", "X"), _hl("a", "A2")])
	assert_eq(overlay.last_text(), "X")
	overlay.target_clicked.emit()
	assert_eq(overlay.last_text(), "A2")


func test_empty_list_clears_and_emits_nothing() -> void:
	runner.run([])
	assert_gt(overlay.clears, 0)
	assert_eq(overlay.shown.size(), 0)
	assert_eq(texts, [])
	assert_false(runner.is_polling())


func test_timer_runs_only_while_there_is_something_to_highlight() -> void:
	catalog.resolvable = {"a": true}
	runner.run([_hl("a", "A")])
	assert_true(runner.is_polling())
	overlay.target_clicked.emit()
	assert_false(runner.is_polling())
	runner.run([_hl("a", "A")])
	runner.stop()
	assert_false(runner.is_polling())


func test_click_on_fallback_advances_from_the_shown_highlight() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	overlay.target_clicked.emit()
	catalog.resolvable = {"a": true, "c": true}
	runner.poll()
	assert_eq(overlay.last_text(), "A")
	# Click sul ripiego "a": si torna a "b", non si salta a "c".
	catalog.resolvable = {"a": true, "b": true, "c": true}
	overlay.target_clicked.emit()
	assert_eq(overlay.last_text(), "B")


func test_keep_clickable_and_rect_are_passed_to_overlay() -> void:
	var keep: Array[Control] = [catalog.control]
	runner.setup(catalog, overlay, keep)
	catalog.resolvable = {"a": true}
	runner.run([_hl("a", "A")])
	assert_eq(overlay.shown[-1].keep, keep)
	assert_eq(overlay.shown[-1].rect, Rect2())


func test_target_lost_with_same_target_shows_it_again() -> void:
	catalog.resolvable = {"a": true}
	runner.run([_hl("a", "A")])
	overlay.target_lost.emit()
	assert_eq(overlay.shown.size(), 2)
	assert_eq(overlay.last_text(), "A")


func test_dismissed_stops_and_falls_back_to_text_of_current_highlight() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	overlay.target_clicked.emit()
	assert_eq(overlay.last_text(), "B")
	overlay.dismissed.emit()
	assert_eq(texts, ["B"])
	assert_false(runner.is_polling())
	runner.poll()
	overlay.target_lost.emit()
	overlay.target_clicked.emit()
	assert_eq(overlay.shown.size(), 2, "nothing is shown again after Esc")
	assert_eq(texts, ["B"])


func test_dismissed_when_not_running_does_nothing() -> void:
	overlay.dismissed.emit()
	assert_eq(texts, [])


func test_overlay_without_dismissed_signal_still_works() -> void:
	var plain := FakeOverlayWithoutDismiss.new()
	runner.setup(catalog, plain, [])
	catalog.resolvable = {"a": true}
	runner.run([_hl("a", "A")])
	assert_true(runner.is_polling())
	runner.setup(catalog, overlay, [])
	overlay.dismissed.emit()
	assert_eq(texts, [])
