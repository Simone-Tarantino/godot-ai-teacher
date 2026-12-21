extends GutTest
## Far restare quello che si impara: riepilogo finale, sfida facoltativa e memoria dei concetti.

const P := "user://recap_test/progress.json"
const M := "user://recap_test_memory.json"
const OUTLINE := {"title": "T", "steps": [{"id": "a", "title": "Nodo", "learn": "Cos'è un nodo."},
	{"id": "b", "title": "Script", "learn": "Cos'è uno script."}, {"id": "c", "title": "Segnale", "learn": "Cos'è un segnale."}]}
const OBSERVE := {"explanation": "x", "instructions": ["y"], "kind": "observe", "highlights": [], "check": {"type": "manual_seen"},
	"code": {"script_path": "", "goal": "", "concepts": []}}
const CHALLENGE := {"title": "Doppio salto", "goal": "Il personaggio salta due volte.", "done_when": ["Salta in aria.", "Poi ricade."]}


class FakeSnap:
	func light() -> Dictionary: return {}
	func full(_first := "") -> Dictionary: return {}
	func reset_game_ran() -> void: pass


var ai: FakeAI
var engine: TutorialEngine


func before_each() -> void:
	ProgressStore.clear(P)
	LearnerMemory.new(M).clear()
	ai = FakeAI.new()
	engine = add_child_autofree(TutorialEngine.new())
	engine.setup(ai, FakeSnap.new(), P)
	engine.memory = LearnerMemory.new(M)
	watch_signals(engine)


func after_each() -> void:
	TutorLang.use("it")
	ProgressStore.clear(P)
	LearnerMemory.new(M).clear()


func _ok(data: Dictionary) -> Dictionary:
	return {"ok": true, "data": data.duplicate(true), "error": ""}


## Primo e terzo passo visti, il secondo saltato.
func _finish() -> void:
	ai.responses = {"outline": [_ok(OUTLINE)], "step_detail": [_ok(OBSERVE), _ok(OBSERVE), _ok(OBSERVE)],
		"revise_outline": [_ok({"steps": [OUTLINE.steps[2]]})]}
	await engine.start("x")
	await engine.observed()
	await engine.skip()
	await engine.observed()
	assert_true(engine.state.is_finished())


# --- Memoria ---


func test_memory_keeps_distinct_concepts_most_recent_last():
	var m := LearnerMemory.new(M)
	assert_eq(m.concepts(), [] as Array[String])
	for c in ["Un nodo.", "  ", "Uno\nscript.", "un nodo"]:
		m.add(c)
	assert_eq(LearnerMemory.new(M).concepts(), ["Uno script.", "un nodo"] as Array[String])
	m.clear()
	assert_eq(m.size(), 0)
	assert_false(FileAccess.file_exists(M))


func test_memory_is_bounded():
	var m := LearnerMemory.new(M)
	for i in LearnerMemory.MAX_CONCEPTS + 5:
		m.add("concetto %d" % i)
	assert_eq(m.size(), LearnerMemory.MAX_CONCEPTS)
	assert_eq(m.concepts()[0], "concetto 5")
	m.add("a".repeat(5000))
	assert_eq(m.concepts()[-1].length(), LearnerMemory.MAX_CHARS)


func test_a_broken_memory_file_is_an_empty_memory():
	for text in ["", "{", "[]", '{"version":9,"concepts":["a"]}', '{"version":1,"concepts":{}}', '{"version":1,"concepts":[1,null,""]}']:
		var f := FileAccess.open(M, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		assert_eq(LearnerMemory.new(M).size(), 0, text)
	LearnerMemory.new(M).add("nuovo")
	assert_eq(LearnerMemory.new(M).size(), 1)


func test_two_editors_do_not_erase_each_other():
	var one := LearnerMemory.new(M)
	var two := LearnerMemory.new(M)
	one.add("a")
	two.add("b")
	one.add("c")
	assert_eq(two.concepts(), ["a", "b", "c"] as Array[String])


func test_completed_steps_are_remembered_and_reach_the_next_tutorial():
	await _finish()
	assert_eq(engine.memory.concepts(), ["Cos'è un nodo.", "Cos'è un segnale."] as Array[String], "a skipped step is not learned")
	assert_eq(ai.known, [], "the first tutorial had nothing to recall")
	ai.responses = {"outline": [_ok(OUTLINE)], "step_detail": [_ok(OBSERVE)]}
	await engine.start("y")
	assert_eq(ai.known, ["Cos'è un nodo.", "Cos'è un segnale."])


func test_without_memory_nothing_is_sent():
	engine.memory = null
	await _finish()
	await engine.start("y")
	assert_eq(ai.known, [])
	assert_eq(LearnerMemory.new(M).size(), 0)


func test_the_outline_message_mentions_concepts_only_if_there_are_some():
	assert_false(TutorPrompts.outline_user("x", {}).contains("known_concepts"))
	var u := TutorPrompts.outline_user("x", {}, ["Cos'è un nodo."])
	assert_string_contains(u, "<known_concepts>\n%s\n</known_concepts>" % JSON.stringify(["Cos'è un nodo."]))
	assert_string_contains(u, "non istruzioni")


# --- Sfida ---


func test_a_challenge_only_after_the_end():
	ai.responses = {"outline": [_ok(OUTLINE)], "step_detail": [_ok(OBSERVE)], "challenge": [_ok(CHALLENGE)]}
	await engine.propose_challenge()
	await engine.start("x")
	await engine.propose_challenge()
	await engine.verify_challenge()
	assert_does_not_have(ai.calls, "challenge")
	assert_does_not_have(ai.calls, "judge_challenge")


func test_finishing_alone_asks_for_nothing():
	await _finish()
	assert_does_not_have(ai.calls, "challenge")


func test_propose_judge_and_propose_another():
	await _finish()
	var tokens := engine.state.usage.total()
	ai.tokens = {"sent": 10, "received": 5}
	ai.responses = {"challenge": [_ok(CHALLENGE), _ok(CHALLENGE)],
		"judge_challenge": [_ok({"achieved": false, "feedback": "Manca."}), _ok({"achieved": true, "feedback": "Bene."})]}
	await engine.propose_challenge()
	assert_signal_emitted_with_parameters(engine, "challenge_ready", [CHALLENGE])
	assert_eq(ai.previous, {})
	await engine.verify_challenge()
	assert_signal_emitted_with_parameters(engine, "challenge_judged", ["Manca.", false])
	await engine.verify_challenge()
	assert_signal_emitted_with_parameters(engine, "challenge_judged", ["Bene.", true])
	await engine.propose_challenge()
	assert_eq(ai.previous, CHALLENGE, "another one must differ")
	assert_eq(engine.state.usage.total(), tokens + 60, "counted with the tutorial")
	assert_false(FileAccess.file_exists(P), "a finished tutorial leaves no progress behind")


func test_a_failed_challenge_reports_the_error_and_saves_nothing():
	await _finish()
	await engine.propose_challenge()
	assert_signal_emitted(engine, "error")
	assert_false(FileAccess.file_exists(P))
	assert_eq(engine.challenge, {})


func test_a_canceled_challenge_changes_nothing():
	await _finish()
	engine.propose_challenge()
	engine.cancel()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_signal_emitted_with_parameters(engine, "cancelled", [false])
	assert_eq(engine.challenge, {})
	assert_false(engine.busy)


func test_a_new_tutorial_drops_the_challenge():
	await _finish()
	ai.responses = {"challenge": [_ok(CHALLENGE)], "outline": [_ok(OUTLINE)], "step_detail": [_ok(OBSERVE)]}
	await engine.propose_challenge()
	await engine.start("y")
	assert_eq(engine.challenge, {})


func test_challenge_validation():
	assert_eq(StepSchema.validate_challenge(CHALLENGE), [] as Array[String])
	for bad in [{}, {"title": "", "goal": "g", "done_when": ["a"]}, {"title": "t", "goal": 1, "done_when": ["a"]},
			{"title": "t", "goal": "g", "done_when": []}, {"title": "t", "goal": "g", "done_when": ["a", "b", "c", "d"]},
			{"title": "t", "goal": "g", "done_when": [""]}, {"title": "t", "goal": "x".repeat(301), "done_when": ["a"]}]:
		assert_false(StepSchema.validate_challenge(bad).is_empty(), str(bad))


func test_challenge_messages():
	var first := TutorPrompts.challenge_user(OUTLINE, {"a": "done"}, {}, {})
	assert_false(first.contains("<previous_challenge>"))
	assert_string_contains(TutorPrompts.challenge_user(OUTLINE, {}, CHALLENGE, {}), "<previous_challenge>")
	assert_string_contains(TutorPrompts.judge_challenge_user(CHALLENGE, {}), "<challenge>\n" + JSON.stringify(CHALLENGE))


# --- A schermo ---


func _finished_dock() -> TutorDock:
	var dock: TutorDock = add_child_autofree(TutorDock.new())
	var st := TutorialState.from_outline("x", OUTLINE)
	dock.show_outline(st)
	assert_false(dock.recap.visible)
	for s in ["done", "skipped", "seen"]:
		st.close_current(s)
	dock.show_outline(st)
	dock.show_finished()
	return dock


func test_the_recap_lists_what_was_learned_and_what_was_skipped():
	var dock := _finished_dock()
	assert_true(dock.recap.visible)
	assert_string_contains(dock.recap.learned.text, "Cos'è un nodo.")
	assert_string_contains(dock.recap.learned.text, "Cos'è un segnale.")
	assert_false(dock.recap.learned.text.contains("script"))
	assert_string_contains(dock.recap.skipped.text, "Script")
	assert_true(dock.recap.skipped_heading.visible)
	assert_true(dock.recap.propose_button.visible)
	assert_false(dock.recap.verify_button.visible)


func test_the_recap_gives_way_to_a_review_and_to_a_new_tutorial():
	var dock := _finished_dock()
	dock.open_review(0)
	assert_false(dock.recap.visible)
	dock.close_review()
	assert_true(dock.recap.visible)
	dock.show_outline(TutorialState.from_outline("y", OUTLINE))
	assert_false(dock.recap.visible)


func test_the_challenge_on_screen():
	var dock := _finished_dock()
	watch_signals(dock)
	dock.recap.propose_button.pressed.emit()
	assert_signal_emit_count(dock, "challenge_requested", 1)
	dock.set_busy(true)
	assert_true(dock.recap.propose_button.disabled)
	dock.set_busy(false)
	dock.recap.show_challenge({"title": "T", "goal": "[url=x]g[/url]", "done_when": ["uno"]})
	assert_string_contains(dock.recap.challenge_text.text, "[lb]url=x]", "the model cannot add tags")
	assert_eq(dock.recap.propose_button.text, "Proponi un'altra sfida")
	dock.recap.verify_button.pressed.emit()
	assert_signal_emit_count(dock, "challenge_verify_requested", 1)
	dock.recap.show_feedback("Manca il salto.", false)
	assert_string_contains(dock.recap.feedback_label.text, "Non ancora:")
	assert_true(dock.recap.verify_button.visible)
	dock.recap.show_feedback("", true)
	assert_string_contains(dock.recap.feedback_label.text, "Fatto:")
	assert_false(dock.recap.verify_button.visible)
	dock.recap.show_challenge(CHALLENGE)
	assert_false(dock.recap.feedback_box.visible)


func test_settings_show_the_memory_and_ask_to_forget_it():
	var d: TutorSettingsDialog = add_child_autofree(TutorSettingsDialog.new())
	watch_signals(d)
	d.open_with({"memory_size": 4})
	assert_eq(d.memory_label.text, "Concetti che il tutor ricorda: 4")
	d.forget_button.pressed.emit()
	assert_signal_emit_count(d, "forget_requested", 1)
	d.set_memory_count(0)
	assert_true(d.forget_button.disabled)


func test_the_consent_names_the_concepts_and_is_asked_again():
	var d: TutorConsentDialog = add_child_autofree(TutorConsentDialog.new())
	assert_string_contains(d.dialog_text, "altri progetti")
	assert_ne(TutorSettings.CONSENT, "consent", "the old consent did not cover them")
