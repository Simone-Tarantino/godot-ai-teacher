extends GutTest
## TutorialDocument: un passo o tutto il tutorial in Markdown e HTML, con il testo del
## modello sempre innocuo. TutorExporter: nome proposto, estensione, errori di scrittura.

const HOSTILE := "<script>alert('x')</script> [link](http://x) a|b `code` *em* _u_ # & \\ $x$ ~~s~~ è così"


class FakeDialog:
	var title := ""
	var current_file := ""
	## Come EditorFileDialog: il filtro scelto torna il primo solo se l'elenco cambia davvero.
	var filter := 0
	var filters := PackedStringArray():
		set(v):
			if v != filters:
				filter = 0
			filters = v
	var shown := 0

	func popup_file_dialog() -> void:
		shown += 1


var dir := ""


func before_each() -> void:
	dir = OS.get_temp_dir().path_join("tutor_export_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(dir)


func after_each() -> void:
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _state() -> TutorialState:
	var steps: Array = []
	for i in 4:
		steps.append({"id": "s%d" % i, "title": "Titolo %d" % i, "learn": "Nozione %d" % i})
	var st := TutorialState.from_outline("Un personaggio che corre", {"title": "Personaggio 2D", "steps": steps})
	st.steps[0].status = "done_differently"
	st.steps[0].detail = {"kind": "code", "explanation": "Serve un **corpo** fisico.\nSi muove da solo.",
		"instructions": ["Apri lo script.", "Scrivi il movimento."],
		"highlights": [{"target": "x", "arg": "", "text": "Il pannello Scene"}],
		"check": {"type": "ai_code"},
		"code": {"script_path": "res://my_player.gd", "goal": "muovere il nodo", "concepts": ["velocity", "move_and_slide"]}}
	st.steps[1].status = "skipped"
	st.steps[2].detail = {"kind": "action", "explanation": "Vecchio passo.", "highlights": []}
	st.current = 2
	return st


func _with(explanation: String, instructions: Array = []) -> TutorialState:
	var st := _state()
	st.steps[0].detail.explanation = explanation
	st.steps[0].detail.instructions = instructions
	return st


func _md(st: TutorialState, index := 0) -> String:
	return TutorialDocument.build(st, index, TutorialDocument.MARKDOWN)


func _html(st: TutorialState, index := 0) -> String:
	return TutorialDocument.build(st, index, TutorialDocument.HTML)


## I tag usati nel corpo della pagina: devono essere solo quelli di TutorialDocument.
func _tags(html: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string("</?([a-zA-Z0-9]+)").search_all(html.get_slice("<body>", 1)):
		if not out.has(m.get_string(1)):
			out.append(m.get_string(1))
	return out


func test_step_in_markdown() -> void:
	assert_eq(_md(_state()), "\n".join(["# Passo 1: Titolo 0", "", "**Tutorial:** Personaggio 2D", "",
		"**Stato:** Fatto diversamente", "", "**Cosa impari:** Nozione 0", "", "## Perché", "",
		"Serve un **corpo** fisico.  ", "Si muove da solo.", "", "## Cosa fare", "", "1. Apri lo script.",
		"2. Scrivi il movimento.", "", "## Codice da scrivere", "", "- **Script:** res://my\\_player.gd",
		"- **Scopo:** muovere il nodo", "- **Concetti:** velocity, move\\_and\\_slide", "", "## Dove guardare", "",
		"- Il pannello Scene", ""]))


func test_step_in_html() -> void:
	var h := _html(_state())
	assert_true(h.begins_with("<!DOCTYPE html>"))
	for s in ["<html lang=\"it\">", "<meta charset=\"utf-8\">", "<title>Passo 1: Titolo 0</title>", "@media print",
			"<h2>Perché</h2>", "Serve un <strong>corpo</strong> fisico.<br>", "<ol>\n<li><p>Apri lo script.</p></li>",
			"res://my_player.gd", "<h2>Dove guardare</h2>"]:
		assert_string_contains(h, s)
	for s in ["http://", "https://", "src=", "<script", "<link"]:
		assert_false(h.contains(s), "one file, no outside resources: " + s)


func test_whole_tutorial() -> void:
	var m := _md(_state(), -1)
	for s in ["# Personaggio 2D\n", "## Richiesta iniziale\n\nUn personaggio che corre", "## Indice\n\n1. Titolo 0 — fatto diversamente",
			"2. Titolo 1 — saltato", "3. Titolo 2 — da fare (passo corrente)", "4. Titolo 3 — da fare",
			"## Passo 1: Titolo 0", "### Cosa fare", "## Passo 4: Titolo 3"]:
		assert_string_contains(m, s)
	assert_eq(m.count(TutorialDocument.NOT_PREPARED), 1, "the future one, not the skipped one")
	assert_string_contains(m.get_slice("## Passo 4", 1), "Nozione 3")
	assert_string_contains(m.get_slice("## Passo 4", 1), TutorialDocument.NOT_PREPARED)
	var h := _html(_state(), -1)
	for i in range(1, 5):
		assert_string_contains(h, "<a href=\"#passo-%d\">" % i)
		assert_string_contains(h, "<h2 id=\"passo-%d\">" % i)
	assert_string_contains(h, "<em>Passo non ancora preparato</em>")


func test_building_does_not_change_the_state() -> void:
	var st := _state()
	var before := st.to_dict()
	_md(st, -1)
	_html(st, -1)
	assert_eq(st.to_dict(), before)


func test_old_step_without_instructions() -> void:
	var m := _md(_state(), 2)
	assert_string_contains(m, "## Spiegazione\n\nVecchio passo.")
	assert_false(m.contains("## Cosa fare"))
	assert_false(m.contains("## Codice"))


func test_wrong_shapes_do_not_break() -> void:
	var st := _state()
	st.steps[0].detail = {"kind": "code", "explanation": null, "instructions": "no", "highlights": {"a": 1}, "code": [1]}
	assert_string_contains(_md(st), "# Passo 1")
	st.steps[0].detail = {"kind": "code", "instructions": [1, null, ""], "code": {"concepts": "x", "goal": 3}}
	assert_false(_html(st).contains("null"))
	assert_string_contains(TutorialDocument.build(TutorialState.new(), -1, "md"), "# Tutorial")


## Il testo ostile in ogni campo che viene dal modello o dalla persona.
func _hostile() -> TutorialState:
	var st := _state()
	st.title = HOSTILE
	st.request = HOSTILE
	st.steps[0].title = HOSTILE
	st.steps[0].learn = HOSTILE
	st.steps[0].detail = {"kind": "code", "explanation": HOSTILE + "\n- " + HOSTILE, "instructions": [HOSTILE],
		"highlights": [{"text": HOSTILE}], "code": {"script_path": HOSTILE, "goal": HOSTILE, "concepts": [HOSTILE]}}
	return st


func test_hostile_text_is_inert_in_html() -> void:
	for index in [0, -1]:
		var h := _html(_hostile(), index)
		assert_false(h.to_lower().contains("<script"))
		assert_string_contains(h, "&lt;script&gt;alert(&#39;x&#39;)&lt;/script&gt;")
		assert_string_contains(h, "è così")
		for t in _tags(h):
			assert_has(["h1", "h2", "h3", "p", "strong", "em", "ol", "ul", "li", "a", "br", "body", "html"], t)


func test_hostile_text_is_inert_in_markdown() -> void:
	for index in [0, -1]:
		var m := _md(_hostile(), index)
		assert_false(m.contains("<"), "no raw HTML")
		assert_string_contains(m, "&lt;script&gt;alert('x')&lt;/script&gt; \\[link\\](http://x) a\\|b \\`code\\` \\*em\\* \\_u\\_ \\# &amp; \\\\ \\$x\\$ \\~\\~s\\~\\~ è così")
		var bare := RegEx.create_from_string("(?<!\\\\)[`\\[\\]|~_$]")
		assert_null(bare.search(m), "every sign is escaped")


func test_model_text_does_not_start_lists_headings_or_rules() -> void:
	var m := _md(_with("--- riga\n1. numero\n# titolo\n+ più\n=== x\n> cita", ["Fai"]))
	for s in ["\\--- riga", "1\\. numero", "\\# titolo", "\\+ più", "\\=== x", "&gt; cita"]:
		assert_string_contains(m, s)


func test_bold_bullets_and_unpaired_stars_follow_the_panel() -> void:
	var st := _with("Prima:\n- **uno**\n• due\nresta ** solo", ["Premi ** Create ** ora"])
	var m := _md(st)
	assert_string_contains(m, "Prima:\n\n- **uno**\n- due\n\nresta \\*\\* solo")
	assert_string_contains(m, "1. Premi  **Create**  ora")
	var h := _html(st)
	assert_string_contains(h, "<ul>\n<li><strong>uno</strong></li>\n<li>due</li>\n</ul>")
	assert_string_contains(h, "resta ** solo")


func test_bold_that_markdown_would_not_render_loses_its_stars() -> void:
	for pair in [["Premi **Crea (+)**poi", "Premi Crea (+)poi"], ["a**(x)** b", "a(x) b"],
			["Premi **Crea (+)** poi", "Premi **Crea (+)** poi"], ["Premi **Crea (+)**.", "Premi **Crea (+)**."],
			["**(x)**", "**(x)**"], ["a**b**c", "a**b**c"], ["**a****b**", "**ab**"], ["«**+**»", "«**+**»"]]:
		assert_string_contains(_md(_with(pair[0], ["Fai"])), "## Perché\n\n%s\n" % pair[1])
	assert_string_contains(_html(_with("**Crea (+)**poi", ["Fai"])), "<strong>Crea (+)</strong>poi")


func test_multiline_code_keeps_its_shape() -> void:
	var code := "func _ready():\n\tif a < b:\n\t\tprint(\"```\", $Nodo)"
	var st := _with("Così:\n```gdscript\n%s\n```\nFine." % code, ["Scrivi:\n```\nif x:\n\tpass\n```"])
	var m := _md(st)
	assert_string_contains(m, "Così:\n\n````\n%s\n````\n\nFine." % code)
	assert_string_contains(m, "1. Scrivi:\n\n   ```\n   if x:\n       pass\n   ```")
	var h := _html(st)
	assert_string_contains(h, "<pre><code>func _ready():\n\tif a &lt; b:\n\t\tprint(&quot;```&quot;, $Nodo)</code></pre>")
	var open := _md(_with("```\n<b>mai chiuso</b>", ["Fai"]))
	assert_string_contains(open, "\\`\\`\\`  \n&lt;b&gt;mai chiuso", "an unclosed fence is plain text")


func test_multiline_goal_keeps_lines_and_indent() -> void:
	var st := _state()
	st.steps[0].detail.code.goal = "if x:\n\tpass\n- fine"
	var nb := char(0xA0).repeat(4)
	assert_string_contains(_md(st), "- **Scopo:** if x:  \n  " + nb + "pass  \n  \\- fine")
	assert_string_contains(_html(st), "if x:<br>\n" + nb + "pass<br>\n- fine")


func test_line_breaks_in_titles_stay_on_one_line() -> void:
	var st := _state()
	st.steps[0].title = "A\n\n# B\r\nC"
	assert_true(_md(st).begins_with("# Passo 1: A \\# B C\n"))


func test_file_names() -> void:
	var st := _state()
	assert_eq(TutorialDocument.file_name(st, -1), "Personaggio 2D")
	assert_eq(TutorialDocument.file_name(st, 0), "Passo 1 - Titolo 0")
	for pair in [["", "Tutorial"], ["  ../..  ", "Tutorial"], ["a/b\\c:d*e?f\"g<h>i|j", "a b c d e f g h i j"],
			["Menù\ne città.", "Menù e città"], ["///", "Tutorial"], [".nascosto", "nascosto"], ["CON", "Tutorial CON"],
			["nul.x", "Tutorial nul.x"], ["Console", "Console"], ["a\u202Eb", "ab"]]:
		st.title = pair[0]
		assert_eq(TutorialDocument.file_name(st, -1), pair[1], pair[0])
	st.title = "è".repeat(500)
	assert_eq(TutorialDocument.file_name(st, -1).length(), 80)
	st.title = "🙂".repeat(500)
	assert_lt(TutorialDocument.file_name(st, -1).to_utf8_buffer().size(), 201)
	st.steps[0].title = ""
	assert_eq(TutorialDocument.file_name(st, 0), "Passo 1")


# --- TutorExporter ---


func _exporter(st: TutorialState, index := -1) -> TutorExporter:
	var e := TutorExporter.new()
	var d := FakeDialog.new()
	e.setup(d)
	watch_signals(e)
	e.open(st, index)
	assert_eq(d.shown, 1)
	assert_eq(d.current_file, TutorialDocument.file_name(st, index) + ".md")
	return e


func test_export_writes_the_format_of_the_extension() -> void:
	var st := _state()
	var e := _exporter(st)
	for pair in [["a.md", "md"], ["b.HTML", "html"], ["c.htm", "html"], ["d.markdown", "md"]]:
		var path := dir.path_join(pair[0])
		e.save(path)
		assert_signal_emitted_with_parameters(e, "exported", [path])
		assert_eq(FileAccess.get_file_as_string(path), TutorialDocument.build(st, -1, pair[1]))
	assert_signal_not_emitted(e, "failed")


func test_the_last_format_is_proposed_again_on_a_fresh_filter() -> void:
	var e := TutorExporter.new()
	var d := FakeDialog.new()
	e.setup(d)
	e.open(_state(), -1)
	e.save(dir.path_join("a.html"))
	d.filter = 2
	e.open(_state(), -1)
	assert_eq(d.current_file, "Personaggio 2D.html")
	assert_eq(d.filters, PackedStringArray(TutorExporter.FILTERS))
	assert_eq(d.filter, 0, "the old filter would add its own extension")


func test_missing_or_other_extension_becomes_markdown_without_overwriting() -> void:
	var e := _exporter(_state(), 0)
	e.save(dir.path_join("guida"))
	assert_true(FileAccess.file_exists(dir.path_join("guida.md")))
	e.save(dir.path_join("livello 1.5"))
	assert_true(FileAccess.file_exists(dir.path_join("livello 1.5.md")))
	var before := FileAccess.get_file_as_string(dir.path_join("guida.md"))
	e.open(_state(), -1)
	e.save(dir.path_join("guida"))
	assert_signal_emitted(e, "failed")
	assert_eq(FileAccess.get_file_as_string(dir.path_join("guida.md")), before)


func test_write_error_is_reported() -> void:
	var e := _exporter(_state())
	e.save(dir.path_join("non/esiste/a.md"))
	assert_signal_emitted(e, "failed")
	assert_signal_not_emitted(e, "exported")
	assert_string_contains(get_signal_parameters(e, "failed")[0], "Non riesco a scrivere")


func test_the_exported_state_is_the_one_of_the_click() -> void:
	var st := _state()
	var before := _md(st, -1)
	var e := _exporter(st)
	st.close_current("done")
	e.save(dir.path_join("a.md"))
	assert_eq(FileAccess.get_file_as_string(dir.path_join("a.md")), before)


# --- Pannello ---


func _dock(st: TutorialState) -> TutorDock:
	var dock := TutorDock.new()
	add_child_autofree(dock)
	watch_signals(dock)
	dock.show_outline(st)
	dock.show_step(st.current_step())
	return dock


func test_buttons_ask_for_the_shown_step_or_the_whole_tutorial() -> void:
	var st := _state()
	var dock := _dock(st)
	dock.set_busy(true)
	assert_false(dock.card.export_button.disabled, "no model call: available while waiting")
	dock.card.export_button.pressed.emit()
	assert_signal_emitted_with_parameters(dock, "export_requested", [st, 2])
	dock.outline_box.export_button.pressed.emit()
	assert_signal_emitted_with_parameters(dock, "export_requested", [st, -1])
	dock.open_review(0)
	assert_true(dock.review_card.export_button.is_visible_in_tree())
	dock.review_card.export_button.pressed.emit()
	assert_signal_emitted_with_parameters(dock, "export_requested", [st, 0])


func test_finished_tutorial_can_still_be_exported() -> void:
	var st := _state()
	var dock := _dock(st)
	st.close_current("done")
	st.close_current("done")
	dock.show_outline(st)
	dock.show_finished()
	assert_true(dock.outline_box.export_button.is_visible_in_tree())


func test_result_is_said_without_offering_to_retry_the_engine() -> void:
	var dock := _dock(_state())
	dock.show_exported("/tmp/a.md")
	assert_string_contains(dock.export_label.text, "«a.md» in /tmp")
	dock.show_export_error("Non riesco a scrivere")
	assert_true(dock.export_label.is_visible_in_tree())
	assert_eq(dock.export_label.get_theme_color("font_color"), dock.palette.error)
	assert_false(dock.get_button("retry").visible)
	dock.card.export_button.pressed.emit()
	assert_false(dock.export_label.visible, "a new export clears the old result")


func test_result_is_inside_the_visible_panel_and_does_not_move_the_text() -> void:
	var holder := PanelContainer.new()
	holder.size = Vector2(320, 700)
	add_child_autofree(holder)
	var dock := TutorDock.new()
	holder.add_child(dock)
	var st := _state()
	st.steps[0].detail.explanation = "Una frase lunga da leggere.\n".repeat(40)
	dock.show_outline(st)
	dock.show_step(st.current_step())
	dock.open_review(0)
	for i in 3:
		await get_tree().process_frame
	dock._scroll.scroll_vertical = 300
	await get_tree().process_frame
	var reading := dock.review_card.explanation.global_position.y
	for show_it in [dock.show_exported.bind("/una/cartella/molto/lunga".repeat(12) + "/a.md"),
			dock.show_export_error.bind("Non riesco a scrivere «a.md» (File not found). Prova un'altra cartella.")]:
		show_it.call()
		for i in 3:
			await get_tree().process_frame
		var r := dock.export_label.get_global_rect()
		assert_gt(r.size.y, 0.0)
		assert_true(holder.get_global_rect().encloses(r), str(r))
		assert_false(dock._scroll.get_global_rect().intersects(r), "outside the scrolling area")
		assert_eq(dock.review_card.explanation.global_position.y, reading, "the text stays where it was")
		assert_lt(holder.size.y, 701.0)


func test_how_long_the_result_stays() -> void:
	var st := _state()
	var dock := _dock(st)
	dock.show_exported("/tmp/a.md")
	dock.set_busy(true)
	dock.show_outline(st)
	assert_true(dock.export_label.visible, "the engine's work does not clear it")
	assert_false(dock._export_timer.is_stopped())
	dock._export_timer.timeout.emit()
	assert_false(dock.export_label.visible)
	dock.show_exported("/tmp/a.md")
	dock.show_export_error("errore")
	assert_true(dock._export_timer.is_stopped(), "an error stays")
	dock.show_outline(_state())
	assert_false(dock.export_label.visible, "a new tutorial")
