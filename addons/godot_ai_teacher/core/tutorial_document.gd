class_name TutorialDocument
extends RefCounted
## Un tutorial, o un suo passo, come documento Markdown o HTML. Puro: legge lo stato e
## restituisce una String; su disco scrive TutorExporter.
##
## Il testo del modello è sempre innocuo: in HTML ogni carattere speciale è un'entità (e
## la pagina vieta script e risorse esterne); in Markdown `<`, `>` e `&` sono entità (mai
## HTML grezzo) e i segni di Markdown hanno davanti una barra rovesciata. Di «Perché» e «Cosa
## fare» si traduce solo ciò che il pannello mostra (TutorText): `**grassetto**`, elenchi,
## a capo; in più un blocco fra righe ``` resta codice, con i suoi rientri.
## Le soluzioni non ci sono mai: non fanno parte dello stato.

const MARKDOWN := "md"
const HTML := "html"
const WHY := "Perché"
const OLD_SECTION := "Spiegazione"
const TODO := "Cosa fare"
const CODE := "Codice da scrivere"
const WHERE := "Dove guardare"
const LEARN := "Cosa impari"
const STATUS := "Stato"
const REQUEST := "Richiesta iniziale"
const INDEX := "Indice"
const STEP := "Passo %d"
const CURRENT := "Da fare (passo corrente)"
const NOT_PREPARED := "Passo non ancora preparato"
## L'ancora di un passo nella pagina HTML.
const ANCHOR := "passo-%d"
const UNTITLED := "Tutorial"
const MAX_NAME_CHARS := 80
## Un nome di file può occupare 255 byte: ne restano per l'estensione.
const MAX_NAME_BYTES := 200
const _FENCE := "```"
## Nomi riservati di Windows.
const _RESERVED := "^(?i)(con|prn|aux|nul|com[0-9]|lpt[0-9])(\\.|$)"
const _STYLE := """
body { font: 16px/1.55 system-ui, sans-serif; color: #1d2126; background: #fff; max-width: 46rem; margin: 2rem auto; padding: 0 1rem; overflow-wrap: anywhere; }
h1, h2, h3 { line-height: 1.25; }
h2 { margin-top: 2.2rem; }
h3 { margin-bottom: .3rem; color: #22577f; }
.info { color: #555; }
li { margin: .25rem 0; }
li p { margin: 0; }
code, pre { font-family: ui-monospace, Menlo, Consolas, monospace; font-size: .92em; }
pre { white-space: pre-wrap; border-left: 3px solid #9ab; padding-left: .8rem; tab-size: 4; }
@media print { body { margin: 0; max-width: none; font-size: 11pt; } h1, h2, h3 { break-after: avoid; } li, pre { break-inside: avoid; } a { color: inherit; text-decoration: none; } }
"""


## `index` -1 = tutto il tutorial; `format`: MARKDOWN o HTML.
static func build(state: TutorialState, index: int, format: String) -> String:
	var html := format == HTML
	var out: Array[String] = []
	if index >= 0:
		_step(out, state, index, 1, html)
	else:
		_tutorial(out, state, html)
	var body := "\n\n".join(out) + "\n"
	return _page(heading(state, index), body) if html else body


## Il titolo del documento: quello del tutorial o «Passo 2: ...».
static func heading(state: TutorialState, index: int) -> String:
	if index < 0:
		var title := _line(state.title)
		return title if title != "" else TutorLang.t(UNTITLED)
	var step_title := _line(state.steps[index].title)
	return TutorLang.t(STEP) % (index + 1) + (": " + step_title if step_title != "" else "")


## Il nome di file proposto, dal titolo, senza estensione: mai vuoto, valido ovunque.
static func file_name(state: TutorialState, index: int) -> String:
	var text := heading(state, index).replace(": ", " - ")
	for c in "\\/:*?\"<>|":
		text = text.replace(c, " ")
	# Caratteri invisibili o che cambiano il verso del testo.
	text = RegEx.create_from_string("[\\x{200B}-\\x{200F}\\x{202A}-\\x{202E}\\x{2066}-\\x{2069}\\x{FEFF}]").sub(text, "", true)
	text = _trim_name(_line(text).left(MAX_NAME_CHARS))
	while text.to_utf8_buffer().size() > MAX_NAME_BYTES:
		text = _trim_name(text.left(-1))
	if text == "":
		return TutorLang.t(UNTITLED)
	if RegEx.create_from_string(_RESERVED).search(text) != null:
		return TutorLang.t(UNTITLED) + " " + text
	return text


## Il formato che l'estensione di `path` chiede, "" se non ne dice uno dei due.
static func format_of(path: String) -> String:
	match path.get_extension().to_lower():
		"md", "markdown":
			return MARKDOWN
		"html", "htm":
			return HTML
	return ""


# --- Struttura ---


static func _tutorial(out: Array[String], state: TutorialState, html: bool) -> void:
	out.append(_heading(1, heading(state, -1), html))
	if state.request.strip_edges() != "":
		out.append(_heading(2, TutorLang.t(REQUEST), html))
		_plain(out, state.request, html)
	out.append(_heading(2, TutorLang.t(INDEX), html))
	var items: Array[String] = []
	for i in state.steps.size():
		var title := _line(state.steps[i].title)
		var text := _esc(title if title != "" else TutorLang.t(STEP) % (i + 1), html)
		if html:
			text = "<a href=\"#%s\">%s</a>" % [TutorLang.t(ANCHOR) % (i + 1), text]
		items.append(text + " — " + _status(state, i).to_lower())
	if not items.is_empty():
		out.append(_list(items, true, html))
	for i in state.steps.size():
		_step(out, state, i, 2, html)


static func _step(out: Array[String], state: TutorialState, index: int, level: int, html: bool) -> void:
	var step: Dictionary = state.steps[index]
	out.append(_heading(level, heading(state, index), html, TutorLang.t(ANCHOR) % (index + 1)))
	var info: Array[String] = []
	if level == 1:
		info.append(_field(TutorLang.t("Tutorial"), heading(state, -1), html))
	info.append(_field(TutorLang.t(STATUS), _status(state, index), html))
	if _line(step.learn) != "":
		info.append(_field(TutorLang.t(LEARN), _line(step.learn), html))
	for line in info:
		out.append("<p class=\"info\">%s</p>" % line if html else line)
	if not TutorialState.has_detail(step):
		# Un passo chiuso (saltato) prima di essere preparato non aspetta più nulla.
		if not state.is_closed(index):
			out.append("<p><em>%s</em></p>" % _esc(TutorLang.t(NOT_PREPARED), true) if html else "*%s*" % TutorLang.t(NOT_PREPARED))
		return
	var detail: Dictionary = step.detail
	var actions: Array[String] = []
	var raw: Variant = detail.get("instructions", [])
	for a in (raw if raw is Array else []):
		if _str(a) != "":
			actions.append(_str(a))
	var sub := level + 1
	if _str(detail.get("explanation")) != "":
		out.append(_heading(sub, TutorLang.t(WHY if not actions.is_empty() else OLD_SECTION), html))
		out.append(_rich(_str(detail.get("explanation")), html))
	if not actions.is_empty():
		out.append(_heading(sub, TutorLang.t(TODO), html))
		var items: Array[String] = []
		for a in actions:
			items.append(_rich(a, html))
		out.append(_list(items, true, html))
	_code(out, detail, sub, html)
	var where: Array[String] = []
	for t in TutorialState.highlight_texts(step):
		where.append(_esc(_line(t), html))
	if not where.is_empty():
		out.append(_heading(sub, TutorLang.t(WHERE), html))
		out.append(_list(where, false, html))


## Script, scopo e concetti: il codice lo scrive la persona, qui non c'è.
static func _code(out: Array[String], detail: Dictionary, level: int, html: bool) -> void:
	var code: Variant = detail.get("code", {})
	if str(detail.get("kind", "")) != "code" or not code is Dictionary:
		return
	out.append(_heading(level, TutorLang.t(CODE), html))
	var items: Array[String] = []
	if _str(code.get("script_path")) != "":
		items.append(_field(TutorLang.t("Script"), _line(_str(code.get("script_path"))), html))
	if _str(code.get("goal")) != "":
		items.append(_label(TutorLang.t("Scopo"), html) + " " + _lines(_str(code.get("goal")), html))
	var concepts: Array[String] = []
	var raw: Variant = code.get("concepts", [])
	for c in (raw if raw is Array else []):
		if _str(c) != "":
			concepts.append(_line(_str(c)))
	if not concepts.is_empty():
		items.append(_field(TutorLang.t("Concetti"), ", ".join(concepts), html))
	if not items.is_empty():
		out.append(_list(items, false, html))


static func _status(state: TutorialState, index: int) -> String:
	if index == state.current and not state.is_finished():
		return TutorLang.t(CURRENT)
	return TutorialState.status_label(state.steps[index].status)


static func _heading(level: int, text: String, html: bool, id := "") -> String:
	if html:
		return "<h%d%s>%s</h%d>" % [level, " id=\"%s\"" % id if id != "" else "", _esc(text, true), level]
	return "#".repeat(level) + " " + _esc(text, false)


static func _label(text: String, html: bool) -> String:
	return "<strong>%s:</strong>" % _esc(text, true) if html else "**%s:**" % text


static func _field(name: String, value: String, html: bool) -> String:
	return _label(name, html) + " " + _esc(value, html)


## `items` sono già resi innocui; in Markdown le righe dopo la prima rientrano nella voce.
static func _list(items: Array[String], numbered: bool, html: bool) -> String:
	var out: Array[String] = []
	for i in items.size():
		if html:
			out.append("<li>%s</li>" % items[i])
		else:
			var mark := "%d. " % (i + 1) if numbered else "- "
			out.append(mark + _indent(items[i], mark.length()))
	if html:
		var tag := "ol" if numbered else "ul"
		return "<%s>\n%s\n</%s>" % [tag, "\n".join(out), tag]
	return "\n".join(out)


static func _indent(text: String, width: int) -> String:
	var lines := text.split("\n")
	for i in range(1, lines.size()):
		if lines[i] != "":
			# Dopo il rientro una tabulazione varrebbe meno di 4 colonne: il codice si sposterebbe.
			lines[i] = " ".repeat(width) + lines[i].replace("\t", "    ")
	return "\n".join(lines)


# --- Testo ---


## Testo senza marcatura (la richiesta della persona): un capoverso per ogni blocco.
static func _plain(out: Array[String], text: String, html: bool) -> void:
	for block in _split_lines(text, true):
		out.append("<p>%s</p>" % _lines(block, true) if html else _lines(block, false))


## La marcatura dei testi del modello: capoversi, elenchi, grassetto e blocchi di codice.
static func _rich(text: String, html: bool) -> String:
	var out: Array[String] = []
	var para: Array[String] = []
	var items: Array[String] = []
	var lines := _clean(text).split("\n")
	var i := 0
	while i < lines.size():
		var line := lines[i].strip_edges()
		var close := _fence_end(lines, i) if line.begins_with(_FENCE) else -1
		var item := TutorText.bullet_text(line)
		if item == "" or close > 0:
			_flush_items(out, items, html)
		if item != "" or close > 0 or line == "":
			_flush_para(out, para, html)
		if close > 0:
			out.append(_code_block("\n".join(lines.slice(i + 1, close)), html))
			i = close
		elif item != "":
			items.append(_inline(item, html))
		elif line != "":
			para.append(_inline(line, html))
		i += 1
	_flush_para(out, para, html)
	_flush_items(out, items, html)
	return ("\n" if html else "\n\n").join(out)


## La riga che chiude il blocco aperto alla riga `from`, -1 se non si chiude (o se
## dopo ``` c'è altro testo con un accento grave: non è un'apertura).
static func _fence_end(lines: PackedStringArray, from: int) -> int:
	if lines[from].strip_edges().trim_prefix(_FENCE).contains("`"):
		return -1
	for i in range(from + 1, lines.size()):
		if lines[i].strip_edges() == _FENCE:
			return i
	return -1


static func _flush_para(out: Array[String], para: Array[String], html: bool) -> void:
	if not para.is_empty():
		out.append("<p>%s</p>" % "<br>\n".join(para) if html else "  \n".join(para))
		para.clear()


static func _flush_items(out: Array[String], items: Array[String], html: bool) -> void:
	if not items.is_empty():
		out.append(_list(items, false, html))
		items.clear()


static func _inline(line: String, html: bool) -> String:
	var runs: Array[Dictionary] = []
	for run in TutorText.bold_runs(line):
		if not runs.is_empty() and run.bold and runs[-1].bold:
			runs[-1].text += run.text  # In Markdown `**a****b**` non si legge.
		else:
			runs.append(run)
	var out := ""
	for i in runs.size():
		var text: String = runs[i].text
		if not runs[i].bold:
			out += _esc_inner(text, html)
		elif html:
			out += "<strong>%s</strong>" % _esc_inner(text, true)
		else:
			out += _md_bold(text, runs[i - 1].text.right(1) if i > 0 else "",
				runs[i + 1].text.left(1) if i + 1 < runs.size() else "")
	return out if html else _guard_start(out)


## Il grassetto in Markdown, fra i caratteri `before` e `after` ("" = bordo della riga). Gli
## spazi stanno fuori dagli asterischi; dove la sintassi non lo renderebbe (un segno
## all'interno del bordo e una lettera attaccata fuori, «**Crea (+)**poi») resta il testo semplice.
static func _md_bold(text: String, before: String, after: String) -> String:
	var inner := text.strip_edges()
	var lead := " " if text.left(1).strip_edges() == "" else ""
	var tail := " " if text.right(1).strip_edges() == "" else ""
	var word := RegEx.create_from_string("[\\p{L}\\p{N}]")
	var open := RegEx.create_from_string("^$|[\\s\\p{P}$+<=>^`|~]")
	var starts := word.search(inner.left(1)) != null or open.search(before + lead) != null
	var ends := word.search(inner.right(1)) != null or open.search(tail + after) != null
	return lead + ("**%s**" if starts and ends else "%s") % _esc_inner(inner, false) + tail


## Un blocco di codice com'è, con un recinto più lungo di ogni serie di ` che contiene.
static func _code_block(text: String, html: bool) -> String:
	if html:
		return "<pre><code>%s</code></pre>" % _esc(text, true)
	var fence := _FENCE
	while text.contains(fence):
		fence += "`"
	return "%s\n%s\n%s" % [fence, text, fence]


## Più righe senza marcatura, con gli a capo.
static func _lines(text: String, html: bool) -> String:
	var out: Array[String] = []
	for l in _split_lines(text, false):
		out.append(_esc(l, html))
	return ("<br>\n" if html else "  \n").join(out)


## I rientri (codice scritto nello scopo) diventano spazi che non si perdono.
static func _keep_indent(raw: String) -> String:
	var body := raw.lstrip(" \t")
	var indent := raw.left(raw.length() - body.length()).replace("\t", "    ")
	return char(0xA0).repeat(indent.length()) + body.strip_edges()


## Le righe non vuote di `text`, oppure (`blocks`) i blocchi separati da righe vuote.
static func _split_lines(text: String, blocks: bool) -> Array[String]:
	var out: Array[String] = []
	var open := false
	for raw in _clean(text).split("\n"):
		var line := _keep_indent(raw)
		if raw.strip_edges() == "":
			open = false
		elif blocks and open:
			out[-1] += "\n" + line
		else:
			out.append(line)
			open = true
	return out


## Una riga di testo resa innocua, anche se comincia come un elenco o un titolo.
static func _esc(text: String, html: bool) -> String:
	var out := _esc_inner(text, html)
	return out if html else _guard_start(out)


static func _esc_inner(text: String, html: bool) -> String:
	var out := _clean(text).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
	if html:
		return out.replace("\"", "&quot;").replace("'", "&#39;")
	for c in "\\`*_[]|~#$":
		out = out.replace(c, "\\" + c)
	return out


## `-`, `+`, `=` e «1.» a inizio riga diventerebbero elenchi, righe o titoli.
static func _guard_start(line: String) -> String:
	if line.left(1) in ["-", "+", "="]:
		return "\\" + line
	return RegEx.create_from_string("^(\\d+)([.)])").sub(line, "$1\\$2")


static func _page(title: String, body: String) -> String:
	return "\n".join(PackedStringArray(["<!DOCTYPE html>", "<html lang=\"%s\">" % TutorLang.current, "<head>", "<meta charset=\"utf-8\">",
		"<meta http-equiv=\"Content-Security-Policy\" content=\"default-src 'none'; style-src 'unsafe-inline'\">",
		"<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">",
		"<title>%s</title>" % _esc(title, true), "<style>%s</style>" % _STYLE, "</head>", "<body>", body + "</body>",
		"</html>", ""]))


static func _str(v: Variant) -> String:
	return (v as String).strip_edges() if v is String else ""


## A capo uniformi e nessun carattere di controllo (tranne tabulazioni e a capo).
static func _clean(text: String) -> String:
	var lf := text.replace("\r\n", "\n").replace("\r", "\n")
	return RegEx.create_from_string("[\\x01-\\x08\\x0B\\x0C\\x0E-\\x1F\\x7F]").sub(lf, "", true)


## Tutto su una riga, con gli spazi ridotti a uno.
static func _line(text: String) -> String:
	return RegEx.create_from_string("\\s+").sub(_clean(text), " ", true).strip_edges()


## Windows non vuole punti né spazi in fondo; un punto davanti nasconde il file.
static func _trim_name(text: String) -> String:
	return text.lstrip(" .").rstrip(" .")
