@tool
class_name TutorConsentDialog
extends ConfirmationDialog
## Chiede il consenso all'invio del progetto ad Anthropic prima della prima
## chiamata. `answered(false)` anche se la finestra viene chiusa: nessun invio.

signal answered(accepted: bool)

const TEXT := "Per generare i tutorial, il contenuto di questo progetto (scene, script, impostazioni) viene inviato ad Anthropic tramite la tua API key. Vuoi continuare?\n\nLa scelta vale per tutti i progetti aperti con questo editor; puoi revocarla in Impostazioni."


func _init() -> void:
	title = "Invio del progetto ad Anthropic"
	dialog_text = TEXT
	dialog_autowrap = true
	min_size = Vector2i(420, 0)
	ok_button_text = "Continua"
	cancel_button_text = "No, non inviare"
	confirmed.connect(func() -> void: answered.emit(true))
	canceled.connect(func() -> void: answered.emit(false))
