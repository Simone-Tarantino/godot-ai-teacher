@tool
class_name TutorText
extends RefCounted
## Il testo di Claude diventa BBCode sicuro, fatto per essere scorso e non letto
## come un muro: ogni `[` del modello è reso innocuo (`[lb]`), così il modello
## non può aggiungere tag (link, immagini, colori); `**x**` diventa grassetto
## (un `**` spaiato resta com'è), le righe che iniziano con "- " o "• " diventano
## un elenco puntato con rientro sporgente, gli a capo restano e tre o più si
## riducono a una riga vuota. Solo le stringhe prodotte qui vanno nei
## RichTextLabel con BBCode attivo.
##
## Riferimenti cliccabili (solo se chi chiama passa `links`, per ora le risposte di
## «Chiedi al tutor»): `[[id|testo visibile]]` diventa un link `[url=id]` sul
## testo visibile, sottolineato, nel colore d'accento e con il tooltip LINK_HINT.
## Si trasforma *dopo* l'escape: il testo visibile resta innocuo e l'id finisce
## nel tag solo se rispetta LINK_ID ed è tra `links.ids`; altrimenti resta il solo
## testo visibile. Senza `links` i marcatori restano scritti come sono.

const TRY_IT := "Prova:"
const LINK_HINT := "Mostra dov'è"
## Forma di un id del catalogo (TutorIds.TARGETS): parti minuscole separate da punti.
const LINK_ID := "^[a-z0-9_]+(\\.[a-z0-9_]+)*$"
const _BULLETS := ["- ", "• "]
## Un marcatore dopo l'escape: `[lb][lb]id|testo]]` (id senza `|`, `[` o `]`; testo
## senza `[`: un marcatore con `[` nel testo visibile resta scritto com'è).
const _ESCAPED_MARKER := "\\[lb\\]\\[lb\\]([^|\\[\\]]*)\\|([^\\[]*?)\\]\\]"
## Un marcatore nel testo grezzo del modello (stesse regole).
const _RAW_MARKER := "\\[\\[([^|\\[\\]]*)\\|([^\\[]*?)\\]\\]"


## Un `[` letterale per RichTextLabel.
static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


## `links`: {"ids": gli id che possono diventare link, "color": Color}; {} = nessun link.
static func to_bbcode(text: String, links := {}) -> String:
	var lines := text.replace("\r\n", "\n").replace("\r", "\n").strip_edges().split("\n")
	var out: Array[String] = []
	var items: Array[String] = []
	var blank := false
	for raw in lines:
		var line := raw.strip_edges()
		var item := bullet_text(line)
		if item != "":
			items.append(_inline(item, links))
			continue
		_flush(out, items)
		if line == "":
			if not blank and not out.is_empty():
				out.append("")
			blank = true
			continue
		blank = false
		out.append(_inline(line, links))
	_flush(out, items)
	return "\n".join(out)


## «Fatto:», «Suggerimento 1 di 3:»: la parola d'apertura in grassetto, poi il testo.
static func lead(word: String, text: String, links := {}) -> String:
	var body := to_bbcode(text, links)
	return "[b]%s[/b]" % escape(word) + (" " + body if body != "" else "")


## Un'azione numerata: il numero in grassetto e nel colore d'accento (non solo colore).
static func numbered(n: int, text: String, accent: Color) -> String:
	return "[color=#%s][b]%d.[/b][/color] %s" % [accent.to_html(false), n, to_bbcode(text)]


## Spiegazione di un controllo: titolo in grassetto, la frase, i punti, poi
## «Prova:» su una riga a parte. Una risposta vecchia con solo `text` è un blocco unico.
static func explain(data: Dictionary, links := {}) -> String:
	if not data.has("summary") and not data.has("title"):
		return to_bbcode(_str(data.get("text")), links)
	var parts: Array[String] = []
	if _str(data.get("title")) != "":
		parts.append("[b]%s[/b]" % _inline(_str(data.get("title")), links))
	var body: String = explain_parts(data, links).body
	if body != "":
		parts.append(body)
	var out := "\n".join(parts)
	if _str(data.get("try_it")) != "":
		out += ("\n\n" if out != "" else "") + lead(TutorLang.t(TRY_IT), _str(data.get("try_it")), links)
	return out


## La stessa spiegazione divisa per una scheda: `title` in testo semplice (marcatori
## e `**` ridotti al testo visibile, per una Label), `body` (frase e punti) e
## `try_it` («Prova:» in grassetto, "" se non c'è) in BBCode. Una risposta vecchia
## con solo `text` è tutta in `body`.
static func explain_parts(data: Dictionary, links := {}) -> Dictionary:
	if not data.has("summary") and not data.has("title"):
		return {"title": "", "body": to_bbcode(_str(data.get("text")), links), "try_it": ""}
	var parts: Array[String] = []
	if _str(data.get("summary")) != "":
		parts.append(to_bbcode(_str(data.get("summary")), links))
	var points := _points(data)
	if not points.is_empty():
		parts.append(to_bbcode("- " + "\n- ".join(points), links))
	var try_it := _str(data.get("try_it"))
	return {"title": strip_links(_str(data.get("title"))).replace("**", ""), "body": "\n".join(parts),
		"try_it": lead(TutorLang.t(TRY_IT), try_it, links) if try_it != "" else ""}


## Il testo grezzo con ogni marcatore `[[id|testo]]` ridotto al testo visibile
## (per contare la lunghezza di ciò che la persona legge).
static func strip_links(text: String) -> String:
	var re := RegEx.create_from_string(_RAW_MARKER)
	return re.sub(text, "$2", true)


## La stessa spiegazione in testo semplice (per chiederne una nuova a Claude).
static func explain_plain(data: Dictionary) -> String:
	if not data.has("summary") and not data.has("title"):
		return _str(data.get("text"))
	var lines: Array[String] = []
	for key in ["title", "summary"]:
		if _str(data.get(key)) != "":
			lines.append(_str(data.get(key)))
	for p in _points(data):
		lines.append("- " + p)
	if _str(data.get("try_it")) != "":
		lines.append("%s %s" % [TutorLang.t(TRY_IT), _str(data.get("try_it"))])
	return "\n".join(lines)


static func _str(v: Variant) -> String:
	return (v as String).strip_edges() if v is String else ""


static func _points(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var points: Variant = data.get("points", [])
	for p in (points if points is Array else []):
		if _str(p) != "":
			out.append(_str(p))
	return out


## Il testo di una riga che comincia con "- " o "• ", altrimenti "".
static func bullet_text(line: String) -> String:
	for b in _BULLETS:
		if line.begins_with(b) and line.substr(b.length()).strip_edges() != "":
			return line.substr(b.length()).strip_edges()
	return ""


static func _flush(out: Array[String], items: Array[String]) -> void:
	if not items.is_empty():
		out.append("[ul]%s[/ul]" % "\n".join(items))
		items.clear()


## Una riga: `[` reso innocuo, poi i marcatori (se ci sono `links`), poi le
## coppie di `**` in grassetto. Un `**` spaiato o una coppia vuota restano
## scritti come sono.
static func _inline(line: String, links := {}) -> String:
	var safe := escape(line)
	if not links.is_empty():
		safe = _links(safe, links)
	var out := ""
	for run in bold_runs(safe):
		out += "[b]%s[/b]" % run.text if run.bold else run.text
	return out


## Una riga divisa in tratti `{"text", "bold"}`: le coppie di `**` sono grassetto, un
## `**` spaiato o una coppia vuota restano scritti come sono.
static func bold_runs(line: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var parts := line.split("**")
	var plain := parts[0]
	var i := 1
	while i < parts.size():
		if i + 1 < parts.size() and parts[i].strip_edges() != "":
			if plain != "":
				out.append({"text": plain, "bold": false})
			out.append({"text": parts[i], "bold": true})
			plain = parts[i + 1]
		elif i + 1 < parts.size():
			plain += "**%s**%s" % [parts[i], parts[i + 1]]
		else:
			plain += "**" + parts[i]
		i += 2
	if plain != "":
		out.append({"text": plain, "bold": false})
	return out


## I marcatori di una riga già resa innocua: link per gli id ammessi, il solo
## testo visibile per gli altri. Nel testo visibile i `**` si tolgono, così il
## grassetto non si incrocia con il link.
static func _links(safe: String, links: Dictionary) -> String:
	var re := RegEx.create_from_string(_ESCAPED_MARKER)
	var id_re := RegEx.create_from_string(LINK_ID)
	var ids: Variant = links.get("ids", [])
	var color: Color = links.get("color", Color.WHITE)
	var out := ""
	var from := 0
	for m in re.search_all(safe):
		out += safe.substr(from, m.get_start() - from)
		from = m.get_end()
		var id := m.get_string(1)
		var visible := m.get_string(2).replace("**", "").strip_edges()
		if visible == "":
			continue
		if id_re.search(id) != null and ids is Array and (ids as Array).has(id):
			out += "[url=%s][hint=\"%s\"][color=#%s][u]%s[/u][/color][/hint][/url]" % [id, TutorLang.t(LINK_HINT),
				color.to_html(false), visible]
		else:
			out += visible
	return out + safe.substr(from)
