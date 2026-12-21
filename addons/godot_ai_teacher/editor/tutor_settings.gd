@tool
class_name TutorSettings
extends RefCounted
## Plugin preferences stored in EditorSettings only (the API key is never written to project files).
## Outside the editor (unit tests) getters return defaults and setters do nothing.
## API key, model and consent are kept per provider (TutorProviders); `api_key()`, `model()` and
## `consent()` are those of the active one. Anthropic uses the plain names (`api_key`, `model`,
## `consent_v2`), the others `<provider>/<name>`.

const PREFIX := "godot_ai_teacher/"
const MODELS := TutorProviders.ANTHROPIC_MODELS
const LEVELS := ["beginner", "programmer"]
## Changes when what the plugin sends grows beyond what the old consent said: everyone is asked
## again, once. "consent" (the first name) did not mention the concepts learned in other projects.
const CONSENT := "consent_v2"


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


static func provider() -> String:
	var v := str(_read("provider", TutorProviders.DEFAULT))
	return v if TutorProviders.has(v) else TutorProviders.DEFAULT


static func set_provider(v: String) -> void:
	_write("provider", v)


## The EditorSettings name (after PREFIX) of a per-provider value.
static func setting_name(p: String, name: String) -> String:
	return name if p == TutorProviders.DEFAULT else p + "/" + name


static func api_key_of(p: String) -> String:
	return str(_read(setting_name(p, "api_key"), ""))


static func set_api_key_of(p: String, v: String) -> void:
	_write(setting_name(p, "api_key"), v)


## Empty or missing: the provider's first suggested model.
static func model_of(p: String) -> String:
	var v := str(_read(setting_name(p, "model"), "")).strip_edges()
	return v if v != "" else TutorProviders.default_model(p)


static func set_model_of(p: String, v: String) -> void:
	_write(setting_name(p, "model"), v)


static func consent_of(p: String) -> bool:
	return bool(_read(setting_name(p, CONSENT), false))


static func set_consent_of(p: String, v: bool) -> void:
	_write(setting_name(p, CONSENT), v)


## Writes only the values that differ from the stored ones: a provider never configured leaves
## no empty entries in EditorSettings.
static func save_provider(p: String, values: Dictionary) -> void:
	var key := str(values.get("api_key", ""))
	if key != api_key_of(p):
		set_api_key_of(p, key)
	var m := str(values.get("model", ""))
	if m != "" and m != model_of(p):
		set_model_of(p, m)
	var c := bool(values.get("consent", false))
	if c != consent_of(p):
		set_consent_of(p, c)


static func api_key() -> String:
	return api_key_of(provider())


static func set_api_key(v: String) -> void:
	set_api_key_of(provider(), v)


static func model() -> String:
	return model_of(provider())


static func set_model(v: String) -> void:
	set_model_of(provider(), v)


static func level() -> String:
	var v := str(_read("level", "beginner"))
	return v if v in LEVELS else "beginner"


static func set_level(v: String) -> void:
	_write("level", v)


## La lingua del plugin: TutorLang.AUTO o una di TutorLang.LANGUAGES.
static func language() -> String:
	var v := str(_read("language", TutorLang.AUTO))
	return v if TutorLang.LANGUAGES.has(v) else TutorLang.AUTO


## Scrive solo se cambia: chi non l'ha mai scelta non si ritrova una voce nelle impostazioni.
static func set_language(v: String) -> void:
	if v != language():
		_write("language", v)


## La finestra di «Chiedi al tutor» (TutorAskWindow): posizione e dimensione da
## intera (Rect2i vuoto se mai salvata) e se era compatta.
static func ask_window_rect() -> Rect2i:
	var v: Variant = _read("ask_window/rect", Rect2i())
	return v if v is Rect2i else Rect2i()


static func ask_window_compact() -> bool:
	return bool(_read("ask_window/compact", false))


## Scrive solo ciò che è cambiato (la si chiama anche ogni secondo).
static func set_ask_window(rect: Rect2i, compact: bool) -> void:
	if rect.size.x > 0 and rect.size.y > 0 and rect != ask_window_rect():
		_write("ask_window/rect", rect)
	if compact != ask_window_compact():
		_write("ask_window/compact", compact)


static func consent() -> bool:
	return consent_of(provider())


static func set_consent(v: bool) -> void:
	set_consent_of(provider(), v)
