extends GutTest
## "Cos'è questo?" con TutorAI e ClaudeClient veri (trasporto finto, cache in
## user://): dopo una rigenerazione riuscita, cliccare di nuovo lo stesso
## controllo mostra il testo nuovo senza chiamare Claude; svuotare la cache
## rimette la descrizione del catalogo.

const PATH := "user://test_explore_regenerate/responses.json"
const KNOWN_ID := "scene_dock.add_node_button"


class FakeCatalog:
	var exact := {}

	func identify_exact(c: Control) -> String:
		return exact.get(c, "")

	func identify(c: Control) -> String:
		return exact.get(c, "")


var root: Control
var known: Button
var unknown: Button
var client: ClaudeClient
var mode: ExploreMode
var sent: Array = []
var replies: Array = []


func before_each() -> void:
	sent = []
	replies = []
	root = Control.new()
	root.size = Vector2(400, 300)
	add_child_autofree(root)
	known = _button(Vector2(10, 10), "+")
	unknown = _button(Vector2(100, 10), "Ciao")
	var catalog := FakeCatalog.new()
	catalog.exact[known] = KNOWN_ID
	client = ClaudeClient.new()
	add_child_autofree(client)
	client.settings_reader = func(): return {"api_key": "k", "model": "claude-opus-5-5", "consent": true}
	client.transport = func(req: Dictionary, _handle = null) -> Array:
		sent.append(req)
		if replies.is_empty():
			return [HTTPRequest.RESULT_CANT_CONNECT, 0, ""]
		var body := JSON.stringify({"stop_reason": "end_turn",
			"content": [{"type": "text", "text": JSON.stringify({"title": "Titolo", "summary": replies.pop_front(),
				"points": ["Primo punto.", "Secondo punto."], "try_it": ""})}]})
		return [HTTPRequest.RESULT_SUCCESS, 200, body]
	client.cache = ResponseCache.new(PATH)
	client.cache.clear()
	mode = ExploreMode.new()
	mode.search_root = root
	add_child_autofree(mode)
	mode.setup(catalog, TutorAI.new(client), null, [])
	mode.active = true


func after_each() -> void:
	mode.active = false
	client.cache.clear()


func after_all() -> void:
	DirAccess.remove_absolute(PATH.get_base_dir())


func _button(pos: Vector2, text: String) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(40, 20)
	b.text = text
	root.add_child(b)
	return b


func _click(c: Control) -> void:
	mode.click_at(c.get_global_rect().get_center())


func _frames(n := 3) -> void:
	for i in n:
		await get_tree().process_frame


func _regenerate(comment: String) -> void:
	var b := mode.get_bubble()
	b.regen_button.pressed.emit()
	b.comment_field.text = comment
	b.send_button.pressed.emit()
	await _frames()


func test_claude_explained_control_shows_the_regenerated_text_next_time_without_calling() -> void:
	replies = ["Prima.", "Seconda, più chiara."]
	_click(unknown)
	await _frames()
	assert_string_contains(mode.get_bubble_text(), "Prima.")
	await _regenerate("non capisco")
	assert_string_contains(mode.get_bubble_text(), "Seconda, più chiara.")
	assert_eq(sent.size(), 2)
	mode.close_bubble()
	_click(unknown)
	await _frames()
	assert_string_contains(mode.get_bubble_text(), "Seconda, più chiara.")
	assert_eq(sent.size(), 2, "served from the cache")


func test_failed_regeneration_is_not_remembered() -> void:
	replies = ["Prima."]
	_click(unknown)
	await _frames()
	await _regenerate("x")  # nessuna risposta: errore di rete
	assert_string_contains(mode.get_bubble_text(), "Prima.")
	assert_eq(mode.get_bubble().status.text, ClaudeClient.ERR_NETWORK)
	mode.close_bubble()
	_click(unknown)
	await _frames()
	assert_string_contains(mode.get_bubble_text(), "Prima.")
	assert_eq(sent.size(), 2)


func test_catalog_control_shows_the_regenerated_text_until_the_cache_is_cleared() -> void:
	replies = ["Il + aggiunge un nodo alla scena, detto meglio."]
	_click(known)
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc)
	await _regenerate("")
	assert_string_contains(mode.get_bubble_text(), "Il + aggiunge un nodo alla scena, detto meglio.")
	assert_eq(sent.size(), 1)
	var body: Dictionary = JSON.parse_string(sent[0].body)
	assert_string_contains(body.messages[0].content, JSON.stringify(TutorIds.TARGETS[KNOWN_ID].desc))
	mode.close_bubble()
	_click(known)
	assert_string_contains(mode.get_bubble_text(), "Il + aggiunge un nodo alla scena, detto meglio.", "instant, no call")
	await _frames()
	assert_eq(sent.size(), 1)
	client.cache.clear()  # *Svuota la cache*
	_click(known)
	assert_eq(mode.get_bubble_text(), TutorIds.TARGETS[KNOWN_ID].desc)
