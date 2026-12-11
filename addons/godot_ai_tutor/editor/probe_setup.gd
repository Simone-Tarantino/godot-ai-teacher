@tool
class_name TutorProbeSetup
extends RefCounted
## L'autoload TutorGameProbe (runtime/tutor_game_probe.gd), che manda al
## pannello le immagini del gioco: il plugin lo aggiunge se manca (anche su un
## plugin già attivo) e lo toglie quando viene disattivato. Aggiungerlo scrive
## una riga in project.godot: è voluto.

const NAME := "TutorGameProbe"
const PATH := "res://addons/godot_ai_tutor/runtime/tutor_game_probe.gd"


## `host`: l'EditorPlugin (add_autoload_singleton); `settings`: ProjectSettings
## o un finto con has_setting. true se l'ha aggiunto.
static func ensure(host: Object, settings: Object = null) -> bool:
	if _present(settings):
		return false
	host.add_autoload_singleton(NAME, PATH)
	return true


## true se l'ha tolto.
static func remove(host: Object, settings: Object = null) -> bool:
	if not _present(settings):
		return false
	host.remove_autoload_singleton(NAME)
	return true


static func _present(settings: Object) -> bool:
	var s: Object = settings if settings != null else ProjectSettings
	return s.has_setting("autoload/" + NAME)
