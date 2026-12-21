@tool
class_name TutorEffortPicker
extends OptionButton
## Quanto deve ragionare il modello: Basso, Medio, Alto. Un picker nuovo parte dalla
## scelta fatta per ultima in questa sessione dell'editor. Con un fornitore che non
## lo permette è disattivato.

const LEVELS := [["Basso", "low"], ["Medio", "medium"], ["Alto", "high"]]
const UNSUPPORTED := "Questo fornitore non permette di scegliere l'effort."

static var _last := "medium"


func _init() -> void:
	for i in LEVELS.size():
		add_item("", i)  # Il testo lo mette retranslate().
		set_item_metadata(i, LEVELS[i][1])
		if LEVELS[i][1] == _last:
			select(i)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # Testi già nella lingua scelta.
	retranslate()
	item_selected.connect(func(i: int) -> void: _last = str(get_item_metadata(i)))


func retranslate() -> void:
	for i in LEVELS.size():
		set_item_text(i, TutorLang.t(LEVELS[i][0]))
	set_supported(not disabled)


func effort() -> String:
	return str(get_item_metadata(selected)) if selected >= 0 else "medium"


func set_supported(on: bool) -> void:
	disabled = not on
	tooltip_text = "" if on else TutorLang.t(UNSUPPORTED)
