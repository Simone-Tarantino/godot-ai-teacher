@tool
class_name TutorLang
extends RefCounted
## La lingua del plugin. I testi nel codice sono in italiano e fanno da chiave; per ogni
## altra lingua una tabella (TutorLangEn per l'inglese) dà la traduzione. Un testo che
## manca ricade sull'italiano (tests/unit/test_tutor_lang.gd fallisce se ne manca uno).
##
## Si traduce dove un testo esce dalla classe che lo possiede, mai nella sua `const`: `t` per un
## testo fisso, `t(MODELLO) % valori` per uno composto. Un messaggio che resta a schermo come
## stringa (un avviso, un errore) si compone con `message`: così, quando la lingua cambia con
## il pannello aperto, `again` lo riscrive in quella nuova. I testi del modello non si toccano.
##
## La lingua in uso la decide il plugin (`use`); senza plugin (i test) è l'italiano, qualunque
## sia la lingua del sistema. Per aggiungerne una: CONTRIBUTING.md.

## Valore dell'impostazione: la lingua del sistema se il plugin la parla, altrimenti FALLBACK.
const AUTO := "auto"
const SOURCE := "it"
const FALLBACK := "en"
## name: come la lingua chiama se stessa. prompt_name e tone: come la si indica al modello.
const LANGUAGES := {
	"en": {"name": "English", "prompt_name": "in inglese",
		"tone": "con un tono amichevole e diretto, rivolgendoti alla persona con «you»"},
	"it": {"name": "Italiano", "prompt_name": "in italiano",
		"tone": "con un tono amichevole e diretto, dando del tu"},
}
const TABLES := {"en": TutorLangEn.TABLE}
const PLURALS := {"en": TutorLangEn.PLURALS}
## Quanti messaggi composti si ricordano per `again`.
const MAX_MESSAGES := 300
## Nei testi per il modello `⟦testo⟧` è un'etichetta del plugin o un esempio da mostrare.
const _MARKER := "⟦([^⟧]+)⟧"

static var current := SOURCE
## Testo tradotto -> chiave italiana, per i testi fissi già mostrati.
static var _fixed := {}
## Testo mostrato -> [modello, valori], per i messaggi composti.
static var _messages := {}


## Applica l'impostazione `setting` (AUTO o una lingua). true se la lingua è cambiata.
static func use(setting: String) -> bool:
	var lang := resolve(setting)
	if lang == current:
		return false
	current = lang
	return true


## La lingua che `setting` indica su un sistema in lingua `system`.
static func resolve(setting: String, system := OS.get_locale_language()) -> String:
	if LANGUAGES.has(setting):
		return setting
	return system if LANGUAGES.has(system) else FALLBACK


## `text` (italiano) nella lingua in uso.
static func t(text: String) -> String:
	var table: Dictionary = TABLES.get(current, {})
	if not table.has(text):
		return text
	var out: String = table[text]
	_fixed[out] = text
	return out


## Il nome per `n` cose: «1 screenshot» e «2 screenshot» in italiano sono uguali, altrove no.
static func count(n: int, one: String, many: String) -> String:
	return t(one) if n == 1 else str((PLURALS.get(current, {}) as Dictionary).get(many, t(many)))


## Un messaggio composto: `template` (italiano) tradotto e riempito con `values`. Un valore
## può essere a sua volta un testo di `t` o `message`, o un elenco, unito con virgole.
static func message(template: String, values: Array) -> String:
	var shown: Array = []
	for v in values:
		shown.append(", ".join(PackedStringArray(v)) if v is Array else v)
	var out := t(template) % shown
	_messages.erase(out)  # Il più recente va in fondo: si dimenticano i più vecchi.
	_messages[out] = [template, values.duplicate(true)]
	if _messages.size() > MAX_MESSAGES:
		_messages.erase(_messages.keys()[0])
	return out


## Un testo già mostrato (da `t` o `message`) nella lingua in uso; ogni altro resta com'è.
static func again(shown: String) -> String:
	if _messages.has(shown):
		var m: Array = _messages[shown]
		return message(m[0], _values_again(m[1]))
	return t(_fixed.get(shown, shown))


static func _values_again(values: Array) -> Array:
	var out: Array = []
	for v in values:
		out.append(_values_again(v) if v is Array else (again(v) if v is String else v))
	return out


## Un testo per il modello, con le etichette e gli esempi `⟦...⟧` nella lingua in uso.
static func fill(text: String) -> String:
	var out := ""
	var from := 0
	for m in RegEx.create_from_string(_MARKER).search_all(text):
		out += text.substr(from, m.get_start() - from) + t(m.get_string(1))
		from = m.get_end()
	return out + text.substr(from)


## Un numero con un decimale: «1,5» in italiano, «1.5» in inglese.
static func decimal(value: float) -> String:
	var out := "%.1f" % value
	return out.replace(".", ",") if current == "it" else out


## Un intero con le migliaia separate: «42.000» in italiano, «42,000» in inglese.
static func integer(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = ("." if current == "it" else ",") + digits.right(3) + out
		digits = digits.left(-3)
	return ("-" if value < 0 else "") + digits + out


## Giorno e ora (da Time.get_datetime_dict_*): «11/12/2026 15:30» in italiano; altrove
## «2026-12-11 15:30», che nessuno legge scambiando il giorno con il mese.
static func date(d: Dictionary) -> String:
	if current == "it":
		return "%02d/%02d/%04d %02d:%02d" % [d.day, d.month, d.year, d.hour, d.minute]
	return "%04d-%02d-%02d %02d:%02d" % [d.year, d.month, d.day, d.hour, d.minute]
