class_name TutorChecks
extends RefCounted
## Deterministic checks of a tutorial step's goal against the lightweight project snapshot.
## `run` never errors: anything missing or invalid yields passed = false with a message.


static func run(check: Dictionary, snap: Dictionary, read_property: Callable) -> Dictionary:
	match str(check.get("type", "")):
		"node_exists":
			return _node_exists(check, snap)
		"script_attached":
			return _script_attached(check, snap)
		"input_action_exists":
			return _input_action_exists(check, snap)
		"property_equals":
			return _property_equals(check, snap, read_property)
		"file_exists":
			return _file_exists(check, snap)
		"scene_saved":
			return _scene_saved(snap)
		"game_ran":
			if snap.get("game_ran", false) == true:
				return _ok(TutorLang.t("Il gioco è stato avviato."))
			return _fail(TutorLang.t("Non hai ancora avviato il gioco: premi il pulsante Play."))
		"ai_code", "manual_seen":
			return _fail(TutorLang.t("Questo passo non si può verificare automaticamente."))
		_:
			return _fail(TutorLang.t("Tipo di verifica sconosciuto."))


const MSG_INVALID_CHECK := "Questa verifica non è valida: usa «L'ho fatto diversamente» o «Salta passo»."
const _NUM := "[-+]?(?:\\d+\\.?\\d*|\\.\\d+)(?:[eE][-+]?\\d+)?"
const _STR := "&?\"(?:[^\"\\\\]|\\\\.)*\""
const _CTORS := "Vector2i?|Vector3i?|Vector4i?|Color|Rect2i?"
const VALUE_TYPES := [TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME,
	TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_VECTOR4, TYPE_VECTOR4I,
	TYPE_COLOR, TYPE_RECT2, TYPE_RECT2I]


## Parses the `value` of a property_equals check, written by the model. Only plain literals are
## accepted (null, true/false, numbers, quoted strings, Vector*/Color/Rect2 with numbers), so
## str_to_var never sees Object(...) or Resource(...) and cannot construct or load anything.
## Returns {"ok": bool, "value": Variant}; value is null when ok is false.
static func parse_value(text: String) -> Dictionary:
	var literal := RegEx.create_from_string("^\\s*(?:null|true|false|%s|%s|(?:%s)\\(\\s*%s(?:\\s*,\\s*%s)*\\s*\\))\\s*$"
		% [_NUM, _STR, _CTORS, _NUM, _NUM])
	if literal.search(text) == null:
		return {"ok": false, "value": null}
	var value: Variant = str_to_var(text.strip_edges())
	if typeof(value) not in VALUE_TYPES or (value == null and text.strip_edges() != "null"):
		return {"ok": false, "value": null}
	return {"ok": true, "value": value}


static func _ok(message: String) -> Dictionary:
	return {"passed": true, "message": message}


static func _fail(message: String) -> Dictionary:
	return {"passed": false, "message": message}


static func _root(snap: Dictionary) -> Variant:
	var scene: Variant = snap.get("scene", null)
	if not (scene is Dictionary):
		return null
	var root: Variant = scene.get("root", null)
	return root if root is Dictionary else null


## Depth-first search; `pred` is called with (node, parent) where parent is null for the root.
static func _find(node: Dictionary, pred: Callable, parent: Variant = null) -> Variant:
	if pred.call(node, parent):
		return node
	var children: Variant = node.get("children", [])
	if children is Array:
		for child in children:
			if child is Dictionary:
				var found: Variant = _find(child, pred, node)
				if found != null:
					return found
	return null


static func _type_matches(node_type: String, wanted: String) -> bool:
	return node_type == wanted or (ClassDB.class_exists(node_type) and ClassDB.is_parent_class(node_type, wanted))


static func _node_exists(check: Dictionary, snap: Dictionary) -> Dictionary:
	var root: Variant = _root(snap)
	if root == null:
		return _fail(TutorLang.t("Non c'è nessuna scena aperta: creane o aprine una."))
	var node_type := str(check.get("node_type", ""))
	var node_name := str(check.get("node_name", ""))
	var parent_type := str(check.get("parent_type", ""))
	var pred := func(node: Dictionary, parent: Variant) -> bool:
		if node_type != "" and not _type_matches(str(node.get("type", "")), node_type):
			return false
		if node_name != "" and str(node.get("name", "")) != node_name:
			return false
		if parent_type != "":
			if not (parent is Dictionary) or not _type_matches(str(parent.get("type", "")), parent_type):
				return false
		return true
	if _find(root, pred) != null:
		return _ok(TutorLang.t("Il nodo c'è."))
	var what := TutorLang.message("un nodo %s", [node_type]) if node_type != "" else TutorLang.t("un nodo")
	if node_name != "":
		what = TutorLang.message("%s chiamato «%s»", [what, node_name])
	if parent_type != "":
		what = TutorLang.message("%s dentro un nodo %s", [what, parent_type])
	return _fail(TutorLang.message("Nella scena manca %s.", [what]))


static func _script_attached(check: Dictionary, snap: Dictionary) -> Dictionary:
	var root: Variant = _root(snap)
	if root == null:
		return _fail(TutorLang.t("Non c'è nessuna scena aperta: creane o aprine una."))
	var node_name := str(check.get("node_name", ""))
	var node: Variant = _find(root, func(n: Dictionary, _p) -> bool: return str(n.get("name", "")) == node_name)
	if node == null:
		return _fail(TutorLang.message("Nella scena non c'è nessun nodo chiamato «%s».", [node_name]))
	if str(node.get("script", "")) == "":
		return _fail(TutorLang.message("Il nodo «%s» non ha ancora uno script allegato.", [node_name]))
	return _ok(TutorLang.t("Lo script è allegato."))


static func _input_action_exists(check: Dictionary, snap: Dictionary) -> Dictionary:
	var action := str(check.get("action", ""))
	var actions: Variant = snap.get("input_actions", {})
	if not (actions is Dictionary) or not actions.has(action):
		return _fail(TutorLang.message("Nella Input Map non c'è ancora l'azione «%s».", [action]))
	if int(actions[action]) < 1:
		return _fail(TutorLang.message("L'azione «%s» esiste ma non ha ancora nessun tasto assegnato.", [action]))
	return _ok(TutorLang.t("L'azione c'è."))


static func _property_equals(check: Dictionary, snap: Dictionary, read_property: Callable) -> Dictionary:
	var node_name := str(check.get("node_name", ""))
	var property := str(check.get("property", ""))
	if _root(snap) == null:
		return _fail(TutorLang.t("Non c'è nessuna scena aperta: creane o aprine una."))
	if not read_property.is_valid():
		return _fail(TutorLang.t("Non riesco a leggere le proprietà dei nodi in questo momento."))
	var parsed := parse_value(str(check.get("value", "")))
	if not parsed.ok:
		# Difetto del passo prodotto dal tutor, non della persona.
		return _fail(TutorLang.t(MSG_INVALID_CHECK))
	var expected: Variant = parsed.value
	var actual: Variant = read_property.call(node_name, property)
	if actual == null:
		return _fail(TutorLang.message("Non trovo la proprietà «%s» sul nodo «%s».", [property, node_name]))
	if not _values_match(actual, expected):
		return _fail(TutorLang.message("La proprietà «%s» di «%s» non ha ancora il valore richiesto.", [property, node_name]))
	return _ok(TutorLang.t("La proprietà ha il valore giusto."))


## Tolerant comparison: int/float interchangeable, approx for floats and vectors, String ~ StringName.
static func _values_match(a: Variant, b: Variant) -> bool:
	var num := [TYPE_INT, TYPE_FLOAT]
	var txt := [TYPE_STRING, TYPE_STRING_NAME]
	var ta := typeof(a)
	var tb := typeof(b)
	if ta in num and tb in num:
		return is_equal_approx(float(a), float(b))
	if ta in txt and tb in txt:
		return str(a) == str(b)
	if ta == tb:
		if ta in [TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR4, TYPE_COLOR, TYPE_RECT2, TYPE_QUATERNION, TYPE_PLANE]:
			return a.is_equal_approx(b)
		return a == b
	# Vector2 vs Vector2i, Vector3 vs Vector3i, Vector4 vs Vector4i
	var pairs := {TYPE_VECTOR2: TYPE_VECTOR2I, TYPE_VECTOR3: TYPE_VECTOR3I, TYPE_VECTOR4: TYPE_VECTOR4I}
	for f in pairs:
		if (ta == f and tb == pairs[f]) or (tb == f and ta == pairs[f]):
			var fa: Variant = a if ta == f else b
			var ia: Variant = b if ta == f else a
			return fa.is_equal_approx(type_convert(ia, f))
	return false


static func _file_exists(check: Dictionary, snap: Dictionary) -> Dictionary:
	var path := str(check.get("path", ""))
	var files: Variant = snap.get("files", [])
	if files is Array and path in files:
		return _ok(TutorLang.t("Il file c'è."))
	return _fail(TutorLang.message("Il file %s non esiste ancora.", [path]))


static func _scene_saved(snap: Dictionary) -> Dictionary:
	var scene: Variant = snap.get("scene", null)
	var path := str(scene.get("path", "")) if scene is Dictionary else ""
	var files: Variant = snap.get("files", [])
	if path != "" and files is Array and path in files:
		return _ok(TutorLang.t("La scena è salvata."))
	return _fail(TutorLang.t("La scena non è ancora salvata: premi Ctrl+S (Cmd+S su Mac)."))
