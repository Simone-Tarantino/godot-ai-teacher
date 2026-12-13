@tool
class_name TutorExporter
extends RefCounted
## Esporta un passo o tutto il tutorial in un file scelto dalla persona: propone il nome,
## poi scrive il documento di TutorialDocument. Non chiama mai il modello.

signal exported(path: String)
signal failed(message: String)

const MSG_WRITE := "Non riesco a scrivere «%s» (%s). Prova un'altra cartella."
const MSG_EXISTS := "«%s» esiste già: non l'ho sostituito. Esporta di nuovo e scegli un altro nome."
const TITLE_STEP := "Esporta il passo"
const TITLE_TUTORIAL := "Esporta il tutorial"
const FILTERS := ["*.md ; Markdown", "*.html ; HTML"]

# EditorFileDialog, o nei test un oggetto con `title`, `filters`, `current_file` e popup_file_dialog().
var _dialog
var _state: TutorialState
var _index := -1
# Il formato dell'ultima esportazione riuscita: si ripropone.
var _format := TutorialDocument.MARKDOWN


func setup(dialog) -> void:
	_dialog = dialog


## `index` -1 = tutto il tutorial. Si esporta lo stato di adesso, anche se il tutorial va
## avanti mentre la finestra di salvataggio è aperta.
func open(state: TutorialState, index: int) -> void:
	_state = TutorialState.from_dict(state.to_dict())
	_index = index
	_dialog.title = TutorLang.t(TITLE_TUTORIAL if index < 0 else TITLE_STEP)
	# La finestra ricorda il filtro della volta prima e aggiungerebbe la sua estensione a quella
	# proposta («Titolo.md.html»): svuotare e rimettere i filtri la riporta sul primo, che li ammette tutti.
	_dialog.filters = PackedStringArray()  # Con gli stessi valori non cambierebbe nulla.
	_dialog.filters = PackedStringArray(FILTERS)
	_dialog.current_file = TutorialDocument.file_name(state, index) + "." + _format
	_dialog.popup_file_dialog()


## La finestra aggiunge da sé l'estensione del filtro scelto; con «All Files» il nome può
## arrivare senza, o con un'altra: vale `.md`. Quel nome la persona non l'ha
## confermato, quindi un file che c'è già non si sovrascrive.
func save(path: String) -> void:
	if _state == null:
		return
	var format := TutorialDocument.format_of(path)
	if format == "":
		format = TutorialDocument.MARKDOWN
		path += "." + format
		if FileAccess.file_exists(path):
			failed.emit(TutorLang.message(MSG_EXISTS, [path.get_file()]))
			return
	var err := _write(path, TutorialDocument.build(_state, _index, format))
	if err != OK:
		failed.emit(TutorLang.message(MSG_WRITE, [path.get_file(), error_string(err)]))
		return
	_format = format
	exported.emit(path)


static func _write(path: String, text: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.flush()
	var err := file.get_error()
	file.close()
	return err
