extends GutTest


class FakeCatalog:
	var resolvable := {}
	var control := Control.new()
	## id -> {"control", "rect"} che sostituisce il risultato predefinito.
	var results := {}

	func resolve(id: String, _arg: String) -> Dictionary:
		if not resolvable.has(id):
			return {}
		return results.get(id, {"control": control, "rect": Rect2()})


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


## Maschera che rifiuta subito alcuni controlli emettendo `target_lost` dentro
## `show_target`, come TutorOverlay con un ritaglio senza area.
class RejectingOverlay:
	signal target_clicked()
	signal target_lost()

	var rejected: Array = []
	var calls := 0
	var shown: Array = []

	func show_target(control, local_rect: Rect2, text: String, _k: Array[Control]) -> void:
		calls += 1
		if calls > 50:
			return
		if rejected.has(control):
			target_lost.emit()
			return
		shown.append({"control": control, "rect": local_rect, "text": text})

	func clear() -> void:
		pass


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
	runner.click_debounce_msec = 0
	texts = []
	runner.text_only.connect(func(t: String) -> void: texts.append(t))


func after_each() -> void:
	catalog.control.free()


func _hl(target: String, text: String) -> Dictionary:
	return {"target": target, "arg": "", "text": text}


## Il runner rivaluta a fine frame dopo un click (vedi C1): si aspetta.
func _clicked(o) -> void:
	o.target_clicked.emit()
	await _settle()


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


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
	await _clicked(overlay)
	assert_eq(overlay.last_text(), "B")
	await _clicked(overlay)
	assert_eq(overlay.last_text(), "C")


func test_unresolvable_current_falls_back_to_previous_resolvable() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	await _clicked(overlay)
	await _clicked(overlay)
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
	await _clicked(overlay)
	await _clicked(overlay)
	var clears_before := overlay.clears
	await _clicked(overlay)
	assert_gt(overlay.clears, clears_before)
	assert_eq(overlay.shown.size(), 3)
	runner.poll()
	assert_eq(overlay.shown.size(), 3)
	assert_eq(texts, [])


func test_target_lost_triggers_reevaluation() -> void:
	catalog.resolvable = {"a": true, "b": true}
	runner.run(_three())
	await _clicked(overlay)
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
	await _clicked(overlay)
	overlay.target_lost.emit()
	runner.poll()
	assert_eq(overlay.shown.size(), 1)
	assert_eq(texts, [])


func test_run_while_running_restarts_with_new_list() -> void:
	catalog.resolvable = {"a": true, "b": true, "x": true}
	runner.run(_three())
	await _clicked(overlay)
	runner.run([_hl("x", "X"), _hl("a", "A2")])
	assert_eq(overlay.last_text(), "X")
	await _clicked(overlay)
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
	await _clicked(overlay)
	assert_false(runner.is_polling())
	runner.run([_hl("a", "A")])
	runner.stop()
	assert_false(runner.is_polling())


func test_click_on_fallback_advances_from_the_shown_highlight() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	await _clicked(overlay)
	catalog.resolvable = {"a": true, "c": true}
	runner.poll()
	assert_eq(overlay.last_text(), "A")
	# Click sul ripiego "a": si torna a "b", non si salta a "c".
	catalog.resolvable = {"a": true, "b": true, "c": true}
	await _clicked(overlay)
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


func test_dismissed_stops_and_reports_hidden_with_text_of_current_highlight() -> void:
	var hidden: Array = []
	runner.dismissed.connect(func(t: String) -> void: hidden.append(t))
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	await _clicked(overlay)
	assert_eq(overlay.last_text(), "B")
	overlay.dismissed.emit()
	assert_eq(hidden, ["B"], "Esc is reported as hidden by the person")
	assert_eq(texts, [], "not as 'highlight not available'")
	assert_false(runner.is_polling())
	runner.poll()
	overlay.target_lost.emit()
	await _clicked(overlay)
	assert_eq(overlay.shown.size(), 2, "nothing is shown again after Esc")
	assert_eq(texts, [])


func test_dismissed_when_not_running_does_nothing() -> void:
	var hidden: Array = []
	runner.dismissed.connect(func(t: String) -> void: hidden.append(t))
	overlay.dismissed.emit()
	assert_eq(texts, [])
	assert_eq(hidden, [])


func test_overlay_without_dismissed_signal_still_works() -> void:
	var plain := FakeOverlayWithoutDismiss.new()
	runner.setup(catalog, plain, [])
	catalog.resolvable = {"a": true}
	runner.run([_hl("a", "A")])
	assert_true(runner.is_polling())
	runner.setup(catalog, overlay, [])
	overlay.dismissed.emit()
	assert_eq(texts, [])


func test_same_control_with_moved_rect_is_shown_again() -> void:
	catalog.resolvable = {"a": true}
	catalog.results = {"a": {"control": catalog.control, "rect": Rect2(0, 10, 50, 20)}}
	runner.run([_hl("a", "A")])
	assert_eq(overlay.shown.size(), 1)
	# Un nodo aggiunto sopra: la riga si sposta, il controllo (Tree) è lo stesso.
	catalog.results = {"a": {"control": catalog.control, "rect": Rect2(0, 30, 50, 20)}}
	runner.poll()
	assert_eq(overlay.shown.size(), 2)
	assert_eq(overlay.shown[-1].rect, Rect2(0, 30, 50, 20))
	runner.poll()
	assert_eq(overlay.shown.size(), 2)


func test_different_control_for_same_id_is_shown() -> void:
	var other := Control.new()
	catalog.resolvable = {"a": true}
	runner.run([_hl("a", "A")])
	catalog.results = {"a": {"control": other, "rect": Rect2()}}
	runner.poll()
	assert_eq(overlay.shown.size(), 2)
	assert_eq(overlay.shown[-1].control, other)
	other.free()


func test_overlay_rejecting_synchronously_does_not_recurse() -> void:
	var rej := RejectingOverlay.new()
	var bad := Control.new()
	runner.setup(catalog, rej, [])
	rej.rejected = [bad]
	catalog.resolvable = {"a": true, "b": true}
	catalog.results = {"b": {"control": bad, "rect": Rect2()}}
	runner.run([_hl("a", "A"), _hl("b", "B")])
	await _clicked(rej)
	# "b" è rifiutato: si ripiega su "a" senza ricorsione.
	assert_lt(rej.calls, 5)
	assert_eq(rej.shown[-1].text, "A")
	var calls := rej.calls
	runner.poll()
	assert_eq(rej.calls, calls, "not retried before the next timer tick")
	bad.free()


func test_overlay_rejecting_everything_emits_text_only_once() -> void:
	var rej := RejectingOverlay.new()
	runner.setup(catalog, rej, [])
	rej.rejected = [catalog.control]
	catalog.resolvable = {"a": true}
	runner.run([_hl("a", "A")])
	assert_lt(rej.calls, 5)
	assert_eq(texts, ["A"])
	runner.poll()
	assert_eq(texts, ["A"])


func test_run_before_setup_does_not_crash() -> void:
	var fresh := HighlightRunner.new()
	add_child_autofree(fresh)
	fresh.run([_hl("a", "A")])
	fresh.poll()
	fresh.stop()
	assert_false(fresh.is_polling())


func test_double_click_does_not_skip_a_highlight() -> void:
	runner.click_debounce_msec = HighlightRunner.CLICK_DEBOUNCE_MSEC
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	# Due pressioni nello stesso frame (doppio click): si avanza una volta sola.
	overlay.target_clicked.emit()
	overlay.target_clicked.emit()
	await _settle()
	assert_eq(overlay.last_text(), "B")
	overlay.target_clicked.emit()
	await _settle()
	assert_eq(overlay.last_text(), "B", "a second click within the debounce interval is ignored")


## Maschera che si può liberare, come TutorOverlay distrutta con la sua finestra.
class FreeableOverlay:
	extends Node
	signal target_clicked()
	signal target_lost()
	signal dismissed()

	func show_target(_c, _r: Rect2, _t: String, _k: Array[Control]) -> void:
		pass

	func clear() -> void:
		pass


func test_freed_overlay_is_never_touched() -> void:
	var freeable := FreeableOverlay.new()
	runner.setup(catalog, freeable, [])
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	freeable.free()
	runner.poll()
	catalog.results = {"a": {"control": catalog.control, "rect": Rect2(1, 1, 5, 5)}}
	runner.poll()
	catalog.resolvable = {}
	runner.poll()
	runner.stop()
	runner.run(_three())
	runner.poll()
	runner.stop()
	assert_false(runner.is_polling())
	# Una nuova maschera valida funziona di nuovo.
	catalog.resolvable = {"a": true, "b": true, "c": true}
	catalog.results = {}
	runner.setup(catalog, overlay, [])
	runner.run(_three())
	assert_eq(overlay.last_text(), "A")


# --- I4: un'evidenziazione che non si trova non ferma le successive ---


func test_unresolvable_highlight_skips_forward_to_the_first_resolvable() -> void:
	catalog.resolvable = {"b": true, "c": true}
	runner.run(_three())
	assert_eq(overlay.last_text(), "B", "a never resolves: b is shown")
	assert_eq(texts, ["A"], "the skipped highlight is given as text")
	await _clicked(overlay)
	assert_eq(overlay.last_text(), "C")


func test_forward_skip_waits_until_a_later_highlight_resolves() -> void:
	catalog.resolvable = {}
	runner.run(_three())
	assert_eq(overlay.shown.size(), 0)
	assert_eq(texts, ["A"])
	# La persona ha aperto il menu a mano: "c" (nella finestra aperta) ora si trova.
	catalog.resolvable = {"c": true}
	runner.poll()
	assert_eq(overlay.last_text(), "C")
	assert_eq(texts, ["A", "A\nB"], "every skipped highlight is given as text")
	runner.poll()
	assert_eq(overlay.shown.size(), 1)


func test_earlier_fallback_still_wins_over_forward_skip() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three())
	await _clicked(overlay)
	catalog.resolvable = {"a": true, "c": true}
	runner.poll()
	assert_eq(overlay.last_text(), "A", "window closed: back to the earlier highlight, not ahead")


func test_forward_skip_past_a_rejected_highlight() -> void:
	var rej := RejectingOverlay.new()
	var bad := Control.new()
	runner.setup(catalog, rej, [])
	rej.rejected = [bad]
	catalog.resolvable = {"b": true, "c": true}
	catalog.results = {"b": {"control": bad, "rect": Rect2()}}
	runner.run(_three())
	assert_lt(rej.calls, 5)
	assert_eq(rej.shown[-1].text, "C")
	bad.free()


func test_finished_after_the_last_click_only() -> void:
	catalog.resolvable = {"a": true, "b": true}
	watch_signals(runner)
	runner.run([_hl("a", "A"), _hl("b", "B")])
	await _clicked(overlay)
	assert_signal_not_emitted(runner, "finished")
	await _clicked(overlay)
	assert_signal_emit_count(runner, "finished", 1)
	runner.poll()
	assert_signal_emit_count(runner, "finished", 1, "once")


func test_stop_and_empty_list_are_not_finished() -> void:
	catalog.resolvable = {"a": true}
	watch_signals(runner)
	runner.run([_hl("a", "A")])
	runner.stop()
	runner.run([])
	assert_signal_not_emitted(runner, "finished")


func test_run_from_a_given_position_and_report_it() -> void:
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.run(_three(), 1)
	assert_eq(overlay.last_text(), "B")
	assert_eq(runner.position(), 1)
	await _clicked(overlay)
	assert_eq(runner.position(), 2)
	assert_eq(overlay.last_text(), "C")
	runner.run(_three(), 7)
	assert_eq(runner.position(), 3, "clamped")


func test_double_click_protection_survives_a_new_run() -> void:
	# Doppio clic sul bersaglio di un riferimento: il primo lo chiude e fa ripartire
	# il passo, il secondo non deve far avanzare il passo appena ripartito.
	catalog.resolvable = {"a": true, "b": true, "c": true}
	runner.click_debounce_msec = 10000
	runner.run([_hl("a", "link")])
	await _clicked(overlay)
	runner.run(_three())
	await _clicked(overlay)
	assert_eq(overlay.last_text(), "A")
	assert_eq(runner.position(), 0)
