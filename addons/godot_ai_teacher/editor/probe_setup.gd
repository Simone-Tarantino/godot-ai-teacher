@tool
class_name TutorProbeSetup
extends RefCounted
## L'autoload TutorGameProbe (runtime/tutor_game_probe.gd), che manda al
## pannello le immagini del gioco: il plugin lo aggiunge se manca (anche su un
## plugin già attivo) e lo toglie quando viene disattivato. Aggiungerlo scrive
## una riga in project.godot: è voluto. Se il nome è già usato da un altro
## script, quella riga non si tocca mai e la cattura del gioco non c'è.

const NAME := "TutorGameProbe"
const PATH := "res://addons/godot_ai_teacher/runtime/tutor_game_probe.gd"
## Il valore della riga in project.godot quando è nostra ("*": singleton globale).
const VALUE := "*" + PATH
const ADDED := "added"
const PRESENT := "present"
const TAKEN := "taken"
const MSG_TAKEN := "Cattura del gioco non disponibile: il nome di autoload TutorGameProbe è già usato da un altro script del progetto."


## `host`: l'EditorPlugin (add_autoload_singleton); `settings`: ProjectSettings
## o un finto con has_setting e get_setting. ADDED, PRESENT (già nostro) o TAKEN.
static func ensure(host: Object, settings: Object = null) -> String:
	match _state(settings):
		PRESENT:
			return PRESENT
		TAKEN:
			return TAKEN
	host.add_autoload_singleton(NAME, PATH)
	return ADDED


## true se l'ha tolto (solo se la riga è nostra).
static func remove(host: Object, settings: Object = null) -> bool:
	if _state(settings) != PRESENT:
		return false
	host.remove_autoload_singleton(NAME)
	return true


## "" se manca, PRESENT se è il nostro script, TAKEN se è un altro.
static func _state(settings: Object) -> String:
	var s: Object = settings if settings != null else ProjectSettings
	var key := "autoload/" + NAME
	if not s.has_setting(key):
		return ""
	return PRESENT if str(s.get_setting(key, "")) == VALUE else TAKEN
