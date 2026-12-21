class_name TokenUsage
extends RefCounted
## I token usati dalle richieste al modello: `sent` (istruzioni, progetto, domanda, anche se il
## fornitore li legge dalla sua cache) e `received` (la risposta, ragionamento compreso).
## `partial`: di qualche richiesta il consumo non si sa (annullata, scaduta, o il fornitore non
## l'ha detto), quindi il totale è un minimo. Niente prezzi: cambiano per modello e nel tempo.

var sent := 0
var received := 0
var partial := false


## Il consumo dichiarato da una risposta HTTP `body` (già letta): {"sent", "received"}, o {} se manca.
static func read(body: Variant) -> Dictionary:
	var u: Variant = body.get("usage") if body is Dictionary else null
	if not u is Dictionary:
		return {}
	if u.has("prompt_tokens"):  # Formato compatibile OpenAI.
		var prompt := _count(u.get("prompt_tokens"))
		# Gemini lascia il ragionamento fuori da completion_tokens, ma non dal totale.
		return {"sent": prompt, "received": maxi(_count(u.get("completion_tokens")), _count(u.get("total_tokens")) - prompt)}
	if not u.has("input_tokens"):
		return {}
	# Anthropic: con un modello di riserva `usage` descrive solo l'ultimo tentativo, `iterations` tutti.
	var parts: Array = [u]
	if u.get("iterations") is Array and not u.iterations.is_empty():
		parts = u.iterations
	var out := {"sent": 0, "received": 0}
	for p in parts:
		if p is Dictionary:
			for k in ["input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens"]:
				out.sent += _count(p.get(k))
			out.received += _count(p.get("output_tokens"))
	return out


## `used`: quello di `read`; {} = consumo sconosciuto.
func add(used: Dictionary) -> void:
	if used.is_empty():
		partial = true
		return
	sent += _count(used.get("sent"))
	received += _count(used.get("received"))


func total() -> int:
	return sent + received


## Non c'è niente da dire: nessuna richiesta, o solo risposte già in cache.
func is_empty() -> bool:
	return total() == 0 and not partial


## «42.000 token (38.000 inviati, 4.000 ricevuti)» dentro `template`, o `template_partial` se è un minimo.
func text(template: String, template_partial: String) -> String:
	return TutorLang.t(template_partial if partial else template) \
		% [TutorLang.integer(total()), TutorLang.integer(sent), TutorLang.integer(received)]


func to_dict() -> Dictionary:
	return {"sent": sent, "received": received, "partial": partial}


## `d` assente o rovinato: consumo sconosciuto se `had_requests`, altrimenti zero.
static func from_dict(d: Variant, had_requests: bool) -> TokenUsage:
	var u := TokenUsage.new()
	if d is Dictionary:
		u.sent = _count(d.get("sent"))
		u.received = _count(d.get("received"))
		u.partial = d.get("partial") == true
	else:
		u.partial = had_requests
	return u


static func _count(v: Variant) -> int:
	return maxi(0, int(v)) if v is int or (v is float and is_finite(v) and absf(v) < 1.0e15) else 0
