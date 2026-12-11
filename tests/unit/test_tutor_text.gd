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
