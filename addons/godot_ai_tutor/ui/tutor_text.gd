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

const TRY_IT := "Prova:"
const _BULLETS := ["- ", "• "]


## Un `[` letterale per RichTextLabel.
static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


static func to_bbcode(text: String) -> String:
	var lines := text.replace("\r\n", "\n").replace("\r", "\n").strip_edges().split("\n")
	var out: Array[String] = []
	var items: Array[String] = []
	var blank := false
	for raw in lines:
		var line := raw.strip_edges()
		var item := _bullet_text(line)
		if item != "":
			items.append(_inline(item))
			continue
		_flush(out, items)
		if line == "":
			if not blank and not out.is_empty():
				out.append("")
			blank = true
			continue
		blank = false
		out.append(_inline(line))
	_flush(out, items)
	return "\n".join(out)


## «Fatto:», «Suggerimento 1 di 3:»: la parola d'apertura in grassetto, poi il testo.
static func lead(word: String, text: String) -> String:
	var body := to_bbcode(text)
	return "[b]%s[/b]" % escape(word) + (" " + body if body != "" else "")


## Un'azione numerata: il numero in grassetto e nel colore d'accento (non solo colore).
static func numbered(n: int, text: String, accent: Color) -> String:
	return "[color=#%s][b]%d.[/b][/color] %s" % [accent.to_html(false), n, to_bbcode(text)]


## Spiegazione di un controllo: titolo in grassetto, la frase, i punti, poi
## «Prova:» su una riga a parte. Una risposta vecchia con solo `text` è un blocco unico.
static func explain(data: Dictionary) -> String:
	if not data.has("summary") and not data.has("title"):
		return to_bbcode(_str(data.get("text")))
	var parts: Array[String] = []
	if _str(data.get("title")) != "":
		parts.append("[b]%s[/b]" % _inline(_str(data.get("title"))))
	if _str(data.get("summary")) != "":
		parts.append(to_bbcode(_str(data.get("summary"))))
	var points := _points(data)
	if not points.is_empty():
		parts.append(to_bbcode("- " + "\n- ".join(points)))
	var body := "\n".join(parts)
	if _str(data.get("try_it")) != "":
		body += ("\n\n" if body != "" else "") + lead(TRY_IT, _str(data.get("try_it")))
	return body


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
		lines.append("%s %s" % [TRY_IT, _str(data.get("try_it"))])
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


static func _bullet_text(line: String) -> String:
	for b in _BULLETS:
		if line.begins_with(b) and line.substr(b.length()).strip_edges() != "":
			return line.substr(b.length()).strip_edges()
	return ""


static func _flush(out: Array[String], items: Array[String]) -> void:
	if not items.is_empty():
		out.append("[ul]%s[/ul]" % "\n".join(items))
		items.clear()


## Una riga: `[` reso innocuo, poi le coppie di `**` in grassetto. Un `**`
## spaiato o una coppia vuota restano scritti come sono.
static func _inline(line: String) -> String:
	var parts := escape(line).split("**")
	if parts.size() < 3:
		return "**".join(parts)
	var out := parts[0]
	var i := 1
	while i < parts.size():
		if i + 1 < parts.size() and parts[i].strip_edges() != "":
			out += "[b]%s[/b]%s" % [parts[i], parts[i + 1]]
		elif i + 1 < parts.size():
			out += "**%s**%s" % [parts[i], parts[i + 1]]
		else:
			out += "**" + parts[i]
		i += 2
	return out
