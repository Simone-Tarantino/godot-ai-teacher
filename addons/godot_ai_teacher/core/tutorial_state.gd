class_name TutorialState
extends RefCounted
## In-memory state of a tutorial: outline, per-step status, current step.

const STATUSES := ["pending", "done", "done_differently", "skipped", "seen"]
const CLOSED_STATUSES := ["done", "done_differently", "skipped", "seen"]
## Lo stato di un passo come lo legge la persona.
const STATUS_LABELS := {"pending": "Da fare", "done": "Fatto", "done_differently": "Fatto diversamente",
	"skipped": "Saltato", "seen": "Visto"}

var request: String = ""
var title: String = ""
var steps: Array[Dictionary] = []
var current: int = 0
var hint_level: int = 0
## Impegno di ragionamento scelto per questo tutorial (uno di TutorProviders.EFFORTS).
var effort: String = "medium"
## I token spesi per questo tutorial.
var usage := TokenUsage.new()


static func _make_step(s: Dictionary) -> Dictionary:
	return {
		"id": str(s.get("id", "")),
		"title": str(s.get("title", "")),
		"learn": str(s.get("learn", "")),
		"status": "pending",
		"detail": {},
	}


static func from_outline(req: String, outline: Dictionary, effort := "medium") -> TutorialState:
	var st := TutorialState.new()
	st.request = req
	st.effort = TutorProviders.normalize_effort(effort)
	st.title = str(outline.get("title", ""))
	var raw: Variant = outline.get("steps", [])
	if raw is Array:
		for s in raw:
			if s is Dictionary:
				st.steps.append(_make_step(s))
	return st


func is_finished() -> bool:
	return current >= steps.size()


func current_step() -> Dictionary:
	if is_finished():
		return {}
	return steps[current]


## Il passo `index` è già stato chiuso (fatto, saltato...): si può rivedere.
func is_closed(index: int) -> bool:
	return index >= 0 and index < mini(current, steps.size()) and CLOSED_STATUSES.has(steps[index]["status"])


## Stessa nozione del motore: un passo è dettagliato quando il dettaglio ha un `kind`.
static func has_detail(step: Dictionary) -> bool:
	var detail: Variant = step.get("detail", {})
	return detail is Dictionary and str(detail.get("kind", "")) != ""


## Lo stato `status` («Fatto», «Saltato»...) nella lingua in uso; "" se non esiste.
static func status_label(status: String) -> String:
	return TutorLang.t(STATUS_LABELS.get(status, ""))


## I testi delle evidenziazioni di un passo («Dove guardare»), senza quelli vuoti.
static func highlight_texts(step: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var detail: Variant = step.get("detail", {})
	var highlights: Variant = detail.get("highlights", []) if detail is Dictionary else []
	for h in (highlights if highlights is Array else []):
		if h is Dictionary and str(h.get("text", "")).strip_edges() != "":
			out.append(str(h.text).strip_edges())
	return out


func close_current(status: String) -> void:
	if is_finished() or not CLOSED_STATUSES.has(status):
		return
	steps[current]["status"] = status
	current += 1
	hint_level = 0


func replace_remaining(new_steps: Array) -> void:
	var keep: Array[Dictionary] = []
	for i in mini(current, steps.size()):
		keep.append(steps[i])
	for s in new_steps:
		if s is Dictionary:
			keep.append(_make_step(s))
	steps = keep


func statuses() -> Dictionary:
	var out := {}
	for s in steps:
		out[s["id"]] = s["status"]
	return out


func outline() -> Dictionary:
	var out_steps: Array = []
	for s in steps:
		out_steps.append({"id": s["id"], "title": s["title"], "learn": s["learn"]})
	return {"title": title, "steps": out_steps}


func to_dict() -> Dictionary:
	var out_steps: Array = []
	for s in steps:
		out_steps.append(s.duplicate(true))
	return {
		"request": request,
		"title": title,
		"steps": out_steps,
		"current": current,
		"hint_level": hint_level,
		"effort": effort,
		"usage": usage.to_dict(),
	}


## Accepts int or integral float (JSON round-trip); returns -1 otherwise.
static func _as_int(v: Variant) -> int:
	if typeof(v) == TYPE_INT:
		return v
	if typeof(v) == TYPE_FLOAT and is_finite(v) and v == floor(v) and absf(v) < 1.0e9:
		return int(v)
	return -1


static func from_dict(d: Variant) -> TutorialState:
	if not (d is Dictionary):
		return null
	for k in ["request", "title"]:
		if not (d.get(k) is String):
			return null
	if not (d.get("steps") is Array):
		return null
	var cur := _as_int(d.get("current"))
	var hint := _as_int(d.get("hint_level"))
	if cur < 0 or hint < 0 or hint > 3:
		return null
	var st := TutorialState.new()
	st.request = d["request"]
	st.title = d["title"]
	for s in d["steps"]:
		if not (s is Dictionary):
			return null
		for k in ["id", "title", "status"]:
			if not (s.get(k) is String):
				return null
		if not STATUSES.has(s["status"]):
			return null
		var detail: Variant = s.get("detail", {})
		if not (detail is Dictionary):
			return null
		st.steps.append({
			"id": s["id"],
			"title": s["title"],
			"learn": str(s.get("learn", "")),
			"status": s["status"],
			"detail": (detail as Dictionary).duplicate(true),
		})
	if cur > st.steps.size():
		return null
	st.current = cur
	st.hint_level = hint
	st.effort = TutorProviders.normalize_effort(str(d.get("effort", "medium")))
	st.usage = TokenUsage.from_dict(d.get("usage"), true)  # Un tutorial salvato ha già fatto richieste.
	return st
