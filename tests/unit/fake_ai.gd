class_name FakeAI
extends RefCounted
## Test double for TutorAI. `responses` maps a method name to a queue of answers; `calls` records
## each method called. Every method suspends one frame before answering, like the real HTTP client.

var responses: Dictionary = {}
var calls: Array[String] = []
## Arguments of the last rephrase_step call: {"outline", "step", "comment", "snap"}.
var rephrase_args := {}
## The effort each call was made with, in call order.
var efforts: Array[String] = []
var _pending_cancel := false
var _waiting := false

signal attempt_started(n: int)
signal used(tokens: Dictionary)
## What every call reports as used; null: nothing is reported.
var tokens: Variant = null


func _next(method: String, effort := "medium") -> Dictionary:
	calls.append(method)
	efforts.append(effort)
	_pending_cancel = false
	_waiting = true
	attempt_started.emit(1)
	await Engine.get_main_loop().process_frame
	_waiting = false
	if _pending_cancel and tokens != null:
		used.emit({})
	elif tokens != null:
		used.emit(tokens)
	if _pending_cancel:
		return {"ok": false, "data": {}, "error": "Richiesta annullata.", "cancelled": true}
	var queue: Variant = responses.get(method, [])
	if queue is Array and not queue.is_empty():
		return queue.pop_front()
	return {"ok": false, "data": {}, "error": "no response"}


## Makes the call in flight (if any) return the cancelled result.
func cancel() -> void:
	if _waiting:
		_pending_cancel = true


## The concepts the last outline call received, and the previous challenge of the last challenge call.
var known: Array = []
var previous := {}


func outline(_request: String, _snap: Dictionary, effort := "medium", the_known: Array = []) -> Dictionary:
	known = the_known
	return await _next("outline", effort)


func step_detail(_outline: Dictionary, _step_id: String, _statuses: Dictionary, _snap: Dictionary, effort := "medium") -> Dictionary:
	return await _next("step_detail", effort)


func code_review(_step: Dictionary, _snap_full: Dictionary, effort := "medium") -> Dictionary:
	return await _next("code_review", effort)


func hint(_step: Dictionary, _level: int, _snap_full: Dictionary, effort := "medium") -> Dictionary:
	return await _next("hint", effort)


func solution(_step: Dictionary, _snap_ext: Dictionary, effort := "medium") -> Dictionary:
	return await _next("solution", effort)


func judge_different(_step: Dictionary, _description: String, _snap_full: Dictionary, effort := "medium") -> Dictionary:
	return await _next("judge_different", effort)


func revise_outline(_outline: Dictionary, _statuses: Dictionary, _snap: Dictionary, effort := "medium") -> Dictionary:
	return await _next("revise_outline", effort)


func challenge(_outline: Dictionary, _statuses: Dictionary, the_previous: Dictionary, _snap_full: Dictionary, effort := "medium") -> Dictionary:
	previous = the_previous
	return await _next("challenge", effort)


func judge_challenge(_challenge: Dictionary, _snap_full: Dictionary, effort := "medium") -> Dictionary:
	return await _next("judge_challenge", effort)


func explain(_info: Dictionary, _deep: bool, effort := "medium") -> Dictionary:
	return await _next("explain", effort)


func rephrase_step(outline: Dictionary, step: Dictionary, comment: String, snap: Dictionary, effort := "medium") -> Dictionary:
	rephrase_args = {"outline": outline, "step": step.duplicate(true), "comment": comment, "snap": snap}
	return await _next("rephrase_step", effort)
