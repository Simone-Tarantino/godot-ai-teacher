class_name TutorialEngine
extends Node
## Drives a tutorial: asks the AI for the outline and for each step's detail, verifies steps on the
## project, saves progress. It never does the work for the learner and never writes project files:
## its only write is the progress file at `store_path`, through ProgressStore.
## Every public method is awaitable and is ignored while `busy`.

const MSG_OBSERVE := "Quando hai guardato, premi \"Ho visto\"."
const MSG_REVISE_FAILED := "Non sono riuscito ad aggiornare la scaletta; continuo con quella attuale."
const MSG_CORRUPT := "L'avanzamento salvato non era leggibile: si riparte da zero."
const MSG_OMITTED := "Questi file non sono stati inviati al modello: %s."
const MSG_UNKNOWN_ERROR := "Errore sconosciuto."
const MSG_SAVE_FAILED := "Non riesco a salvare i progressi: %s (%s). Puoi continuare, ma se chiudi Godot l'avanzamento recente andrà perso."
const OMITTED_REASONS := {"too_large": "troppo grande", "total_limit": "oltre il limite totale"}

signal busy_changed(busy: bool)
signal outline_changed(state: TutorialState)
## `step` is the state's step Dictionary: {"id", "title", "learn", "status", "detail"}, where
## `detail` is the AI's detailed step {explanation, kind, highlights, check, code}.
signal step_ready(step: Dictionary)
## The current step's `explanation` and `instructions` were rewritten (rephrase); the rest of its
## detail (kind, check, highlights, code) and the tutorial's state are unchanged.
signal step_reworded(step: Dictionary)
signal step_closed(status: String)
signal feedback(text: String)
signal hint_ready(level: int, text: String)
signal solution_ready(data: Dictionary)
signal error(message: String)
signal finished()
signal notice(text: String)
## The request in flight was cancelled; `retry` is true when the current step still lacks its detail.
signal cancelled(retry: bool)
## Forwarded from the AI: a (re)attempt of the request in flight began.
signal attempt_started(n: int)
## The tokens spent on the tutorial in `state` changed.
signal usage_changed(usage: TokenUsage)
## The optional exercise after a finished tutorial: {title, goal, done_when}.
signal challenge_ready(challenge: Dictionary)
signal challenge_judged(text: String, passed: bool)

var state: TutorialState
var busy := false
## The challenge proposed after the tutorial in `state` ({} if none); in memory only.
var challenge := {}
## LearnerMemory, or null: nothing is remembered nor sent.
var memory: LearnerMemory = null

var _ai
var _snap
var _store_path := ProgressStore.DEFAULT_PATH
# A failed save is reported once, until a save succeeds again.
var _save_failure_reported := false
# Where the request in flight counts its tokens: the state's usage, or a new tutorial's until its outline arrives.
var _counting: TokenUsage = null
var _usage_unsaved := false


## ai: TutorAI or anything with the same awaitable methods.
## snapshot: object with light(), full(first_script), extended(first_script), read_property(n, p),
## reset_game_ran().
func setup(ai, snapshot, store_path := ProgressStore.DEFAULT_PATH) -> void:
	_ai = ai
	_snap = snapshot
	_store_path = store_path
	if _ai.has_signal("attempt_started") and not _ai.is_connected("attempt_started", _on_attempt_started):
		_ai.connect("attempt_started", _on_attempt_started)
	if _ai.has_signal("used") and not _ai.is_connected("used", _on_used):
		_ai.connect("used", _on_used)


# --- Public actions ---


func start(request: String, effort := "medium") -> void:
	if busy or request.strip_edges() == "":
		return
	await _run(_do_start.bind(request, effort))


## Cancels the request in flight (no-op when idle): the chain of requests stops.
func cancel() -> void:
	if busy and _ai != null and _ai.has_method("cancel"):
		_ai.cancel()


## Restores saved progress. Returns true when a tutorial was restored.
func resume() -> bool:
	if busy:
		return false
	var loaded := ProgressStore.load_state(_store_path)
	if loaded.corrupt:
		ProgressStore.clear(_store_path)
		notice.emit(TutorLang.t(MSG_CORRUPT))
		return false
	if loaded.state == null:
		return false
	state = loaded.state
	outline_changed.emit(state)
	if state.is_finished():
		_finish()
	elif _kind() == "":
		await _run(_detail_current)
	else:
		_open_step(state.current_step())
	return true


## Cheap; called every second. Closes an `action` step whose check passes, silently otherwise.
func tick() -> void:
	if busy or not _active() or _kind() != "action" or not _check().passed:
		return
	await _run(_close.bind("done", false))


func verify() -> void:
	if busy or not _active():
		return
	await _run(_do_verify)


func observed() -> void:
	if busy or not _active() or _kind() != "observe":
		return
	await _run(_close.bind("seen", false))


func did_differently(description: String) -> void:
	if busy or not _active():
		return
	await _run(_do_did_differently.bind(description))


func skip() -> void:
	if busy or not _active():
		return
	await _run(_close.bind("skipped", true))


func hint() -> void:
	if busy or not _active() or _kind() != "code":
		return
	await _run(_do_hint)


func solution() -> void:
	if busy or not _active() or _kind() != "code":
		return
	await _run(_do_solution)


## Asks for the current step in clearer words, with the learner's (optional) comment.
func rephrase(comment: String) -> void:
	if busy or not _active() or _kind() == "":
		return
	await _run(_do_rephrase.bind(comment))


## Only after the tutorial is finished: a small exercise on what it taught; again, for another one.
func propose_challenge() -> void:
	if busy or state == null or not state.is_finished():
		return
	await _run(_do_propose_challenge)


func verify_challenge() -> void:
	if busy or challenge.is_empty() or state == null or not state.is_finished():
		return
	await _run(_do_verify_challenge)


# --- Bodies run under busy ---


func _do_start(request: String, effort: String) -> void:
	var spent := TokenUsage.new()
	_counting = spent
	var result: Variant = await _ai.outline(request, _snap.light(), TutorProviders.normalize_effort(effort),
		memory.concepts() if memory != null else [])
	_counting = null
	var data: Variant = _unwrap(result, false)
	if data == null:
		return
	state = TutorialState.from_outline(request, data, effort)
	state.usage = spent
	challenge = {}
	_save()
	outline_changed.emit(state)
	await _advance()


func _do_verify() -> void:
	var step := state.current_step()
	match _kind():
		"":
			await _detail_current()
		"action":
			var result := _check()
			if result.passed:
				await _close("done", false)
			else:
				feedback.emit(result.message)
		"code":
			var check: Variant = step.get("detail", {}).get("check", {})
			var pre := TutorChecks.code_precheck(check if check is Dictionary else {}, _snap.read_script_source)
			if not pre.passed:
				feedback.emit(pre.message)
				return
			var data: Variant = _unwrap(await _ai.code_review(step, _full(), state.effort))
			if data == null:
				return
			if data.get("passed") == true:
				await _close("done", false)
			else:
				feedback.emit(str(data.get("feedback", "")))
		"observe":
			feedback.emit(TutorLang.t(MSG_OBSERVE))


func _do_did_differently(description: String) -> void:
	var data: Variant = _unwrap(await _ai.judge_different(state.current_step(), description, _full(), state.effort))
	if data == null:
		return
	if data.get("achieved") == true:
		await _close("done_differently", true)
	else:
		feedback.emit(str(data.get("feedback", "")))


func _do_hint() -> void:
	var level := mini(state.hint_level + 1, 3)
	var data: Variant = _unwrap(await _ai.hint(state.current_step(), level, _full(), state.effort))
	if data == null:
		return
	state.hint_level = level
	_save()
	hint_ready.emit(level, str(data.get("text", "")))


func _do_solution() -> void:
	var ext: Dictionary = _snap.extended(_script_path())
	_report_omitted(ext)
	var data: Variant = _unwrap(await _ai.solution(state.current_step(), ext, state.effort))
	if data != null:
		solution_ready.emit(data)


## Only the wording changes: the step must keep verifying the same thing.
func _do_rephrase(comment: String) -> void:
	var step := state.current_step()
	var data: Variant = _unwrap(await _ai.rephrase_step(state.outline(), step, comment, _snap.light(), state.effort))
	if data == null:
		return
	if not StepSchema.validate_wording(data).is_empty():
		error.emit(TutorLang.t(TutorAI.ERR_INVALID))
		return
	step.detail["explanation"] = data.explanation
	step.detail["instructions"] = (data.instructions as Array).duplicate()
	_save()
	step_reworded.emit(step)


func _do_propose_challenge() -> void:
	var data: Variant = _unwrap(await _ai.challenge(state.outline(), state.statuses(), challenge, _full(), state.effort))
	if data != null:
		challenge = data
		challenge_ready.emit(data)


func _do_verify_challenge() -> void:
	var data: Variant = _unwrap(await _ai.judge_challenge(challenge, _full(), state.effort))
	if data != null:
		challenge_judged.emit(str(data.get("feedback", "")), data.get("achieved") == true)


# --- Helpers ---


## Snapshot with the scripts, the current step's script first; omitted files become a notice.
func _full() -> Dictionary:
	var snap: Dictionary = _snap.full(_script_path())
	_report_omitted(snap)
	return snap


func _script_path() -> String:
	var detail: Variant = state.current_step().get("detail", {})
	var code: Variant = detail.get("code", {}) if detail is Dictionary else {}
	return str(code.get("script_path", "")) if code is Dictionary else ""


func _report_omitted(snap: Dictionary) -> void:
	var omitted: Variant = snap.get("omitted", [])
	if not (omitted is Array) or omitted.is_empty():
		return
	var names: Array[String] = []
	for o in omitted:
		var reason := str(o.get("reason", "")) if o is Dictionary else ""
		var path := str(o.get("path", "")) if o is Dictionary else str(o)
		names.append(TutorLang.message("%s (%s)", [path, TutorLang.t(OMITTED_REASONS[reason])]) if OMITTED_REASONS.has(reason) else path)
	notice.emit(TutorLang.message(MSG_OMITTED, [names]))


## Runs `body` with busy set; busy is reset whatever path the body takes.
func _run(body: Callable) -> void:
	_set_busy(true)
	await body.call()
	if _usage_unsaved and _active():
		_save()
	_set_busy(false)


func _set_busy(value: bool) -> void:
	if busy != value:
		busy = value
		busy_changed.emit(value)


## Returns the call's data, or null. On failure the unchanged state is saved and `error` emitted;
## a cancelled call saves nothing and emits `cancelled` instead (`can_retry`: false for the outline).
func _unwrap(result: Variant, can_retry := true) -> Variant:
	if result is Dictionary and result.get("ok") == true and result.get("data") is Dictionary:
		return result["data"]
	if result is Dictionary and result.get("cancelled") == true:
		cancelled.emit(can_retry and _active() and not TutorialState.has_detail(state.current_step()))
		return null
	if _active():  # A finished tutorial has no progress file any more.
		_save()
	var message := str(result.get("error", "")) if result is Dictionary else ""
	error.emit(message if message != "" else TutorLang.t(MSG_UNKNOWN_ERROR))
	return null


## Closes the current step, revises the rest of the outline if asked (and if any is left),
## then details the next step or finishes.
func _close(status: String, revise: bool) -> void:
	if memory != null and status != "skipped":
		memory.add(str(state.current_step().get("learn", "")))
	state.close_current(status)
	_save()
	step_closed.emit(status)
	if revise and not state.is_finished():
		var result: Variant = await _ai.revise_outline(state.outline(), state.statuses(), _snap.light(), state.effort)
		if result is Dictionary and result.get("cancelled") == true:
			# The step is already closed and saved; the old outline stays and the next step waits for a retry.
			cancelled.emit(true)
			return
		var data: Variant = result.get("data") if result is Dictionary and result.get("ok") == true else null
		# No steps left would end the tutorial as "completato" without a word: treat it as a failure.
		if data is Dictionary and data.get("steps") is Array and not data.steps.is_empty():
			state.replace_remaining(data.steps)
			_save()
			outline_changed.emit(state)
		else:
			notice.emit(TutorLang.t(MSG_REVISE_FAILED))
	await _advance()


func _advance() -> void:
	if state.is_finished():
		_finish()
	else:
		await _detail_current()


## Asks the AI to detail the current step; on success stores it, saves and emits step_ready.
func _detail_current() -> void:
	var step := state.current_step()
	var data: Variant = _unwrap(await _ai.step_detail(state.outline(), step.id, state.statuses(), _snap.light(), state.effort))
	if data == null:
		return
	step["detail"] = data
	_save()
	_open_step(step)


## The step becomes visible now: a `game_ran` check counts only a start seen from here on.
func _open_step(step: Dictionary) -> void:
	_snap.reset_game_ran()
	step_ready.emit(step)


func _finish() -> void:
	ProgressStore.clear(_store_path)
	finished.emit()


## Saving never blocks the tutorial: a failure becomes one notice.
func _save() -> void:
	_usage_unsaved = false
	var err := ProgressStore.save(state, _store_path)
	if err == OK:
		_save_failure_reported = false
	elif not _save_failure_reported:
		_save_failure_reported = true
		notice.emit(TutorLang.message(MSG_SAVE_FAILED, [error_string(err), ProjectSettings.globalize_path(_store_path)]))


func _on_attempt_started(n: int) -> void:
	attempt_started.emit(n)


func _on_used(tokens: Dictionary) -> void:
	if _counting != null:
		_counting.add(tokens)
	elif state != null:
		state.usage.add(tokens)
		_usage_unsaved = true
		usage_changed.emit(state.usage)


func _active() -> bool:
	return state != null and not state.is_finished()


## Kind of the current step's detail, "" when not detailed yet.
func _kind() -> String:
	var detail: Variant = state.current_step().get("detail", {})
	return str(detail.get("kind", "")) if detail is Dictionary else ""


func _check() -> Dictionary:
	var check: Variant = state.current_step().detail.get("check", {})
	return TutorChecks.run(check if check is Dictionary else {}, _snap.light(), _snap.read_property)
