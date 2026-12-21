@tool
class_name TutorSettingsDialog
extends ConfirmationDialog
## Impostazioni del tutor: fornitore del modello e, per ciascun fornitore,
## API key (campo segreto), modello e consenso all'invio del progetto (qui si
## vede e si revoca); poi livello, quante risposte sono in cache e il pulsante
## per svuotarla. In cima la lingua del plugin. Cambiando fornitore i campi mostrano i valori di quello
## scelto; le modifiche agli altri restano in memoria fino a *Salva*.
## Non legge né scrive le impostazioni: riceve i valori con `open_with` e li
## restituisce con `saved`; il plugin li salva con TutorSettings.
## La chiave non viene mai stampata.

signal saved(values: Dictionary)
## *Svuota la cache*: il plugin la svuota e richiama `set_cache_count`.
signal clear_cache_requested()
## *Dimentica tutto*: il plugin cancella la memoria e richiama `set_memory_count`.
signal forget_requested()

const LEVEL_LABELS := {"beginner": "Parto da zero", "programmer": "So già programmare"}

## Automatica, poi le lingue di TutorLang, ognuna col proprio nome.
var language_option := OptionButton.new()
var provider_option := OptionButton.new()
var key_field := LineEdit.new()
var model_field := LineEdit.new()
## Menu dei modelli suggeriti per il fornitore scelto: una voce riempie `model_field`.
var model_suggest := MenuButton.new()
var level_option := OptionButton.new()
var consent_check := CheckBox.new()
var cache_label := Label.new()
var clear_cache_button := Button.new()
var memory_label := Label.new()
var forget_button := Button.new()

## id fornitore -> {"api_key", "model", "consent"}, comprese le modifiche non salvate.
var _values := {}
var _current := TutorProviders.DEFAULT
## Etichetta -> testo italiano.
var _labels := {}
var _cache_count := 0
var _memory_count := 0

const CONSENT_LABEL := "Consento l'invio del progetto, delle conversazioni con il tutor, dei concetti imparati anche in altri progetti e delle immagini dello schermo e del gioco che allego, %s"
const CONSENT_NOTE := "Vale per tutti i progetti aperti con questo editor. Togli la spunta per revocarlo: il tutor non invierà più nulla finché non lo concedi di nuovo."
const CACHE_LABEL := "Risposte salvate in cache: %d"
const CLEAR_CACHE := "Svuota la cache"
const MEMORY_LABEL := "Concetti che il tutor ricorda: %d"
const MEMORY_NOTE := "Vengono dai passi completati in tutti i progetti e servono a richiamarli nei tutorial nuovi."
const FORGET := "Dimentica tutto"
const LANGUAGE_AUTO := "Automatica (lingua del sistema)"
const SUGGESTED := "Suggeriti"


func _init() -> void:
	# Aperta dalla finestra di «Chiedi al tutor» (cancello di TutorFlow) le va sopra, non dietro.
	transient_to_focused = true
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	min_size = Vector2i(420, 0)
	var grid := GridContainer.new()
	grid.columns = 2
	for id in TutorProviders.ids():
		provider_option.add_item(TutorProviders.entry(id).label)
	provider_option.item_selected.connect(_on_provider_selected)
	key_field.secret = true
	key_field.custom_minimum_size.x = 240
	model_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	model_suggest.flat = false
	model_suggest.get_popup().id_pressed.connect(_on_model_suggested)
	var model_row := HBoxContainer.new()
	model_row.add_child(model_field)
	model_row.add_child(model_suggest)
	for lv in TutorSettings.LEVELS:
		level_option.add_item("")  # I testi li mette retranslate().
	for id in languages():
		language_option.add_item("" if id == TutorLang.AUTO else TutorLang.LANGUAGES[id].name)
	for row in [["Lingua", language_option], ["Fornitore", provider_option], ["API key", key_field], ["Modello", model_row],
			["Livello", level_option]]:
		var label := Label.new()
		_labels[label] = row[0]
		grid.add_child(label)
		grid.add_child(row[1])
	var box := VBoxContainer.new()
	box.add_child(grid)
	box.add_child(consent_check)
	var note := Label.new()
	_labels[note] = CONSENT_NOTE
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 380
	box.add_child(note)
	var cache_row := HBoxContainer.new()
	cache_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear_cache_button.pressed.connect(clear_cache_requested.emit)
	cache_row.add_child(cache_label)
	cache_row.add_child(clear_cache_button)
	box.add_child(cache_row)
	var memory_row := HBoxContainer.new()
	memory_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	memory_label.mouse_filter = Control.MOUSE_FILTER_PASS
	forget_button.pressed.connect(forget_requested.emit)
	memory_row.add_child(memory_label)
	memory_row.add_child(forget_button)
	box.add_child(memory_row)
	add_child(box)
	confirmed.connect(_on_confirmed)
	_load_values({})
	_show_provider(TutorProviders.DEFAULT)
	retranslate()


## Le voci di `language_option`, nell'ordine.
static func languages() -> Array:
	return [TutorLang.AUTO] + TutorLang.LANGUAGES.keys()


## I testi nella lingua in uso; ciò che è scritto nei campi resta.
func retranslate() -> void:
	title = TutorLang.t("Impostazioni del Tutor")
	ok_button_text = TutorLang.t("Salva")
	cancel_button_text = TutorLang.t("Annulla")
	for l in _labels:
		l.text = TutorLang.t(_labels[l])
	language_option.set_item_text(0, TutorLang.t(LANGUAGE_AUTO))
	for i in TutorSettings.LEVELS.size():
		level_option.set_item_text(i, TutorLang.t(LEVEL_LABELS[TutorSettings.LEVELS[i]]))
	model_suggest.text = TutorLang.t(SUGGESTED)
	clear_cache_button.text = TutorLang.t(CLEAR_CACHE)
	set_cache_count(_cache_count)
	memory_label.tooltip_text = TutorLang.t(MEMORY_NOTE)
	forget_button.text = TutorLang.t(FORGET)
	set_memory_count(_memory_count)
	_set_consent_label()


## `values`: {"provider", "providers": {id: {"api_key", "model", "consent"}}, "level", "language", "cache_size", "memory_size"}.
## Senza "providers", "api_key" / "model" / "consent" valgono per il fornitore attivo.
## Prepara i campi e apre la finestra.
func open_with(values: Dictionary) -> void:
	var provider := str(values.get("provider", TutorProviders.DEFAULT))
	if not TutorProviders.has(provider):
		provider = TutorProviders.DEFAULT
	var providers: Variant = values.get("providers")
	if not providers is Dictionary:
		providers = {provider: {"api_key": values.get("api_key", ""), "model": values.get("model", ""),
			"consent": values.get("consent", false)}}
	_load_values(providers)
	_show_provider(provider)
	level_option.select(maxi(TutorSettings.LEVELS.find(str(values.get("level", ""))), 0))
	language_option.select(maxi(languages().find(values.get("language", TutorLang.AUTO)), 0))
	set_cache_count(int(values.get("cache_size", 0)))
	set_memory_count(int(values.get("memory_size", 0)))
	if is_inside_tree():
		popup_centered()


func set_cache_count(n: int) -> void:
	_cache_count = n
	cache_label.text = TutorLang.t(CACHE_LABEL) % n
	clear_cache_button.disabled = n <= 0


func set_memory_count(n: int) -> void:
	_memory_count = n
	memory_label.text = TutorLang.t(MEMORY_LABEL) % n
	forget_button.disabled = n <= 0


func _load_values(providers: Dictionary) -> void:
	_values = {}
	for id in TutorProviders.ids():
		var v: Variant = providers.get(id, {})
		if not v is Dictionary:
			v = {}
		var m := str(v.get("model", "")).strip_edges()
		_values[id] = {
			"api_key": str(v.get("api_key", "")),
			"model": m if m != "" else TutorProviders.default_model(id),
			"consent": bool(v.get("consent", false)),
		}


## I campi del fornitore mostrato tornano in `_values`.
func _store_current() -> void:
	_values[_current] = {
		"api_key": key_field.text.strip_edges(),
		"model": model_field.text.strip_edges() if model_field.text.strip_edges() != "" \
			else TutorProviders.default_model(_current),
		"consent": consent_check.button_pressed,
	}


func _show_provider(id: String) -> void:
	_current = id
	var p := TutorProviders.entry(id)
	provider_option.select(TutorProviders.ids().find(id))
	var v: Dictionary = _values[id]
	key_field.text = v.api_key
	key_field.placeholder_text = p.key_placeholder
	model_field.text = v.model
	var popup := model_suggest.get_popup()
	popup.clear()
	for i in (p.models as Array).size():
		popup.add_item(p.models[i], i)
	_set_consent_label()
	consent_check.button_pressed = v.consent


func _set_consent_label() -> void:
	consent_check.text = TutorLang.t(CONSENT_LABEL) % TutorLang.t(TutorProviders.entry(_current).to_company)


func _on_provider_selected(index: int) -> void:
	_store_current()
	_show_provider(TutorProviders.ids()[index])


func _on_model_suggested(id: int) -> void:
	var models: Array = TutorProviders.entry(_current).models
	if id >= 0 and id < models.size():
		model_field.text = models[id]


func _on_confirmed() -> void:
	_store_current()
	saved.emit({
		"provider": _current,
		"providers": _values.duplicate(true),
		"level": TutorSettings.LEVELS[maxi(level_option.selected, 0)],
		"language": languages()[maxi(language_option.selected, 0)],
	})
