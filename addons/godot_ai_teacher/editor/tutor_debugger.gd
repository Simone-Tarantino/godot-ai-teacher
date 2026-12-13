@tool
class_name TutorDebugger
extends EditorDebuggerPlugin
## Il lato editor del canale con lo script nel gioco (TutorGameProbe): riceve i
## messaggi con prefisso TutorCapture.CAPTURE e li passa a TutorCapture, e
## manda le richieste di cattura alla sessione di debug attiva.

var capture: TutorCapture


func _has_capture(prefix: String) -> bool:
	return prefix == TutorCapture.CAPTURE


func _capture(message: String, data: Array, _session_id: int) -> bool:
	if is_instance_valid(capture):
		capture.on_game_message(message.trim_prefix(TutorCapture.CAPTURE + ":"), data)
	return true


func _setup_session(session_id: int) -> void:
	var session := get_session(session_id)
	if session == null:
		return
	session.started.connect(func() -> void:
		if is_instance_valid(capture):
			capture.game_started())
	session.stopped.connect(func() -> void:
		if is_instance_valid(capture):
			capture.game_stopped())


## Manda `name` (senza prefisso) alla prima sessione attiva; false se il gioco non gira.
func send(name: String, data: Array) -> bool:
	for s in get_sessions():
		if s is EditorDebuggerSession and (s as EditorDebuggerSession).is_active():
			(s as EditorDebuggerSession).send_message(TutorCapture.CAPTURE + ":" + name, data)
			return true
	return false
