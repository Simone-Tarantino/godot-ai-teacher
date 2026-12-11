extends GutTest
const P := "user://state_test/progress.json"
func _state() -> TutorialState:
	return TutorialState.from_outline("req", {"title": "T", "steps": [
		{"id": "a", "title": "A", "learn": ""}, {"id": "b", "title": "B", "learn": ""}, {"id": "c", "title": "C", "learn": ""}]})

func after_all() -> void:
	ProgressStore.clear(P)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P.get_base_dir().path_join(".gdignore")))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(P.get_base_dir()))

func test_close_advances_and_resets_hint():
	var s := _state(); s.hint_level = 2; s.close_current("done")
	assert_eq(s.current, 1); assert_eq(s.hint_level, 0); assert_eq(s.steps[0].status, "done")
func test_finishes_after_last_step():
	var s := _state()
	for st in ["done", "skipped", "seen"]: s.close_current(st)
	assert_true(s.is_finished()); assert_eq(s.current_step(), {})
func test_replace_remaining_keeps_closed_steps():
	var s := _state(); s.close_current("done_differently")
	s.replace_remaining([{"id": "x", "title": "X", "learn": ""}])
	assert_eq(s.steps.size(), 2); assert_eq(s.steps[0].id, "a"); assert_eq(s.steps[1].status, "pending"); assert_eq(s.current, 1)
func test_round_trip_through_store():
	var s := _state(); s.close_current("done"); s.steps[1].detail = {"kind": "action"}
	ProgressStore.save(s, P)
	var r := ProgressStore.load_state(P)
	assert_false(r.corrupt); assert_eq(r.state.to_dict(), s.to_dict())
func test_missing_file_is_not_corrupt():
	ProgressStore.clear(P); var r := ProgressStore.load_state(P)
	assert_null(r.state); assert_false(r.corrupt)
func test_corrupt_or_wrong_shape_file():
	for content in ["{not json", '{"steps": "no"}']:
		DirAccess.make_dir_recursive_absolute(P.get_base_dir())
		var f := FileAccess.open(P, FileAccess.WRITE); f.store_string(content); f.close()
		var r := ProgressStore.load_state(P)
		assert_null(r.state); assert_true(r.corrupt)

func test_close_finished_is_noop():
	var s := _state()
	for st in ["done", "done", "done"]: s.close_current(st)
	var before := s.to_dict()
	s.close_current("skipped")
	assert_eq(s.to_dict(), before)
func test_close_rejects_pending_and_unknown():
	var s := _state()
	s.close_current("pending"); s.close_current("bogus")
	assert_eq(s.current, 0); assert_eq(s.steps[0].status, "pending")
func test_replace_remaining_builds_pending_with_empty_detail():
	var s := _state(); s.steps[0].detail = {"k": 1}
	s.replace_remaining([{"id": "x", "title": "X", "learn": "L"}, {"id": "y", "title": "Y", "learn": ""}])
	assert_eq(s.steps.size(), 2)
	assert_eq(s.steps[0].status, "pending"); assert_eq(s.steps[0].detail, {})
	assert_eq(s.steps[0].learn, "L")
func test_statuses_and_outline():
	var s := _state(); s.close_current("seen")
	assert_eq(s.statuses(), {"a": "seen", "b": "pending", "c": "pending"})
	assert_eq(s.outline().title, "T"); assert_eq(s.outline().steps.size(), 3)
func test_from_dict_accepts_float_numbers():
	var d := _state().to_dict(); d["current"] = 1.0; d["hint_level"] = 2.0
	var s := TutorialState.from_dict(d)
	assert_not_null(s); assert_typeof(s.current, TYPE_INT); assert_eq(s.current, 1); assert_eq(s.hint_level, 2)
func test_from_dict_accepts_current_equal_to_size():
	var d := _state().to_dict(); d["current"] = 3
	assert_true(TutorialState.from_dict(d).is_finished())
func test_from_dict_rejects_malformed():
	var good := _state().to_dict()
	var bad: Array = []
	var d := good.duplicate(true); d["current"] = 4; bad.append(d)
	d = good.duplicate(true); d["current"] = -1; bad.append(d)
	d = good.duplicate(true); d["current"] = 1.5; bad.append(d)
	d = good.duplicate(true); d["hint_level"] = 4; bad.append(d)
	d = good.duplicate(true); d["hint_level"] = -1; bad.append(d)
	d = good.duplicate(true); d["steps"][0]["status"] = "weird"; bad.append(d)
	d = good.duplicate(true); d["steps"][0] = "str"; bad.append(d)
	d = good.duplicate(true); d["steps"][0].erase("id"); bad.append(d)
	d = good.duplicate(true); d["steps"][0].erase("title"); bad.append(d)
	d = good.duplicate(true); d["steps"][0].erase("status"); bad.append(d)
	d = good.duplicate(true); d["steps"][0]["id"] = 5; bad.append(d)
	d = good.duplicate(true); d.erase("request"); bad.append(d)
	d = good.duplicate(true); d["title"] = 3; bad.append(d)
	d = good.duplicate(true); d["current"] = "1"; bad.append(d)
	for x in bad:
		assert_null(TutorialState.from_dict(x))
func test_non_dictionary_json_is_corrupt():
	DirAccess.make_dir_recursive_absolute(P.get_base_dir())
	var f := FileAccess.open(P, FileAccess.WRITE); f.store_string("[1,2]"); f.close()
	var r := ProgressStore.load_state(P)
	assert_null(r.state); assert_true(r.corrupt)
func test_save_leaves_no_temp_and_writes_gdignore():
	ProgressStore.save(_state(), P)
	assert_true(FileAccess.file_exists(P))
	assert_true(FileAccess.file_exists(P.get_base_dir().path_join(".gdignore")))
	assert_false(FileAccess.file_exists(P + ".tmp"))
func test_clear_missing_does_not_crash():
	ProgressStore.clear("user://state_test/nope/progress.json")
	assert_true(true)
