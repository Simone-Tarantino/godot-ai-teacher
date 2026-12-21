@tool
class_name TutorConsentDialog
extends ConfirmationDialog
## Chiede il consenso all'invio del progetto, delle conversazioni di «Chiedi al tutor» (e delle immagini che la persona
## allega a una domanda: ogni allegato è un gesto esplicito) al fornitore del modello attivo
## prima della prima chiamata (il consenso è separato per ogni fornitore).
## `answered(false)` anche se la finestra viene chiusa: nessun invio.

signal answered(accepted: bool)

const TEXT := "Per generare i tutorial e rispondere alle tue domande, il contenuto di questo progetto (scene, script, impostazioni) e le conversazioni con il tutor (le tue domande e le sue risposte) vengono inviati %s tramite la tua API key. Quando crei un tutorial vengono inviati anche i concetti che hai imparato nei tutorial precedenti, compresi quelli di altri progetti. Se a una domanda alleghi screenshot o video dello schermo dell'editor o del gioco, o immagini dal disco, vengono inviate anche quelle immagini. Vuoi continuare?\n\nLa scelta vale per tutti i progetti aperti con questo editor; puoi revocarla in Impostazioni."
const TITLE := "Invio del progetto %s"


var _provider := TutorProviders.DEFAULT


func _init() -> void:
	# Aperta dalla finestra di «Chiedi al tutor» (cancello di TutorFlow) le va sopra, non dietro.
	transient_to_focused = true
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	set_provider(TutorProviders.DEFAULT)
	dialog_autowrap = true
	min_size = Vector2i(420, 0)
	confirmed.connect(func() -> void: answered.emit(true))
	canceled.connect(func() -> void: answered.emit(false))


## Nomina l'azienda del fornitore `id` (TutorProviders) nel titolo e nel testo.
func set_provider(id: String) -> void:
	_provider = id
	retranslate()


## I testi nella lingua in uso.
func retranslate() -> void:
	var to_company := TutorLang.t(str(TutorProviders.entry(_provider).to_company))
	title = TutorLang.t(TITLE) % to_company
	dialog_text = TutorLang.t(TEXT) % to_company
	ok_button_text = TutorLang.t("Continua")
	cancel_button_text = TutorLang.t("No, non inviare")
