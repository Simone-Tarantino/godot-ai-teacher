extends GutTest

const P := "user://engine_test/progress.json"
const MSG_REVISE_FAILED := "Non sono riuscito ad aggiornare la scaletta; continuo con quella attuale."
const MSG_CORRUPT := "L'avanzamento salvato non era leggibile: si riparte da zero."
const OUTLINE := {"title": "Personaggio 2D", "steps": [
	{"id": "a", "title": "Aggiungi il nodo", "learn": "nodi"},
	{"id": "b", "title": "Scrivi lo script", "learn": "script"},
	{"id": "c", "title": "Guarda l'Output", "learn": "output"}]}


class FakeSnap:
	var snap := {"scene": {"path": "res://main.tscn", "root": {"name": "Main", "type": "Node2D", "children": []}}, "files": []}
	var omitted: Array = []
	var full_omitted: Array = []
	var resets := 0
	var first_scripts: Array = []

	func light() -> Dictionary:
		return snap.duplicate(true)

	func full(first := "") -> Dictionary:
		first_scripts.append(first)
		var s := light()
		s["scripts"] = {}
		s["omitted"] = full_omitted
		return s

	func extended(first := "") -> Dictionary:
		var s := full(first)
		s["file_contents"] = {}
		s["omitted"] = omitted
		return s

	var script_source: Variant = null

	func read_script_source(_node_name: String) -> Variant:
		return script_source

	func read_property(_node_name: String, _property: String) -> Variant:
		return null

	func reset_game_ran() -> void:
		resets += 1
		snap["game_ran"] = false


var ai: FakeAI
var snap: FakeSnap
var engine: TutorialEngine


func _ok(data: Dictionary) -> Dictionary:
	return {"ok": true, "data": data, "error": ""}


func _detail(kind: String, check: Dictionary) -> Dictionary:
	return {"explanation": "spiegazione", "instructions": ["Fai questo."], "kind": kind, "highlights": [], "check": check,
		"code": {"script_path": "res://player.gd" if kind == "code" else "", "goal": "", "concepts": []}}


func _action() -> Dictionary:
	return _detail("action", {"type": "node_exists", "node_name": "Player"})


func _code() -> Dictionary:
	return _detail("code", {"type": "ai_code"})


func _observe() -> Dictionary:
	return _detail("observe", {"type": "manual_seen"})


func _q(method: String, response: Dictionary) -> void:
	if not ai.responses.has(method):
		ai.responses[method] = []
	ai.responses[method].append(response)


func _start_with(first_detail: Dictionary, outline := OUTLINE) -> void:
	_q("outline", _ok(outline))
	_q("step_detail", _ok(first_detail))
	await engine.start("voglio un personaggio che salta")


func _add_player() -> void:
	snap.snap.scene.root.children.append({"name": "Player", "type": "CharacterBody2D", "children": []})


func _last_step_id() -> String:
	return get_signal_parameters(engine, "step_ready", -1)[0].id


func before_each() -> void:
	ProgressStore.clear(P)
	ai = FakeAI.new()
	snap = FakeSnap.new()
	engine = add_child_autofree(TutorialEngine.new())
	engine.setup(ai, snap, P)
	watch_signals(engine)


func after_all() -> void:
	ProgressStore.clear(P)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P.get_base_dir().path_join(".gdignore")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P.get_base_dir()))


func test_start_emits_outline_and_first_step():
	await _start_with(_action())
	assert_signal_emitted(engine, "outline_changed")
	assert_signal_emitted(engine, "step_ready")
	assert_eq(_last_step_id(), "a")
	assert_true(FileAccess.file_exists(P))
	assert_eq(snap.resets, 1)
	assert_false(engine.busy)


func test_tick_closes_action_step_when_check_passes():
	await _start_with(_action())
	await engine.tick()
	assert_signal_not_emitted(engine, "step_closed")
	assert_signal_not_emitted(engine, "feedback")
	assert_eq(engine.state.current, 0)
	_add_player()
	_q("step_detail", _ok(_code()))
	await engine.tick()
	assert_signal_emitted_with_parameters(engine, "step_closed", ["done"])
	assert_signal_emit_count(engine, "step_ready", 2)
	assert_eq(_last_step_id(), "b")


func test_verify_emits_feedback_when_check_fails():
	await _start_with(_action())
	await engine.verify()
	assert_signal_emitted(engine, "feedback")
	assert_ne(str(get_signal_parameters(engine, "feedback")[0]), "")
	assert_eq(engine.state.current, 0)


func test_code_step_review_fail_then_pass():
	await _start_with(_code())
	_q("code_review", _ok({"passed": false, "feedback": "manca X"}))
	await engine.verify()
	assert_signal_emitted_with_parameters(engine, "feedback", ["manca X"])
	assert_eq(engine.state.current, 0)
	_q("code_review", _ok({"passed": true, "feedback": ""}))
	_q("step_detail", _ok(_observe()))
	await engine.verify()
	assert_signal_emitted_with_parameters(engine, "step_closed", ["done"])
	assert_eq(engine.state.steps[0].status, "done")


func _precheck_code() -> Dictionary:
	return _detail("code", {"type": "ai_code", "node_name": "Player", "method": "_physics_process"})


func test_code_precheck_missing_method_skips_the_model():
	await _start_with(_precheck_code())
	snap.script_source = "func _ready():\n\tpass"
	await engine.verify()
	assert_signal_emitted_with_parameters(engine, "feedback", ["Nello script di Player non trovo la funzione _physics_process: scrivila e salva lo script, poi premi Verifica."])
	assert_false(ai.calls.has("code_review"))


func test_code_precheck_with_method_calls_the_model():
	await _start_with(_precheck_code())
	snap.script_source = "func _physics_process(delta):\n\tpass"
	_q("code_review", _ok({"passed": false, "feedback": "manca X"}))
	await engine.verify()
	assert_eq(ai.calls.count("code_review"), 1)
	assert_signal_emitted_with_parameters(engine, "feedback", ["manca X"])


func test_hint_levels_progress_and_cap_at_three():
	await _start_with(_code())
	for i in 4:
		_q("hint", _ok({"text": "indizio %d" % i}))
	for i in 4:
		await engine.hint()
	var levels := []
	for i in 4:
		levels.append(get_signal_parameters(engine, "hint_ready", i)[0])
	assert_eq(levels, [1, 2, 3, 3])


func test_hint_and_solution_ignored_on_action_step():
	await _start_with(_action())
	var before := ai.calls.size()
	await engine.hint()
	await engine.solution()
	assert_eq(ai.calls.size(), before)
	assert_signal_not_emitted(engine, "hint_ready")
	assert_signal_not_emitted(engine, "solution_ready")


func test_solution_reports_omitted_files():
	await _start_with(_code())
	snap.omitted = [{"path": "res://big.png", "reason": "too_large"}]
	_q("solution", _ok({"files": [], "notes": "note"}))
	var order := []
	engine.notice.connect(func(_t): order.append("notice"))
	engine.solution_ready.connect(func(_d): order.append("solution"))
	await engine.solution()
	assert_eq(order, ["notice", "solution"])
	assert_string_contains(str(get_signal_parameters(engine, "notice")[0]), "res://big.png")


func test_code_review_sends_the_step_script_first_and_reports_omitted():
	await _start_with(_code())
	snap.full_omitted = [{"path": "res://enorme.gd", "reason": "too_large"}]
	_q("code_review", _ok({"passed": false, "feedback": "manca X"}))
	await engine.verify()
	assert_eq(snap.first_scripts, ["res://player.gd"])
	assert_string_contains(str(get_signal_parameters(engine, "notice")[0]), "res://enorme.gd (troppo grande)")


func test_did_differently_achieved_revises_outline():
	await _start_with(_action())
	_q("judge_different", _ok({"achieved": true, "feedback": "va bene"}))
	_q("revise_outline", _ok({"steps": [{"id": "x", "title": "Nuovo", "learn": "altro"}]}))
	_q("step_detail", _ok(_observe()))
	await engine.did_differently("ho usato un Area2D")
	assert_signal_emitted_with_parameters(engine, "step_closed", ["done_differently"])
	assert_eq(engine.state.steps.size(), 2)
	assert_eq(engine.state.steps[1].id, "x")
	assert_signal_emit_count(engine, "outline_changed", 2)
	assert_eq(_last_step_id(), "x")


func test_did_differently_not_achieved_keeps_step():
	await _start_with(_action())
	_q("judge_different", _ok({"achieved": false, "feedback": "manca il nodo"}))
	await engine.did_differently("ho fatto altro")
	assert_signal_emitted_with_parameters(engine, "feedback", ["manca il nodo"])
	assert_eq(engine.state.current, 0)
	assert_false(ai.calls.has("revise_outline"))


func test_skip_marks_skipped_and_revises():
	await _start_with(_action())
	_q("revise_outline", _ok({"steps": [{"id": "x", "title": "Nuovo", "learn": "altro"}]}))
	_q("step_detail", _ok(_observe()))
	await engine.skip()
	assert_signal_emitted_with_parameters(engine, "step_closed", ["skipped"])
	assert_eq(engine.state.steps[0].status, "skipped")
	assert_true(ai.calls.has("revise_outline"))
	assert_eq(engine.state.steps[1].id, "x")


func test_revise_failure_keeps_outline_and_notifies():
	await _start_with(_action())
	_q("step_detail", _ok(_code()))
	await engine.skip()
	assert_signal_emitted_with_parameters(engine, "notice", [MSG_REVISE_FAILED])
	assert_signal_not_emitted(engine, "error")
	var ids := []
	for s in engine.state.steps:
		ids.append(s.id)
	assert_eq(ids, ["a", "b", "c"])
	assert_eq(engine.state.current, 1)
	assert_eq(_last_step_id(), "b")


func test_empty_revision_is_a_failed_revision_not_the_end():
	await _start_with(_action())
	_q("revise_outline", _ok({"steps": []}))
	_q("step_detail", _ok(_code()))
	await engine.skip()
	assert_signal_emitted_with_parameters(engine, "notice", [MSG_REVISE_FAILED])
	assert_signal_not_emitted(engine, "finished")
	assert_eq(engine.state.steps.size(), 3)
	assert_eq(_last_step_id(), "b")


func test_skip_works_on_a_step_whose_detail_never_arrived():
	_q("outline", _ok(OUTLINE))
	await engine.start("personaggio")  # dettaglio non arrivato
	assert_signal_not_emitted(engine, "step_ready")
	_q("revise_outline", _ok({"steps": [{"id": "b", "title": "Scrivi lo script", "learn": "script"},
		{"id": "c", "title": "Guarda l'Output", "learn": "output"}]}))
	_q("step_detail", _ok(_code()))
	await engine.skip()
	assert_signal_emitted_with_parameters(engine, "step_closed", ["skipped"])
	assert_eq(engine.state.steps[0].status, "skipped")
	assert_eq(_last_step_id(), "b")


func test_observed_only_closes_observe_steps():
	await _start_with(_action())
	await engine.observed()
	assert_signal_not_emitted(engine, "step_closed")
	_add_player()
	_q("step_detail", _ok(_observe()))
	await engine.tick()
	_q("step_detail", _ok(_code()))
	await engine.observed()
	assert_signal_emitted_with_parameters(engine, "step_closed", ["seen"])
	assert_eq(engine.state.steps[1].status, "seen")
	assert_eq(engine.state.current, 2)


func test_ai_error_on_step_detail_keeps_state_and_retries():
	_q("outline", _ok(OUTLINE))
	await engine.start("voglio un personaggio")
	assert_signal_emitted(engine, "error")
	assert_false(engine.busy)
	assert_not_null(engine.state)
	assert_eq(engine.state.current, 0)
	assert_signal_not_emitted(engine, "step_ready")
	assert_true(FileAccess.file_exists(P))
	_q("step_detail", _ok(_action()))
	await engine.verify()
	assert_signal_emitted(engine, "step_ready")
	assert_eq(_last_step_id(), "a")


func test_finish_clears_progress_and_emits_finished():
	await _start_with(_observe(), {"title": "Breve", "steps": [{"id": "a", "title": "Guarda", "learn": ""}]})
	assert_true(FileAccess.file_exists(P))
	await engine.observed()
	assert_signal_emitted_with_parameters(engine, "step_closed", ["seen"])
	assert_signal_emitted(engine, "finished")
	assert_false(FileAccess.file_exists(P))
	assert_true(engine.state.is_finished())


func test_resume_restores_current_step():
	await _start_with(_action())
	_add_player()
	_q("step_detail", _ok(_code()))
	await engine.tick()
	var ai2 := FakeAI.new()
	var engine2: TutorialEngine = add_child_autofree(TutorialEngine.new())
	engine2.setup(ai2, snap, P)
	watch_signals(engine2)
	var ok: bool = await engine2.resume()
	assert_true(ok)
	assert_signal_emitted(engine2, "outline_changed")
	assert_signal_emitted(engine2, "step_ready")
	assert_eq(get_signal_parameters(engine2, "step_ready")[0].id, "b")
	assert_eq(engine2.state.current, 1)
	assert_false(ai2.calls.has("outline"))


## Avanzamento salvato prima di `instructions`: il tutorial resta e il passo corrente viene chiesto di nuovo.
func test_resume_old_detail_without_instructions_keeps_the_tutorial_and_asks_the_step_again():
	DirAccess.make_dir_recursive_absolute(P.get_base_dir())
	var old := {"request": "r", "title": "Personaggio 2D", "current": 1, "hint_level": 0, "steps": [
		{"id": "a", "title": "Aggiungi il nodo", "learn": "nodi", "status": "done", "detail": {}},
		{"id": "b", "title": "Salva la scena", "learn": "scene", "status": "pending", "detail": {
			"explanation": "Apri il menu Scene, scegli Save Scene e premi Save.", "kind": "action", "highlights": [],
			"check": {"type": "scene_saved"}, "code": {"script_path": "", "goal": "", "concepts": []}}}]}
	var f := FileAccess.open(P, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	_q("step_detail", _ok(_action()))
	var ok: bool = await engine.resume()
	assert_true(ok)
	assert_eq(ai.calls, ["step_detail"], "only the current step is asked again")
	assert_eq(engine.state.current, 1)
	assert_eq(engine.state.steps[0].status, "done")
	var step: Dictionary = get_signal_parameters(engine, "step_ready")[0]
	assert_eq(step.id, "b")
	assert_true(step.detail.has("instructions"))
	assert_eq(step.detail.explanation, "spiegazione", "the new detail replaces the old text")


func test_resume_with_corrupt_file_notifies_and_returns_false():
	DirAccess.make_dir_recursive_absolute(P.get_base_dir())
	var f := FileAccess.open(P, FileAccess.WRITE)
	f.store_string("{non è json")
	f.close()
	var ok: bool = await engine.resume()
	assert_false(ok)
	assert_signal_emitted_with_parameters(engine, "notice", [MSG_CORRUPT])
	assert_null(engine.state)


func test_game_started_before_the_step_was_shown_does_not_close_it():
	# Il gioco parte (o è già in corsa) mentre il dettaglio del passo è in preparazione.
	engine.outline_changed.connect(func(_s) -> void:
		get_tree().process_frame.connect(func() -> void: snap.snap["game_ran"] = true, CONNECT_ONE_SHOT),
		CONNECT_ONE_SHOT)
	await _start_with(_detail("action", {"type": "game_ran"}))
	assert_eq(snap.resets, 1)
	await engine.tick()
	assert_signal_not_emitted(engine, "step_closed")
	# Avviato dopo che il passo è comparso: si chiude.
	snap.snap["game_ran"] = true
	_q("step_detail", _ok(_code()))
	await engine.tick()
	assert_signal_emitted_with_parameters(engine, "step_closed", ["done"])


func test_save_failure_is_reported_once_and_does_not_block():
	var blocked := "user://engine_test_blocked"
	var f := FileAccess.open(blocked, FileAccess.WRITE)
	f.store_string("x")
	f.close()
	var e2: TutorialEngine = add_child_autofree(TutorialEngine.new())
	e2.setup(ai, snap, blocked.path_join("progress.json"))
	watch_signals(e2)
	_q("outline", _ok(OUTLINE))
	_q("step_detail", _ok(_action()))
	await e2.start("personaggio")
	_add_player()
	_q("step_detail", _ok(_code()))
	await e2.tick()
	assert_signal_emit_count(e2, "notice", 1, "several failed saves, one notice")
	assert_string_contains(str(get_signal_parameters(e2, "notice")[0]), "Non riesco a salvare i progressi: ")
	assert_signal_emit_count(e2, "step_ready", 2, "the tutorial goes on")
	assert_eq(e2.state.current, 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(blocked))


func test_calls_ignored_while_busy():
	await _start_with(_code())
	_q("code_review", _ok({"passed": false, "feedback": "manca X"}))
	_q("code_review", _ok({"passed": false, "feedback": "manca Y"}))
	engine.verify()
	assert_true(engine.busy)
	await engine.verify()
	await wait_until(func(): return not engine.busy, 2)
	assert_eq(ai.calls.count("code_review"), 1)
	assert_signal_emit_count(engine, "feedback", 1)


# --- Riformulare il passo con un commento ---


func _wording() -> Dictionary:
	return {"explanation": "Detto meglio.", "instructions": ["Prima azione.", "Seconda azione."]}


func _rich_code() -> Dictionary:
	var d := _code()
	d.highlights = [{"target": "scene_dock.add_node_button", "arg": "", "text": "Clicca +"}]
	d.code = {"script_path": "res://player.gd", "goal": "muovere", "concepts": ["move_and_slide"]}
	return d


func test_rephrase_replaces_only_the_wording_and_saves():
	await _start_with(_rich_code())
	var before: Dictionary = engine.state.current_step().detail.duplicate(true)
	_q("rephrase_step", _ok(_wording()))
	await engine.rephrase("troppo tecnico")
	var detail: Dictionary = engine.state.current_step().detail
	assert_eq(detail.explanation, "Detto meglio.")
	assert_eq(detail.instructions, ["Prima azione.", "Seconda azione."])
	for key in ["kind", "check", "highlights", "code"]:
		assert_eq(JSON.stringify(detail[key]), JSON.stringify(before[key]), key)
	assert_signal_emitted(engine, "step_reworded")
	assert_eq(get_signal_parameters(engine, "step_reworded")[0].detail.explanation, "Detto meglio.")
	assert_signal_emit_count(engine, "step_ready", 1, "the card is not rebuilt as a new step")
	assert_eq(ai.rephrase_args.comment, "troppo tecnico")
	assert_eq(ai.rephrase_args.step.id, "a")
	assert_eq(ai.rephrase_args.outline, engine.state.outline())
	var saved: TutorialState = ProgressStore.load_state(P).state
	assert_eq(saved.current_step().detail.explanation, "Detto meglio.")
	assert_eq(JSON.stringify(saved.current_step().detail.check), JSON.stringify(before.check))
	assert_false(engine.busy)


func test_rephrase_keeps_the_hint_level():
	await _start_with(_code())
	_q("hint", _ok({"text": "indizio"}))
	await engine.hint()
	_q("rephrase_step", _ok(_wording()))
	await engine.rephrase("")
	assert_eq(engine.state.hint_level, 1)


func test_rephrase_failure_keeps_the_old_text_and_reports():
	await _start_with(_action())
	_q("rephrase_step", {"ok": false, "data": {}, "error": "Il modello è momentaneamente sovraccarico. Riprova tra poco."})
	await engine.rephrase("x")
	assert_eq(engine.state.current_step().detail.explanation, "spiegazione")
	assert_signal_emitted_with_parameters(engine, "error", ["Il modello è momentaneamente sovraccarico. Riprova tra poco."])
	assert_signal_not_emitted(engine, "step_reworded")


func test_malformed_rephrase_is_an_error_not_a_crash():
	await _start_with(_action())
	_q("rephrase_step", _ok({"explanation": 3}))
	await engine.rephrase("x")
	assert_eq(engine.state.current_step().detail.explanation, "spiegazione")
	assert_signal_emitted(engine, "error")
	assert_signal_not_emitted(engine, "step_reworded")


func test_rephrase_ignored_while_busy_or_without_a_detailed_step():
	await engine.rephrase("x")
	assert_eq(ai.calls, [])
	_q("outline", _ok(OUTLINE))
	await engine.start("personaggio")  # dettaglio non arrivato
	await engine.rephrase("x")
	assert_false(ai.calls.has("rephrase_step"))
	_q("step_detail", _ok(_code()))
	await engine.verify()
	_q("rephrase_step", _ok(_wording()))
	_q("rephrase_step", _ok(_wording()))
	engine.rephrase("uno")
	assert_true(engine.busy)
	await engine.rephrase("due")
	await wait_until(func(): return not engine.busy, 2)
	assert_eq(ai.calls.count("rephrase_step"), 1)
	assert_eq(ai.rephrase_args.comment, "uno")


# --- Effort e annullamento ---


func _cancel_during(call: Callable) -> void:
	call.call()
	engine.cancel()
	for i in 4:
		await get_tree().process_frame


## Waits until the AI has received `n` calls (the last one in flight), then cancels.
func _cancel_at_call(n: int) -> void:
	var guard := 0
	while ai.calls.size() < n and guard < 30:
		await get_tree().process_frame
		guard += 1
	engine.cancel()
	for i in 4:
		await get_tree().process_frame


func _saved_text() -> String:
	return FileAccess.get_file_as_string(P)


func test_every_call_gets_the_state_effort():
	_q("outline", _ok(OUTLINE))
	_q("step_detail", _ok(_code()))
	await engine.start("voglio un personaggio", "high")
	assert_eq(engine.state.effort, "high")
	_q("code_review", _ok({"passed": false, "feedback": "no"}))
	await engine.verify()
	_q("hint", _ok({"text": "idea"}))
	await engine.hint()
	_q("solution", _ok({"explanation": "e"}))
	await engine.solution()
	_q("rephrase_step", _ok(_wording()))
	await engine.rephrase("meglio")
	_q("judge_different", _ok({"achieved": true, "feedback": ""}))
	_q("revise_outline", _ok({"steps": [{"id": "x", "title": "Nuovo", "learn": "altro"}]}))
	_q("step_detail", _ok(_observe()))
	await engine.did_differently("altro")
	assert_eq(ai.calls, ["outline", "step_detail", "code_review", "hint", "solution", "rephrase_step",
		"judge_different", "revise_outline", "step_detail"])
	for e in ai.efforts:
		assert_eq(e, "high")


func test_cancel_during_outline_keeps_everything_and_asks_no_retry():
	_q("outline", _ok(OUTLINE))
	await _cancel_during(func(): engine.start("voglio"))
	assert_signal_emitted_with_parameters(engine, "cancelled", [false])
	assert_signal_not_emitted(engine, "error")
	assert_null(engine.state)
	assert_false(engine.busy)
	assert_false(FileAccess.file_exists(P))


func test_cancel_during_first_step_detail_keeps_the_outline_and_stops():
	_q("outline", _ok(OUTLINE))
	_q("step_detail", _ok(_action()))
	engine.start("voglio")
	await _cancel_at_call(2)
	assert_signal_emitted_with_parameters(engine, "cancelled", [true])
	assert_signal_not_emitted(engine, "error")
	assert_signal_not_emitted(engine, "step_ready")
	assert_eq(ai.calls, ["outline", "step_detail"])
	assert_eq(engine.state.steps.size(), 3)
	assert_true(ProgressStore.load_state(P).state != null)
	assert_false(engine.busy)
	# Riprova: il passo senza dettaglio si chiede di nuovo.
	_q("step_detail", _ok(_action()))
	await engine.verify()
	assert_signal_emitted(engine, "step_ready")
	assert_eq(_last_step_id(), "a")


func test_cancel_during_step_calls_leaves_step_and_file_untouched():
	await _start_with(_code())
	_q("code_review", _ok({"passed": true}))
	var calls := {
		"code_review": func(): engine.verify(),
		"hint": func(): engine.hint(),
		"solution": func(): engine.solution(),
		"judge_different": func(): engine.did_differently("altro"),
		"rephrase_step": func(): engine.rephrase("meglio"),
	}
	ai.responses.clear()
	var before := _saved_text()
	var step_before := JSON.stringify(engine.state.to_dict())
	var n := 0
	for method in calls:
		await _cancel_during(calls[method])
		n += 1
		assert_signal_emit_count(engine, "cancelled", n, method)
		assert_eq(get_signal_parameters(engine, "cancelled", n - 1), [false], method)
		assert_eq(_saved_text(), before, method)
		assert_eq(JSON.stringify(engine.state.to_dict()), step_before, method)
		assert_false(engine.busy, method)
	assert_signal_not_emitted(engine, "error")
	assert_signal_not_emitted(engine, "step_reworded")


func test_cancel_during_revision_keeps_old_outline_and_does_not_advance():
	await _start_with(_action())
	_q("judge_different", _ok({"achieved": true, "feedback": ""}))
	engine.did_differently("altro")
	await _cancel_at_call(4)
	assert_signal_emitted_with_parameters(engine, "step_closed", ["done_differently"])
	assert_signal_emitted_with_parameters(engine, "cancelled", [true])
	assert_signal_not_emitted(engine, "error")
	assert_eq(ai.calls, ["outline", "step_detail", "judge_different", "revise_outline"])
	assert_eq(engine.state.steps.size(), 3)
	assert_eq(engine.state.current, 1)
	assert_false(engine.busy)
	assert_eq(ProgressStore.load_state(P).state.current, 1)


func test_cancel_when_idle_is_harmless_and_attempts_are_forwarded():
	engine.cancel()
	assert_signal_not_emitted(engine, "cancelled")
	_q("outline", _ok(OUTLINE))
	_q("step_detail", _ok(_action()))
	await engine.start("voglio")
	assert_signal_emitted_with_parameters(engine, "attempt_started", [1])
