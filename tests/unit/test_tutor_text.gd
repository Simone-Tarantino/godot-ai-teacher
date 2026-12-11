extends GutTest
## TutorText: il testo di Claude diventa BBCode sicuro e facile da scorrere.


func _parsed(bbcode: String) -> String:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.text = bbcode
	var out := r.get_parsed_text()
	r.free()
	return out


func test_plain_line_is_unchanged() -> void:
	assert_eq(TutorText.to_bbcode("Crea un nodo CharacterBody2D."), "Crea un nodo CharacterBody2D.")


func test_every_bracket_from_the_model_is_escaped() -> void:
	for bad in ["[url=https://x]clic[/url]", "[img]res://icon.svg[/img]", "[color=red]rosso[/color]",
			"[b]grassetto[/b]", "[lb]", "a [ b ] c"]:
		var out := TutorText.to_bbcode(bad)
		assert_false(out.contains("[url") or out.contains("[img") or out.contains("[color") or out.contains("[b]g"), out)
		assert_eq(_parsed(out), bad, "shown literally: " + bad)


func test_double_stars_become_bold() -> void:
	assert_eq(TutorText.to_bbcode("Apri il pannello **Scene** e premi **+**."),
		"Apri il pannello [b]Scene[/b] e premi [b]+[/b].")
	assert_eq(_parsed(TutorText.to_bbcode("Apri **Scene**.")), "Apri Scene.")


func test_unbalanced_or_empty_stars_are_shown_literally() -> void:
	assert_eq(TutorText.to_bbcode("Un **solo segno"), "Un **solo segno")
	assert_eq(TutorText.to_bbcode("**a** e **b"), "[b]a[/b] e **b")
	assert_eq(TutorText.to_bbcode("vuoto **** qui"), "vuoto **** qui")
	assert_eq(TutorText.to_bbcode("riga **uno\ndue** riga"), "riga **uno\ndue** riga", "bold never spans lines")


func test_dash_lines_become_a_bullet_list_with_hanging_indent() -> void:
	var out := TutorText.to_bbcode("Il punto.\n- primo\n- **secondo**\nFine.")
	assert_eq(out, "Il punto.\n[ul]primo\n[b]secondo[/b][/ul]\nFine.")
	assert_eq(TutorText.to_bbcode("• a\n• b"), "[ul]a\nb[/ul]")


func test_line_breaks_kept_and_three_or_more_collapsed() -> void:
	assert_eq(TutorText.to_bbcode("uno\ndue"), "uno\ndue")
	assert_eq(TutorText.to_bbcode("uno\n\n\n\ndue"), "uno\n\ndue")
	assert_eq(TutorText.to_bbcode("  \n uno \n\n"), "uno")
	assert_eq(TutorText.to_bbcode("a\r\nb"), "a\nb")


func test_lead_is_bold_and_text_follows() -> void:
	assert_eq(TutorText.lead("Non ancora:", "Manca il nodo.\n- uno"), "[b]Non ancora:[/b] Manca il nodo.\n[ul]uno[/ul]")
	assert_eq(_parsed(TutorText.lead("Fatto:", "Ok [x].")), "Fatto: Ok [x].")
	assert_eq(TutorText.lead("Fatto:", ""), "[b]Fatto:[/b]")


func test_numbered_item_has_a_bold_accent_number() -> void:
	var out := TutorText.numbered(2, "Premi **Create**.", Color(1, 0, 0))
	assert_eq(out, "[color=#ff0000][b]2.[/b][/color] Premi [b]Create[/b].")
	assert_eq(_parsed(out), "2. Premi Create.")


func test_structured_explanation_title_summary_points_and_try_it() -> void:
	var data := {"title": "Pulsante +", "summary": "Aggiunge un nodo alla scena.",
		"points": ["Apre **Create New Node**.", "Il nodo va sotto quello selezionato."], "try_it": "Premilo e cerca Sprite2D."}
	var out := TutorText.explain(data)
	assert_eq(out, "[b]Pulsante +[/b]\nAggiunge un nodo alla scena.\n[ul]Apre [b]Create New Node[/b].\nIl nodo va sotto quello selezionato.[/ul]\n\n[b]Prova:[/b] Premilo e cerca Sprite2D.")
	data.try_it = ""
	assert_false(TutorText.explain(data).contains("Prova:"))


func test_old_explanation_with_only_text_is_one_block() -> void:
	assert_eq(TutorText.explain({"text": "Un pulsante [x]."}), "Un pulsante [lb]x].")
	assert_eq(TutorText.explain({"summary": "Solo la frase del catalogo."}), "Solo la frase del catalogo.")
	assert_eq(TutorText.explain({}), "")
	assert_eq(TutorText.explain({"title": 3, "points": "no"}), "", "wrong types never crash")


func test_plain_explanation_for_the_regeneration_prompt() -> void:
	var data := {"title": "T", "summary": "S.", "points": ["a", "b"], "try_it": "p"}
	assert_eq(TutorText.explain_plain(data), "T\nS.\n- a\n- b\nProva: p")
	assert_eq(TutorText.explain_plain({"text": " vecchio "}), "vecchio")
	assert_eq(TutorText.explain_plain({"summary": "Frase."}), "Frase.")
	assert_eq(TutorText.explain_plain({}), "")


# --- Riferimenti cliccabili: [[id|testo visibile]] ---

const ACCENT := Color(0.2, 0.4, 0.6)


func _links() -> Dictionary:
	return {"ids": ["scene_dock", "scene_dock.add_node_button", "main_screen.2d"], "color": ACCENT}


func _link_label(bbcode: String) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.text = bbcode
	return autofree(r)


func test_marker_with_a_known_id_becomes_an_underlined_accent_link_with_a_hint() -> void:
	var out := TutorText.to_bbcode("Premi [[scene_dock.add_node_button|il pulsante +]] in alto.", _links())
	assert_string_contains(out, "[url=scene_dock.add_node_button]")
	assert_string_contains(out, "[color=#%s]" % ACCENT.to_html(false))
	assert_string_contains(out, "[u]il pulsante +[/u]")
	assert_string_contains(out, "[hint=\"%s\"]" % TutorText.LINK_HINT)
	assert_eq(TutorText.LINK_HINT, "Mostra dov'è")
	assert_eq(_parsed(out), "Premi il pulsante + in alto.", "only the visible text is shown")


func test_link_text_is_escaped_and_cannot_inject_bbcode() -> void:
	var out := TutorText.to_bbcode("Vedi [[scene_dock|Scene [url=https://x]clic[/url] [img]a[/img]]] ora.", _links())
	assert_false(out.contains("[url=https"), out)
	assert_false(out.contains("[img]"), out)
	var bad := TutorText.to_bbcode("[[scene_dock]evil[url=x]|Scene]]", _links())
	assert_false(bad.contains("[url=scene_dock]evil"), bad)
	assert_false(bad.contains("[url=x]"), bad)


func test_unknown_or_malformed_ids_become_plain_visible_text() -> void:
	for raw in ["[[inventato.del_tutto|Pannello X]]", "[[Scene Dock|Pannello X]]", "[[scene_dock;x|Pannello X]]",
			"[[|Pannello X]]", "[[scene_tree.node|Pannello X]]"]:
		var out := TutorText.to_bbcode("Apri " + raw + ".", _links())
		assert_false(out.contains("[url"), raw + " -> " + out)
		assert_eq(_parsed(out), "Apri Pannello X.", raw)


func test_without_links_markers_are_left_as_written() -> void:
	# Testi dei passi e fumetto «Cos'è questo?»: nessuna trasformazione.
	var raw := "Premi [[scene_dock|Scene]]."
	assert_false(TutorText.to_bbcode(raw).contains("[url"))
	assert_eq(_parsed(TutorText.to_bbcode(raw)), raw)
	assert_eq(_parsed(TutorText.explain({"title": "T", "summary": raw, "points": [], "try_it": ""})), "T\n" + raw)


func test_links_live_with_bold_and_lists() -> void:
	var out := TutorText.to_bbcode("Prima riga con **Scene**.\n- Apri [[scene_dock|**Scene**]] e poi **[[main_screen.2d|2D]]**.\n- Fine.",
		_links())
	assert_string_contains(out, "[b]Scene[/b]")
	assert_string_contains(out, "[ul]")
	assert_string_contains(out, "[u]Scene[/u]", "stars inside the visible text are dropped")
	assert_string_contains(out, "[b][url=main_screen.2d]")
	assert_eq(_parsed(out).count("**"), 0)
	assert_eq(out.count("[url="), 2)


func test_two_links_on_a_line_and_meta_is_the_id() -> void:
	var r := _link_label(TutorText.to_bbcode("[[scene_dock|Scene]] e [[main_screen.2d|2D]]", _links()))
	assert_eq(r.get_parsed_text(), "Scene e 2D")


func test_explain_and_lead_pass_the_links_through() -> void:
	var data := {"title": "Il [[scene_dock|pannello]]", "summary": "Vedi [[scene_dock|Scene]].",
		"points": ["Premi [[scene_dock.add_node_button|+]].", "Due."], "try_it": "Apri [[main_screen.2d|2D]]."}
	var out := TutorText.explain(data, _links())
	assert_eq(out.count("[url="), 4)
	assert_string_contains(TutorText.lead("Prova:", "Apri [[main_screen.2d|2D]].", _links()), "[url=main_screen.2d]")


func test_strip_links_keeps_only_the_visible_text() -> void:
	assert_eq(TutorText.strip_links("Premi [[scene_dock.add_node_button|il pulsante +]] e [[x y|Z]]."),
		"Premi il pulsante + e Z.")
	assert_eq(TutorText.strip_links("Nessun marcatore [qui]."), "Nessun marcatore [qui].")


func test_old_answers_without_markers_render_as_before() -> void:
	var data := {"title": "Il nodo", "summary": "Mostra **un'immagine**.", "points": ["Uno.", "Due."], "try_it": "Prova."}
	assert_eq(TutorText.explain(data, _links()), TutorText.explain(data))


func test_a_bracket_inside_the_visible_text_leaves_the_marker_literal() -> void:
	for raw in ["Vedi [[scene_dock|x[y]] ora.", "Vedi [[scene_dock|[Scene]] ora.", "Vedi [[scene_dock|a [b] c]] ora."]:
		var out := TutorText.to_bbcode(raw, _links())
		assert_false(out.contains("[url"), raw + " -> " + out)
		assert_eq(_parsed(out), raw, "shown literally: " + raw)
	assert_eq(TutorText.strip_links("Vedi [[scene_dock|x[y]] ora."), "Vedi [[scene_dock|x[y]] ora.")
	var ok := TutorText.to_bbcode("[[scene_dock|Scene]] e [[inspector|x[y]]", {"ids": ["scene_dock", "inspector"], "color": ACCENT})
	assert_eq(ok.count("[url="), 1)
	assert_eq(_parsed(ok), "Scene e [[inspector|x[y]]")
