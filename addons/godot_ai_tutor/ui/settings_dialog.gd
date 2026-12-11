@tool
class_name TutorSettingsDialog
extends ConfirmationDialog
## Impostazioni del tutor: API key (campo segreto), modello, livello e
## consenso all'invio del progetto (qui si vede e si revoca), più quante
## risposte di Claude sono in cache e il pulsante per svuotarla.
## Non legge né scrive le impostazioni: riceve i valori con `open_with` e li
## restituisce con `saved`; il plugin li salva con TutorSettings.
## La chiave non viene mai stampata.

signal saved(values: Dictionary)
## *Svuota la cache*: il plugin la svuota e richiama `set_cache_count`.
signal clear_cache_requested()

const LEVEL_LABELS := {"beginner": "Parto da zero", "programmer": "So già programmare"}

var key_field := LineEdit.new()
var model_option := OptionButton.new()
var level_option := OptionButton.new()
var consent_check := CheckBox.new()
var cache_label := Label.new()
var clear_cache_button := Button.new()

const CONSENT_LABEL := "Consento l'invio del progetto ad Anthropic"
const CONSENT_NOTE := "Vale per tutti i progetti aperti con questo editor. Togli la spunta per revocarlo: il tutor non invierà più nulla finché non lo concedi di nuovo."
const CACHE_LABEL := "Risposte di Claude salvate in cache: %d"
const CLEAR_CACHE := "Svuota la cache"


func _init() -> void:
	title = "Impostazioni del Tutor"
	ok_button_text = "Salva"
	min_size = Vector2i(380, 0)
	var grid := GridContainer.new()
	grid.columns = 2
	key_field.secret = true
	key_field.placeholder_text = "sk-ant-…"
	key_field.custom_minimum_size.x = 240
	for m in TutorSettings.MODELS:
		model_option.add_item(m)
	for lv in TutorSettings.LEVELS:
		level_option.add_item(LEVEL_LABELS[lv])
	for row in [["API key Anthropic", key_field], ["Modello", model_option], ["Livello", level_option]]:
		var label := Label.new()
		label.text = row[0]
		grid.add_child(label)
		grid.add_child(row[1])
	var box := VBoxContainer.new()
	box.add_child(grid)
	consent_check.text = CONSENT_LABEL
	box.add_child(consent_check)
	var note := Label.new()
	note.text = CONSENT_NOTE
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 340
	box.add_child(note)
	var cache_row := HBoxContainer.new()
	cache_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_cache_button.text = CLEAR_CACHE
	clear_cache_button.pressed.connect(clear_cache_requested.emit)
	cache_row.add_child(cache_label)
	cache_row.add_child(clear_cache_button)
	box.add_child(cache_row)
	set_cache_count(0)
	add_child(box)
	confirmed.connect(_on_confirmed)


## `values`: {"api_key", "model", "level", "consent", "cache_size"}. Prepara i campi e apre la finestra.
func open_with(values: Dictionary) -> void:
	key_field.text = str(values.get("api_key", ""))
	model_option.select(maxi(TutorSettings.MODELS.find(str(values.get("model", ""))), 0))
	level_option.select(maxi(TutorSettings.LEVELS.find(str(values.get("level", ""))), 0))
	consent_check.button_pressed = bool(values.get("consent", false))
	set_cache_count(int(values.get("cache_size", 0)))
	if is_inside_tree():
		popup_centered()


func set_cache_count(n: int) -> void:
	cache_label.text = CACHE_LABEL % n
	clear_cache_button.disabled = n <= 0


func _on_confirmed() -> void:
	saved.emit({
		"api_key": key_field.text.strip_edges(),
		"model": TutorSettings.MODELS[maxi(model_option.selected, 0)],
		"level": TutorSettings.LEVELS[maxi(level_option.selected, 0)],
		"consent": consent_check.button_pressed,
	})
