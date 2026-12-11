@tool
class_name TutorSettings
extends RefCounted
## Plugin preferences stored in EditorSettings only (the API key is never written to project files).
## Outside the editor (unit tests) getters return defaults and setters do nothing.

const PREFIX := "godot_ai_tutor/"
const MODELS := ["claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5"]
const LEVELS := ["beginner", "programmer"]


static func _es() -> EditorSettings:
	if not Engine.is_editor_hint():
		return null
	return EditorInterface.get_editor_settings()


static func _read(key: String, default: Variant) -> Variant:
	var es := _es()
	if es == null or not es.has_setting(PREFIX + key):
		return default
	return es.get_setting(PREFIX + key)


static func _write(key: String, value: Variant) -> void:
	var es := _es()
	if es != null:
		es.set_setting(PREFIX + key, value)


static func api_key() -> String:
	return str(_read("api_key", ""))


static func set_api_key(v: String) -> void:
	_write("api_key", v)


static func model() -> String:
	return str(_read("model", MODELS[0]))


static func set_model(v: String) -> void:
	_write("model", v)


static func level() -> String:
	var v := str(_read("level", "beginner"))
	return v if v in LEVELS else "beginner"


static func set_level(v: String) -> void:
	_write("level", v)


static func consent() -> bool:
	return bool(_read("consent", false))


static func set_consent(v: bool) -> void:
	_write("consent", v)
