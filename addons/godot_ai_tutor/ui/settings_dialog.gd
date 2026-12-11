@tool
class_name TutorSettingsDialog
extends ConfirmationDialog
## Impostazioni del tutor: API key (campo segreto), modello, livello.
## Non legge né scrive le impostazioni: riceve i valori con `open_with` e li
## restituisce con `saved`; il plugin li salva con TutorSettings.
## La chiave non viene mai stampata.

signal saved(values: Dictionary)

const LEVEL_LABELS := {"beginner": "Parto da zero", "programmer": "So già programmare"}

var key_field := LineEdit.new()
var model_option := OptionButton.new()
var level_option := OptionButton.new()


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
	add_child(grid)
	confirmed.connect(_on_confirmed)


## `values`: {"api_key", "model", "level"}. Prepara i campi e apre la finestra.
func open_with(values: Dictionary) -> void:
	key_field.text = str(values.get("api_key", ""))
	model_option.select(maxi(TutorSettings.MODELS.find(str(values.get("model", ""))), 0))
	level_option.select(maxi(TutorSettings.LEVELS.find(str(values.get("level", ""))), 0))
	if is_inside_tree():
		popup_centered()


func _on_confirmed() -> void:
	saved.emit({
		"api_key": key_field.text.strip_edges(),
		"model": TutorSettings.MODELS[maxi(model_option.selected, 0)],
		"level": TutorSettings.LEVELS[maxi(level_option.selected, 0)],
	})
