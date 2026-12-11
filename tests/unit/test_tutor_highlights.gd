extends GutTest
## TutorHighlights: quando le evidenziazioni del passo partono, si fermano e
## riprendono (pulsanti del pannello, Esc, "Cos'è questo?", nuovo tutorial fallito).

const HL := [{"target": "a", "arg": "", "text": "A"}]


class FakeRunner:
	var runs: Array = []
	var stops := 0
	var polling := false

	func run(h: Array) -> void:
		runs.append(h)
		polling = true

	func stop() -> void:
		stops += 1
		polling = false

	func is_polling() -> bool:
		return polling


class FakeDock:
	var hidden: Array = []

	func show_highlight_hidden(text := "") -> void:
		hidden.append(text)


var runner: FakeRunner
var dock: FakeDock
var hl: TutorHighlights
var explore := false
var ensured := 0


func before_each() -> void:
	runner = FakeRunner.new()
	dock = FakeDock.new()
	explore = false
	ensured = 0
	hl = TutorHighlights.new()
	hl.setup(runner, dock, func() -> bool: return explore, func() -> void: ensured += 1)


func _step() -> Dictionary:
	return {"id": "s0", "detail": {"kind": "action", "highlights": HL.duplicate(true)}}


func test_new_step_runs_its_highlights_as_a_copy() -> void:
	var step := _step()
	hl.set_step(step)
	assert_eq(runner.runs, [HL])
	assert_eq(ensured, 1, "the overlay is recreated if needed before showing")
	step.detail.highlights[0].text = "changed"
	hl.show()
	assert_eq(runner.runs[1][0].text, "A")


func test_step_without_highlights_runs_an_empty_list() -> void:
	hl.set_step({"id": "s0", "detail": {"kind": "action"}})
	assert_eq(runner.runs, [[]])


func test_explore_on_delays_the_highlights_until_resume() -> void:
	explore = true
	hl.set_step(_step())
	assert_eq(runner.runs, [])
	explore = false
	hl.resume()
	assert_eq(runner.runs, [HL])


func test_pause_and_resume_only_when_they_were_running() -> void:
	hl.set_step(_step())
	hl.pause()
	assert_eq(runner.stops, 1)
	hl.resume()
	assert_eq(runner.runs.size(), 2)
	runner.stop()
	hl.pause()
	hl.resume()
	assert_eq(runner.runs.size(), 2, "not running when paused: nothing to resume")


func test_hidden_by_the_learner_stays_hidden_after_explore() -> void:
	hl.set_step(_step())
	hl.pause()
	hl.hide()
	assert_eq(dock.hidden, [""])
	hl.resume()
	assert_eq(runner.runs.size(), 1)


func test_dismissed_with_escape_reports_the_text_and_cancels_resume() -> void:
	hl.set_step(_step())
	hl.pause()
	hl.dismissed("A")
	assert_eq(dock.hidden, ["A"])
	hl.resume()
	assert_eq(runner.runs.size(), 1)


func test_failed_start_shows_the_old_highlights_again() -> void:
	hl.set_step(_step())
	runner.stop()
	hl.start_failed()
	assert_eq(runner.runs.size(), 2)
	hl.start_failed()
	assert_eq(runner.runs.size(), 2, "already running")
	hl.clear()
	hl.start_failed()
	assert_eq(runner.runs.size(), 2, "no highlights left")


func test_clear_stops_and_forgets() -> void:
	hl.set_step(_step())
	hl.clear()
	assert_false(runner.polling)
	hl.show()
	assert_eq(runner.runs[-1], [])
