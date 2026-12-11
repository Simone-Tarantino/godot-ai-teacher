@tool
class_name TutorConsentDialog
extends ConfirmationDialog
## Chiede il consenso all'invio del progetto al fornitore del modello attivo
## prima della prima chiamata (il consenso è separato per ogni fornitore).
## `answered(false)` anche se la finestra viene chiusa: nessun invio.

signal answered(accepted: bool)

const TEXT := "Per generare i tutorial, il contenuto di questo progetto (scene, script, impostazioni) viene inviato %s tramite la tua API key. Vuoi continuare?\n\nLa scelta vale per tutti i progetti aperti con questo editor; puoi revocarla in Impostazioni."
const TITLE := "Invio del progetto %s"


func _init() -> void:
	set_provider(TutorProviders.DEFAULT)
	dialog_autowrap = true
	min_size = Vector2i(420, 0)
	ok_button_text = "Continua"
	cancel_button_text = "No, non inviare"
	confirmed.connect(func() -> void: answered.emit(true))
	canceled.connect(func() -> void: answered.emit(false))


## Nomina l'azienda del fornitore `id` (TutorProviders) nel titolo e nel testo.
func set_provider(id: String) -> void:
	var to_company := str(TutorProviders.entry(id).to_company)
	title = TITLE % to_company
	dialog_text = TEXT % to_company
