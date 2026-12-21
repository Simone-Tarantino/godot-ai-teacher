extends GutTest
## Le traduzioni: la ricerca dei testi nel codice, la coerenza delle tabelle, TutorLang,
## i testi composti, i documenti, le istruzioni al modello e la cache in inglese. Le viste sono in
## test_tutor_lang_views.gd.

const PLACEHOLDER := "%[-+0-9.]*[a-z%]"
const ROOT := "res://addons/godot_ai_teacher/"
## Letterali che sembrano testi ma non sono per la persona: parole tecniche, icone e nodi di
## Godot, nomi propri. Se un testo nuovo deve stare qui, non si traduce.
const NOT_TEXT := ["EditorDock", "api key", "arg ", "in dialog", " id=\"%s\"", "[tutor-probe] ", "English", "Italiano",
	"Anthropic (Claude)", "Anthropic", "OpenAI (GPT)", "OpenAI", "DeepSeek", "Google (Gemini)", "Google",
	"Z.ai (GLM)", "Z.ai", "sk-ant-…", "sk-…", "AIza…", "GODOT_AI_TEACHER_DOCTOR", "TutorEscEar", "ExploreInterceptor",
	"TutorGameProbe", "TutorOverlay", "TutorAskWindow", "TutorCropWindow", "TutorPreviewWindow",
	"*.md ; Markdown", "*.html ; HTML", "*.png, *.jpg, *.jpeg ; ", "Vector2i?|Vector3i?|Vector4i?|Color|Rect2i?",
	"Reload", "Info", "Image", "RegionEdit", "MainMovieWrite", "Load", "CollapseTree", "ExpandTree", "New",
	"History", "Remove", "GuiTreeArrowDown", "GuiTreeArrowRight", "Mark", "Title", "Open", "NextFrame", "Back",
	"Forward", "ImportCheck", "Tools", "GuiVisibilityVisible", "GuiVisibilityHidden", "Help", "Edit", "Editor",
	"Label", "EditorFonts", "FlatButton", "Close", "Play", "Pause", "Save", "Stop", "Add", "EditorIcons", "Button",
	"PlayScene", "Script", "Scene", "Project",
	"title must be a string", "step %d needs string title and learn", "code must be an object"]
## Come iniziano altri letterali tecnici: HTML, BBCode, intestazioni HTTP, stampe del doctor, riquadri dell'editor.
const NOT_TEXT_PREFIXES := ["<", "\nbody {", "[b]— ", "[color=", "[url=", "[doctor]", "content-type:", "Content-Type:",
	"(?m)^", "Authorization:", "x-api-key:", "anthropic-", "DockSlot"]
## File con testi solo per il modello (istruzioni ed errori di convalida): lì contano solo
## `t`, `message`, `count` e i segnaposto `⟦...⟧`. target_catalog ha solo classi e icone di Godot.
const MODEL_FILES := ["ai/tutor_prompts.gd", "ai/step_schema.gd", "core/step_schema.gd", "core/tutor_lang.gd",
	"editor/target_catalog.gd"]
## Testi per il modello in file che ne hanno anche per la persona: l'inizio basta.
const MODEL_TEXTS := ["Formato della risposta: ", "screenshot dell'editor di Godot", "un video dell'editor di Godot",
	"screenshot del gioco in esecuzione", "un video del gioco in esecuzione", "immagine scelta dalla persona dal disco",
	" (solo una parte, ritagliata dalla persona", "Allegati: prima di questo testo", "Immagine %d: ", "Immagini %d-%d: "]


func after_each() -> void:
	TutorLang.use("it")


# --- La ricerca nel codice ---


func _sources(dir := ROOT) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and not f.begins_with("tutor_lang_"):
			out.append(dir + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_sources(dir + d + "/"))
	return out


## I letterali di `source`: [{"text", "asked"}], `asked` se è scritto dentro TutorLang.t/message/count.
func _literals(source: String) -> Array:
	var out: Array = []
	var i := 0
	var n := source.length()
	while i < n:
		var c := source[i]
		if c == "#":
			i = source.find("\n", i)
			if i < 0:
				break
		elif c == "\"" or c == "'":
			var q := c.repeat(3) if source.substr(i, 3) == c.repeat(3) else c
			var from := i + q.length()
			var j := from
			while source.substr(j, q.length()) != q:
				j += 2 if source[j] == "\\" else 1
			var before := source.substr(maxi(0, i - 20), mini(i, 20))
			var asked := before.ends_with("TutorLang.t(") or before.ends_with("TutorLang.message(")
			out.append({"text": source.substr(from, j - from).c_unescape(), "asked": asked})
			i = j + q.length()
			continue
		i += 1
	return out


## Un testo per la persona: parole con spazi, lettere accentate o una maiuscola all'inizio.
func _looks_like_text(s: String) -> bool:
	if RegEx.create_from_string("[A-Za-zàèéìòù]{2}").search(s) == null:
		return false
	return RegEx.create_from_string("\\s|[^\\x00-\\x7f]|^[A-Z]").search(s) != null


func _allowed(s: String) -> bool:
	for p in NOT_TEXT_PREFIXES + MODEL_TEXTS:
		if s.begins_with(p):
			return true
	return s in NOT_TEXT


## Testo -> file: ciò che `source` chiede di tradurre o che sembra per la persona.
func _wanted(path: String, source: String) -> Dictionary:
	var out := {}
	var model_file := MODEL_FILES.has(path.trim_prefix(ROOT))
	for l in _literals(source):
		for m in (RegEx.create_from_string("⟦([^⟧]+)⟧").search_all(l.text) if not path.ends_with("/tutor_lang.gd") else []):
			out[m.get_string(1)] = path
		if RegEx.create_from_string("[A-Za-z]").search(RegEx.create_from_string(PLACEHOLDER).sub(l.text, "", true)) == null:
			continue  # Solo segnaposto e punteggiatura.
		if l.asked or (not model_file and _looks_like_text(l.text) and not _allowed(l.text)):
			out[l.text] = path
	return out


func _has(lang: String, text: String) -> bool:
	return TutorLang.TABLES[lang].has(text) or TutorLang.PLURALS.get(lang, {}).has(text)


func _all_wanted() -> Dictionary:
	var out := {}
	for path in _sources():
		out.merge(_wanted(path, FileAccess.get_file_as_string(path)))
	return out


func test_the_scan_finds_texts_where_they_are_written():
	var found := _wanted(ROOT + "ui/x.gd", "const A := \"Un testo nuovo\"  # \"Un commento\"\nvar b := {\"k\": \"È così\"}\n"
		+ "x = TutorLang.t(\"minuscolo\")\ny = \"id_tecnico\"\nz = \"\"\"Più\nrighe \\\"tra virgolette\\\"\"\"\"\nw = 'Salva tutto'")
	assert_eq(found.keys(), ["Un testo nuovo", "È così", "minuscolo", "Più\nrighe \"tra virgolette\"", "Salva tutto"])
	found = _wanted(ROOT + "ai/tutor_prompts.gd", "const P := \"Istruzioni con ⟦Un pulsante⟧ citato\"")
	assert_eq(found.keys(), ["Un pulsante"])
	assert_gt(_sources().size(), 40, "every script of the plugin is read")
	assert_gt(_all_wanted().size(), 250)


func test_every_text_in_the_code_is_translated():
	var wanted := _all_wanted()
	for lang in TutorLang.LANGUAGES:
		if lang == TutorLang.SOURCE:
			continue
		assert_true(TutorLang.TABLES.has(lang), "%s has a table" % lang)
		for text in wanted:
			if not _has(lang, text):
				fail_test("%s: missing translation of «%s» (%s)" % [lang, text, wanted[text]])


func test_the_texts_of_the_catalogs_are_translated():
	for lang in TutorLang.TABLES:
		for id in TutorIds.TARGETS:
			assert_true(TutorLang.TABLES[lang].has(TutorIds.TARGETS[id].desc), "%s: %s" % [lang, id])
		for id in TutorProviders.ids():
			assert_true(TutorLang.TABLES[lang].has(TutorProviders.entry(id).to_company), "%s: %s" % [lang, id])


func test_no_translation_is_left_without_its_text():
	var wanted := _all_wanted()
	var literals := {}
	for path in _sources():
		for l in _literals(FileAccess.get_file_as_string(path)):
			literals[l.text] = true
	for lang in TutorLang.TABLES:
		for key in TutorLang.TABLES[lang]:
			if not wanted.has(key) and not literals.has(key):
				fail_test("%s: «%s» is no longer in the code" % [lang, key])
		for key in TutorLang.PLURALS.get(lang, {}):
			assert_true(literals.has(key), "%s: plural «%s» is no longer in the code" % [lang, key])


func _placeholders(s: String) -> Array:
	var out: Array = []
	for m in RegEx.create_from_string(PLACEHOLDER).search_all(s):
		out.append(m.get_string())
	return out


func test_translations_keep_the_placeholders_and_are_not_empty():
	for lang in TutorLang.TABLES:
		for key in TutorLang.TABLES[lang]:
			var out: String = TutorLang.TABLES[lang][key]
			assert_eq(_placeholders(out), _placeholders(key), key)
			assert_ne(out.strip_edges(), "", key)
			assert_eq(out.begins_with(" "), key.begins_with(" "), "leading space of «%s»" % key)
			assert_eq(out.ends_with(" "), key.ends_with(" "), "trailing space of «%s»" % key)


func test_the_english_table_has_no_italian():
	var re := RegEx.create_from_string("[àèéìòù«»]|\\b(il|lo|della|del|di|che|non|per|con|una|un|passo|sono)\\b")
	for key in TutorLangEn.TABLE:
		assert_null(re.search(TutorLangEn.TABLE[key]), TutorLangEn.TABLE[key])


# --- TutorLang ---


func test_without_the_plugin_the_language_is_italian():
	assert_eq(TutorLang.current, "it", "tests do not depend on the system language")
	assert_eq(TutorLang.t("Salva"), "Salva")


func test_automatic_follows_the_system_and_falls_back_to_english():
	assert_eq(TutorLang.resolve("auto", "it"), "it")
	for system in ["en", "fr", "de", ""]:
		assert_eq(TutorLang.resolve("auto", system), "en", system)
	assert_eq(TutorLang.resolve("it", "en"), "it", "a choice wins over the system")
	assert_eq(TutorLang.resolve("en", "it"), "en")
	assert_eq(TutorLang.resolve("xx", "it"), "it", "an unknown value is automatic")


func test_the_setting_is_automatic_by_default():
	assert_eq(TutorSettings.language(), "auto")
	assert_eq(TutorSettingsDialog.languages(), ["auto", "en", "it"])


func test_use_says_if_the_language_changed():
	assert_false(TutorLang.use("it"))
	assert_true(TutorLang.use("en"))
	assert_false(TutorLang.use("en"))


func test_a_missing_text_falls_back_to_italian():
	TutorLang.use("en")
	assert_eq(TutorLang.t("Testo senza traduzione"), "Testo senza traduzione")
	assert_eq(TutorLang.message("Testo %s senza traduzione", ["x"]), "Testo x senza traduzione")


func test_a_shown_message_is_written_again_in_the_new_language():
	var plain := TutorLang.t("Il nodo c'è.")
	var nested := TutorLang.message("Nella scena manca %s.", [TutorLang.message("un nodo %s", ["Node2D"])])
	var list := TutorLang.message("Questi file non sono stati inviati al modello: %s.",
		[["res://a.gd (%s)" % "x", TutorLang.t("troppo grande")]])
	TutorLang.use("en")
	assert_eq(TutorLang.again(plain), "The node is there.")
	assert_eq(TutorLang.again(nested), "The scene is missing a node of type Node2D.")
	assert_eq(TutorLang.again(list), "These files were not sent to the model: res://a.gd (x), too large.")
	var back := TutorLang.again(nested)
	TutorLang.use("it")
	assert_eq(TutorLang.again(back), nested, "and back")
	assert_eq(TutorLang.again("The node is there."), "Il nodo c'è.")
	assert_eq(TutorLang.again("A model's own words"), "A model's own words")
	assert_eq(TutorLang.again(""), "")


func test_remembered_messages_are_limited():
	for i in TutorLang.MAX_MESSAGES + 20:
		TutorLang.message("Richiesta rifiutata: %s", [str(i)])
	assert_eq(TutorLang._messages.size(), TutorLang.MAX_MESSAGES)


func test_numbers_and_dates():
	var d := {"day": 3, "month": 12, "year": 2026, "hour": 9, "minute": 5}
	assert_eq(TutorLang.decimal(1.5), "1,5")
	assert_eq(TutorLang.date(d), "03/12/2026 09:05")
	TutorLang.use("en")
	assert_eq(TutorLang.decimal(1.5), "1.5")
	assert_eq(TutorLang.date(d), "2026-12-03 09:05")


# --- Testi composti, in inglese ---


func test_check_results_in_english():
	TutorLang.use("en")
	var none := func(_n: String, _p: String) -> Variant: return null
	var snap := {"scene": {"path": "", "root": {"name": "Main", "type": "Node2D", "children": []}}, "files": [], "input_actions": {}}
	var cases := {
		"The scene is missing a node of type Timer.": {"type": "node_exists", "node_type": "Timer"},
		"The scene is missing a node named “Player”.": {"type": "node_exists", "node_name": "Player"},
		"The scene is missing a node of type Timer named “T” inside a node of type Control.":
			{"type": "node_exists", "node_type": "Timer", "node_name": "T", "parent_type": "Control"},
		"The scene has no node named “X”.": {"type": "script_attached", "node_name": "X"},
		"The Input Map doesn't have the action “jump” yet.": {"type": "input_action_exists", "action": "jump"},
		"The file res://a.gd doesn't exist yet.": {"type": "file_exists", "path": "res://a.gd"},
		"You haven't run the game yet: press the Play button.": {"type": "game_ran"},
		"The scene isn't saved yet: press Ctrl+S (Cmd+S on Mac).": {"type": "scene_saved"},
	}
	for expected in cases:
		var r := TutorChecks.run(cases[expected], snap, none)
		assert_false(r.passed, expected)
		assert_eq(r.message, expected)
	assert_eq(TutorChecks.run({"type": "node_exists", "node_type": "Node2D"}, snap, none).message, "The node is there.")


func test_consent_names_every_provider_in_both_languages():
	var names := {"anthropic": "Anthropic", "openai": "OpenAI", "deepseek": "DeepSeek", "gemini": "Google", "zai": "Z.ai"}
	assert_eq(names.keys().size(), TutorProviders.ids().size())
	var d := TutorConsentDialog.new()
	var s := TutorSettingsDialog.new()
	add_child_autofree(d)
	add_child_autofree(s)
	for id in TutorProviders.ids():
		TutorLang.use("en")
		d.set_provider(id)
		assert_eq(d.title, "Send your project to %s" % names[id])
		assert_string_contains(d.dialog_text, "are sent to %s using your API key" % names[id])
		assert_eq([d.ok_button_text, d.cancel_button_text], ["Continue", "No, don't send"])
		s.open_with({"provider": id})
		s.retranslate()
		assert_string_starts_with(s.consent_check.text, "Allow sending to %s: my project" % names[id])
		TutorLang.use("it")
		d.retranslate()
		assert_string_contains(d.title, names[id], "the provider stays, only the language changes")
		assert_string_starts_with(d.title, "Invio del progetto a")


func test_chat_note_and_attachment_names_in_english():
	TutorLang.use("en")
	assert_eq(TutorAttachments.label_of(["editor_shot"]), "1 editor screenshot")
	assert_eq(TutorAttachments.label_of(["editor_shot", "editor_shot", "game_video"]), "2 editor screenshots, 1 game video")
	TutorLang.use("it")
	assert_eq(TutorAttachments.label_of(["editor_shot", "editor_shot"]), "2 screenshot dell'editor")


func _state() -> TutorialState:
	var st := TutorialState.from_outline("A running character", {"title": "2D character", "steps": [
		{"id": "a", "title": "Write it", "learn": "movement"}, {"id": "b", "title": "Look", "learn": "output"},
		{"id": "c", "title": "", "learn": ""}]})
	st.steps[0].status = "done_differently"
	st.steps[0].detail = {"kind": "code", "explanation": "A body moves.", "instructions": ["Open the script."],
		"highlights": [{"target": "x", "arg": "", "text": "The Scene dock"}], "check": {"type": "ai_code"},
		"code": {"script_path": "res://p.gd", "goal": "move", "concepts": ["velocity"]}}
	st.steps[1].detail = {"kind": "action", "explanation": "Old.", "highlights": []}
	st.current = 1
	return st


func test_exported_documents_in_english():
	TutorLang.use("en")
	var md := TutorialDocument.build(_state(), -1, "md")
	for s in ["Original request", "Contents", "Status:** Done differently", "What you'll learn", "Why", "What to do", "Code to write",
			"Where to look", "Goal", "Concepts", "To do (current step)", "Explanation", "Step not prepared yet", "Step 3"]:
		assert_string_contains(md, s)
	var html := TutorialDocument.build(_state(), -1, "html")
	assert_string_contains(html, "<html lang=\"en\">")
	assert_string_contains(html, "href=\"#step-1\"")
	assert_string_contains(html, "id=\"step-1\"")
	for text in [md, html]:
		assert_null(RegEx.create_from_string("Passo|Perch|Cosa |Stato|Indice|passo-").search(text))


# --- Lingua del modello e cache ---


func test_the_model_is_told_the_language_and_the_buttons_of_the_panel():
	for level in TutorSettings.LEVELS:
		TutorLang.use("it")
		var it := TutorPrompts.system_prompt(level)
		TutorLang.use("en")
		var en := TutorPrompts.system_prompt(level)
		assert_string_contains(it, "Rispondi sempre in italiano")
		assert_string_contains(en, "Rispondi sempre in inglese")
		assert_false(en.contains("in italiano"))
		for s in [it, en]:
			assert_false(s.contains("⟦") or s.contains("⟧"), "no marker reaches the model")
		for id in TutorIds.TARGETS:
			assert_string_contains(en, TutorLangEn.TABLE[TutorIds.TARGETS[id].desc])
			assert_false(en.contains(TutorIds.TARGETS[id].desc))


## Nessun marcatore, e nessun esempio o pulsante rimasto in italiano, in nessuna richiesta.
func test_no_request_keeps_markers_or_italian_samples():
	TutorLang.use("en")
	var step := {"id": "a", "title": "T", "learn": "l", "detail": _state().steps[0].detail}
	var all := [TutorPrompts.system_prompt("beginner"), TutorPrompts.outline_user("x", {}),
		TutorPrompts.step_detail_user({}, "a", {}, {}), TutorPrompts.code_review_user(step, {}),
		TutorPrompts.hint_user(step, 1, {}), TutorPrompts.hint_user(step, 3, {}), TutorPrompts.solution_user(step, {}),
		TutorPrompts.judge_different_user(step, "", {}), TutorPrompts.revise_outline_user({}, {}, {}),
		TutorPrompts.explain_user({}, false), TutorPrompts.explain_user({}, true),
		TutorPrompts.regenerate_explain_user({}, false, "p", "c"), TutorPrompts.rephrase_step_user({}, step, "c", {}),
		TutorPrompts.question_user("", step, {}, ""), TutorPrompts.chat_summary_user("", [])]
	var samples := {}
	for l in _literals(FileAccess.get_file_as_string(ROOT + "ai/tutor_prompts.gd")):
		for m in RegEx.create_from_string("⟦([^⟧]+)⟧").search_all(l.text):
			samples[m.get_string(1)] = true
	assert_gt(samples.size(), 10)
	for text in all:
		assert_false(text.contains("⟦") or text.contains("⟧"), text.left(80))
		for s in samples:
			if s.length() > 12 and TutorLangEn.TABLE[s] != s:
				assert_false(text.contains(s), s)
	assert_string_contains(all[13], "What do you see, and what should I do?")


func _client(sent: Array, answers: Array, path: String) -> ClaudeClient:
	var c := ClaudeClient.new()
	add_child_autofree(c)
	c.settings_reader = func() -> Dictionary: return {"api_key": "k", "model": "claude-opus-5-5", "consent": true}
	c.cache = ResponseCache.new(path)
	c.cache.clear()
	c.transport = func(req: Dictionary, _handle = null) -> Array:
		sent.append(req)
		await get_tree().process_frame
		return [HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"stop_reason": "end_turn",
			"content": [{"type": "text", "text": JSON.stringify(answers.pop_front())}]})]
	return c


func _ex(summary: String) -> Dictionary:
	return {"title": "T", "summary": summary, "points": ["a", "b"], "try_it": ""}


func _drop(client: ClaudeClient, path: String) -> void:
	client.cache.clear()
	DirAccess.remove_absolute(path.get_base_dir())


func test_the_cache_never_serves_the_other_language():
	var path := "user://test_tutor_lang/responses.json"
	var sent: Array = []
	var client := _client(sent, [_ex("in italiano"), _ex("in English"), _ex("override")], path)
	var ai := TutorAI.new(client)
	var info := {"class": "Button", "text": "x", "tooltip": "", "ancestors": []}
	assert_eq((await ai.explain(info, false)).data.summary, "in italiano")
	TutorLang.use("en")
	assert_eq((await ai.explain(info, false)).data.summary, "in English", "asked again")
	assert_eq(sent.size(), 2)
	assert_eq((await ai.explain(info, false)).data.summary, "in English")
	TutorLang.use("it")
	assert_eq((await ai.explain(info, false)).data.summary, "in italiano")
	assert_eq(sent.size(), 2, "each language finds its own answer")
	# Anche la descrizione del catalogo rigenerata.
	var id := "scene_dock.add_node_button"
	info["id"] = id
	await ai.regenerate_explanation(info, false, "p", "")
	assert_eq(ai.explanation_override(id).get("summary"), "override")
	TutorLang.use("en")
	assert_eq(ai.explanation_override(id), {})
	_drop(client, path)


func test_a_language_changed_during_a_request_does_not_mix_the_cache():
	var path := "user://test_tutor_lang/responses.json"
	var sent: Array = []
	# La prima risposta non è valida: il secondo tentativo parte a lingua già cambiata.
	var client := _client(sent, [_ex(""), _ex("in italiano"), _ex("rigenerata"), _ex("in English")], path)
	var ai := TutorAI.new(client)
	var info := {"class": "Button", "text": "x", "tooltip": "", "ancestors": []}
	get_tree().process_frame.connect(func() -> void: TutorLang.use("en"), CONNECT_ONE_SHOT)
	assert_eq((await ai.explain(info, false)).data.summary, "in italiano")
	assert_eq(TutorLang.current, "en")
	assert_eq(JSON.parse_string(sent[0].body).system, JSON.parse_string(sent[1].body).system, "the retry keeps its language")
	TutorLang.use("it")
	get_tree().process_frame.connect(func() -> void: TutorLang.use("en"), CONNECT_ONE_SHOT)
	await ai.regenerate_explanation(info, false, "p", "")
	assert_eq((await ai.explain(info, false)).data.summary, "in English", "not the Italian regeneration")
	TutorLang.use("it")
	assert_eq((await ai.explain(info, false)).data.summary, "rigenerata")
	_drop(client, path)


func test_client_errors_in_english():
	TutorLang.use("en")
	var client := ClaudeClient.new()
	add_child_autofree(client)
	client.settings_reader = func() -> Dictionary: return {"api_key": "", "model": "claude-opus-5-5", "consent": true}
	var ai := TutorAI.new(client)
	assert_eq((await ai.explain({}, false)).error, "The API key is missing. Add it in Settings, in the Teacher dock.")
	client.settings_reader = func() -> Dictionary: return {"api_key": "k", "model": "claude-opus-5-5", "consent": true}
	for pair in [[401, "The API key is invalid or lacks permissions."], [429, "Too many requests or no credit left. Try again shortly."]]:
		client.transport = func(_r: Dictionary, _handle = null) -> Array: return [HTTPRequest.RESULT_SUCCESS, pair[0], "{}"]
		assert_eq((await ai.explain({}, false)).error, pair[1])
