class_name FakeAI
extends RefCounted
## Test double for TutorAI. `responses` maps a method name to a queue of answers; `calls` records
## each method called. Every method suspends one frame before answering, like the real HTTP client.

var responses: Dictionary = {}
var calls: Array[String] = []
## Arguments of the last rephrase_step call: {"outline", "step", "comment", "snap"}.
var rephrase_args := {}


func _next(method: String) -> Dictionary:
	calls.append(method)
	await Engine.get_main_loop().process_frame
	var queue: Variant = responses.get(method, [])
	if queue is Array and not queue.is_empty():
		return queue.pop_front()
	return {"ok": false, "data": {}, "error": "no response"}


func outline(_request: String, _snap: Dictionary) -> Dictionary:
	return await _next("outline")


func step_detail(_outline: Dictionary, _step_id: String, _statuses: Dictionary, _snap: Dictionary) -> Dictionary:
	return await _next("step_detail")


func code_review(_step: Dictionary, _snap_full: Dictionary) -> Dictionary:
	return await _next("code_review")


func hint(_step: Dictionary, _level: int, _snap_full: Dictionary) -> Dictionary:
	return await _next("hint")


func solution(_step: Dictionary, _snap_ext: Dictionary) -> Dictionary:
	return await _next("solution")


func judge_different(_step: Dictionary, _description: String, _snap_full: Dictionary) -> Dictionary:
	return await _next("judge_different")


func revise_outline(_outline: Dictionary, _statuses: Dictionary, _snap: Dictionary) -> Dictionary:
	return await _next("revise_outline")


func explain(_info: Dictionary, _deep: bool) -> Dictionary:
	return await _next("explain")


func rephrase_step(outline: Dictionary, step: Dictionary, comment: String, snap: Dictionary) -> Dictionary:
	rephrase_args = {"outline": outline, "step": step.duplicate(true), "comment": comment, "snap": snap}
	return await _next("rephrase_step")
