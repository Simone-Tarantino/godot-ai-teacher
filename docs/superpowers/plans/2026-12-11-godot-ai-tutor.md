# Godot AI Tutor Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Un plugin per l'editor di Godot 4 che genera con Claude tutorial passo passo, evidenzia sull'editor dove agire, verifica che ogni passo sia stato fatto e non lavora mai al posto di chi impara.

**Architecture:** La radice del repository è un progetto Godot che ospita il plugin in `addons/godot_ai_tutor/`. La logica (schema dei passi, verifiche, stato, motore) è GDScript puro che lavora su una "fotografia" del progetto (un `Dictionary`), così si prova in headless senza editor. Le parti legate all'editor (maschera, catalogo dei bersagli, pannello) sono sottili e si provano a mano con un controllo "doctor" e una lista di verifica.

**Tech Stack:** Godot 4.5.1, GDScript, GUT 9.x per i test, API Messages di Claude via `HTTPRequest` (HTTP diretto, nessun SDK).

**Spec:** `docs/superpowers/specs/2026-12-11-godot-ai-tutor-design.md`

## Global Constraints

- Godot supportato: **4.5.x** (installato: 4.5.1). `SUPPORTED_VERSION := "4.5"`; con un'altra versione il pannello mostra un avviso e il plugin continua.
- Il plugin **non scrive mai** in scene, script o impostazioni del progetto. Unica scrittura consentita: `res://.godot_ai_tutor/progress.json`.
- Nessun pulsante copia o inserisce la soluzione nell'editor. La soluzione compare solo dopo richiesta esplicita con conferma.
- Un passo si chiude solo con: verifica passata, *L'ho fatto diversamente* accolto dall'AI, *Ho visto* (solo passi `observe`), o *Salta passo*.
- Un'evidenziazione il cui bersaglio non si trova non viene mostrata: resta solo il testo.
- Testi per l'utente in italiano; nomi dell'interfaccia di Godot in inglese. I resolver del catalogo cercano i controlli per classe e struttura; dove serve il testo di un pulsante, assumono l'editor in inglese e il doctor lo segnala.
- API key in `EditorSettings` (`godot_ai_tutor/api_key`), mai nei file del progetto, mai nei log.
- API Claude: `POST https://api.anthropic.com/v1/messages`, header `x-api-key`, `anthropic-version: 2026-10-21`, `content-type: application/json`. Modello predefinito `claude-opus-5-5`; selezionabili `claude-opus-5-5`, `claude-sonnet-5-5`, `claude-haiku-5-5`. Niente `temperature`/`top_p`/`top_k`, niente `thinking`, niente `tool_choice` forzato.
- Al primo avvio un avviso dice che il contenuto del progetto viene inviato ad Anthropic; senza consenso nessuna chiamata parte.
- Comando Godot nei passi: `GODOT="$(ls -d /Applications/Godot*.app | head -1)/Contents/MacOS/Godot"`.
- Comando test: `"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit` (atteso: exit 0, "All tests passed").

## Review Focus

1. **Chiave assente, errata o rete assente** → messaggio chiaro in italiano nel pannello, tutorial intatto, si può riprovare. (Test in Task 5 e Task 8.)
2. **L'AI risponde con bersagli o verifiche fuori catalogo o JSON malformato** → un nuovo tentativo, poi passo solo testuale o errore leggibile; mai un crash. (Test in Task 2 e Task 6.)
3. **Nessuna scena aperta, o scena chiusa/cambiata a metà passo** → la verifica risponde "non passata" con spiegazione, nessun errore. (Test in Task 3.)
4. **Il controllo evidenziato sparisce** (finestra chiusa, scheda cambiata) → la maschera smette di bloccare i click e ripiega. (Verifica manuale in Task 9, test del runner in Task 10.)
5. **Godot chiuso a metà tutorial o file di avanzamento corrotto** → ripresa dal passo giusto, oppure partenza pulita con avviso. (Test in Task 7.)

## File Structure

```
project.godot                              progetto host per sviluppo e test
addons/godot_ai_tutor/
  plugin.cfg, plugin.gd                    EditorPlugin: crea e collega le parti
  core/tutor_ids.gd                        id e descrizioni di bersagli e verifiche
  core/step_schema.gd                      schemi JSON e validazione delle risposte AI
  core/tutor_checks.gd                     verifiche deterministiche sulla fotografia
  core/tutorial_state.gd                   scaletta, stati dei passi, serializzazione
  core/progress_store.gd                   salvataggio/ripresa
  core/tutorial_engine.gd                  motore del tutorial
  ai/claude_client.gd                      HTTP verso Claude
  ai/tutor_prompts.gd                      prompt di sistema e messaggi
  ai/tutor_ai.gd                           chiamate tipizzate + validazione + retry
  editor/tutor_settings.gd                 lettura/scrittura EditorSettings
  editor/project_snapshot.gd               fotografia leggera, completa, estesa
  editor/tutor_overlay.gd                  maschera con ritaglio e fumetto
  editor/target_catalog.gd                 resolver dei bersagli + doctor
  editor/highlight_runner.gd               sequenza di evidenziazioni di un passo
  editor/explore_mode.gd                   "Cos'è questo?"
  ui/tutor_dock.gd                         pannello laterale (costruito in codice)
  ui/settings_dialog.gd, ui/consent_dialog.gd
tests/unit/                                test GUT, uno per file di core/ e ai/
tests/unit/fake_ai.gd                      AI simulata per il motore
docs/manual-test.md                        lista di verifica manuale
```

---

### Task 1: Progetto, guscio del plugin, test runner

**Files:**
- Create: `project.godot`, `.gitignore`, `addons/godot_ai_tutor/plugin.cfg`, `addons/godot_ai_tutor/plugin.gd`, `tests/unit/test_smoke.gd`
- Create: `addons/gut/` (GUT 9.x compatibile con Godot 4.5, da github.com/bitwes/Gut/releases)

**Interfaces:**
- Produces: plugin abilitato in `project.godot` (`[editor_plugins] enabled=PackedStringArray("res://addons/godot_ai_tutor/plugin.cfg")`); `plugin.gd` è `@tool extends EditorPlugin` con `_enter_tree()`/`_exit_tree()` vuoti per ora.

- [ ] **Step 1:** `git init`; `.gitignore` con `.godot/`, `.godot_ai_tutor/`, `*.import` escluso (i `.import` si committano).
- [ ] **Step 2:** Creare `project.godot` minimo (nome "Godot AI Tutor Dev", `config/features=PackedStringArray("4.5")`), `plugin.cfg` (`name="Godot AI Tutor"`, `script="plugin.gd"`, `version="0.1.0"`), `plugin.gd`.
- [ ] **Step 3:** Installare GUT in `addons/gut/` e scrivere `tests/unit/test_smoke.gd`:

```gdscript
extends GutTest
func test_runner_works():
    assert_eq(1 + 1, 2)
```

- [ ] **Step 4:** `"$GODOT" --headless --path . --import` poi il comando test. Atteso: 1 test passato, exit 0. Se GUT non carica su 4.5.1, usare la release 9.x più recente che dichiara il supporto.
- [ ] **Step 5:** Commit `chore: scaffold project, plugin shell, GUT`.

---

### Task 2: Id dei cataloghi, schema dei passi, validazione

**Files:**
- Create: `addons/godot_ai_tutor/core/tutor_ids.gd`, `addons/godot_ai_tutor/core/step_schema.gd`
- Test: `tests/unit/test_step_schema.gd`

**Interfaces:**
- Produces `class_name TutorIds`:
  - `const TARGETS: Dictionary` — `id -> {"arg": bool, "desc": String}` (desc in italiano, 1–2 frasi, usata da Esplorazione e dai prompt). Id iniziali: `scene_dock`, `scene_dock.add_node_button`, `scene_dock.root_2d_button`, `scene_dock.attach_script_button`, `scene_tree.node`(arg = nome nodo), `create_dialog.search`, `create_dialog.create_button`, `attach_script_dialog.create_button`, `inspector`, `inspector.property`(arg = nome proprietà), `main_screen.2d`, `main_screen.3d`, `main_screen.script`, `script_editor`, `filesystem_dock`, `filesystem.file`(arg = percorso `res://`), `menu.scene`, `menu.project`, `project_settings.input_map_tab`, `project_settings.add_action_field`, `project_settings.add_action_button`, `run.play_button`, `run.play_scene_button`, `run.stop_button`, `bottom.output`.
  - `const CHECKS: Dictionary` — `type -> Array` dei campi obbligatori: `node_exists:[node_type]`, `script_attached:[node_name]`, `input_action_exists:[action]`, `property_equals:[node_name, property, value]`, `file_exists:[path]`, `scene_saved:[]`, `game_ran:[]`, `ai_code:[]`, `manual_seen:[]`.
- Produces `class_name StepSchema` (tutto `static`):
  - `outline_schema() -> Dictionary` — `{title: string, steps: [{id, title, learn}]}`.
  - `step_schema() -> Dictionary` — `{explanation, kind: enum[action,code,observe], highlights: [{target, arg, text}], check: {type, node_type, node_name, parent_type, action, property, value, path}, code: {script_path, goal, concepts: [string]}}`. Tutti i campi stringa obbligatori, `""` se non usati; ogni oggetto con `additionalProperties: false` e `required` completo (richiesto dall'output strutturato).
  - `review_schema()` `{passed: boolean, feedback: string}`; `hint_schema()` `{text}`; `solution_schema()` `{files: [{path, action: enum[create,modify], content, why}], notes}`; `judge_schema()` `{achieved: boolean, feedback}`; `revise_schema()` `{steps: [{id, title, learn}]}`; `explain_schema()` `{text}`.
  - `validate_outline(d: Dictionary) -> Array[String]` — errori in inglese per l'AI; vuoto = valido. Regole: 3–20 passi, `id` unici e non vuoti.
  - `validate_step(d: Dictionary) -> Array[String]` — regole: `kind=action` ⇒ `check.type` deterministico (non `ai_code`, non `manual_seen`) con i suoi campi obbligatori non vuoti; `kind=code` ⇒ `check.type == "ai_code"`, `code.script_path` inizia con `res://` e finisce con `.gd`, `code.goal` non vuoto; `kind=observe` ⇒ `check.type == "manual_seen"`; ogni highlight ha `target` in `TARGETS` e `arg` non vuoto se e solo se il bersaglio lo richiede. Gli errori sui bersagli iniziano con `"target:"`.
  - `strip_invalid_highlights(step: Dictionary) -> Dictionary` — copia senza gli highlight non validi.

- [ ] **Step 1: Test che falliscono**

```gdscript
extends GutTest
func _step(kind := "action", check_type := "node_exists") -> Dictionary:
    return {"explanation": "x", "kind": kind,
        "highlights": [{"target": "scene_dock.add_node_button", "arg": "", "text": "clicca"}],
        "check": {"type": check_type, "node_type": "CharacterBody2D", "node_name": "", "parent_type": "",
            "action": "", "property": "", "value": "", "path": ""},
        "code": {"script_path": "", "goal": "", "concepts": []}}

func test_valid_action_step():
    assert_eq(StepSchema.validate_step(_step()), [])
func test_unknown_target_is_reported_with_prefix():
    var s := _step(); s.highlights[0].target = "nope.button"
    assert_true(StepSchema.validate_step(s)[0].begins_with("target:"))
func test_arg_required_for_parametric_target():
    var s := _step(); s.highlights[0].target = "scene_tree.node"
    assert_eq(StepSchema.validate_step(s).size(), 1)
func test_action_step_cannot_use_manual_seen():
    assert_ne(StepSchema.validate_step(_step("action", "manual_seen")), [])
func test_action_check_missing_required_field():
    var s := _step(); s.check.node_type = ""
    assert_ne(StepSchema.validate_step(s), [])
func test_code_step_needs_gd_script_path_and_goal():
    var s := _step("code", "ai_code")
    assert_ne(StepSchema.validate_step(s), [])
    s.code = {"script_path": "res://player.gd", "goal": "muovi", "concepts": []}
    assert_eq(StepSchema.validate_step(s), [])
func test_missing_keys_do_not_crash():
    assert_ne(StepSchema.validate_step({}), [])
    assert_ne(StepSchema.validate_outline({}), [])
func test_outline_rejects_duplicate_ids_and_too_few_steps():
    var st := {"id": "a", "title": "t", "learn": "l"}
    assert_ne(StepSchema.validate_outline({"title": "t", "steps": [st, st, st]}), [])
    assert_ne(StepSchema.validate_outline({"title": "t", "steps": [st]}), [])
func test_strip_invalid_highlights():
    var s := _step(); s.highlights.append({"target": "nope", "arg": "", "text": ""})
    assert_eq(StepSchema.strip_invalid_highlights(s).highlights.size(), 1)
func test_every_schema_object_is_closed():
    for sc in [StepSchema.outline_schema(), StepSchema.step_schema(), StepSchema.solution_schema()]:
        assert_eq(sc.additionalProperties, false)
        assert_eq(sc.required.size(), sc.properties.size())
```

- [ ] **Step 2:** Eseguire i test: falliscono per classi mancanti.
- [ ] **Step 3:** Implementare `TutorIds` e `StepSchema`.
- [ ] **Step 4:** Eseguire i test: passano.
- [ ] **Step 5:** Commit `feat: catalog ids and step schema validation`.

---

### Task 3: Verifiche deterministiche sulla fotografia

**Files:**
- Create: `addons/godot_ai_tutor/core/tutor_checks.gd`
- Test: `tests/unit/test_tutor_checks.gd`

**Interfaces:**
- Consumes: forma della fotografia leggera (prodotta in Task 4):
  `{"scene": {"path": String, "root": Variant}, "input_actions": {name: int}, "files": Array[String], "main_screen": String, "selected": Array[String], "game_ran": bool}` dove `root` è `null` senza scena aperta, altrimenti un nodo `{"name", "type", "script", "children": [...]}` (`script` = percorso `res://` o `""`).
- Produces `class_name TutorChecks`: `static func run(check: Dictionary, snap: Dictionary, read_property: Callable) -> Dictionary` → `{"passed": bool, "message": String}`. `message` in italiano dice cosa manca. `read_property.call(node_name, property) -> Variant` (`null` se il nodo non c'è). `node_type` combacia con la classe del nodo o una sua antenata (`ClassDB.is_parent_class`). `property_equals` confronta con `str_to_var(check.value)`. `scene_saved` passa se `scene.path != ""` e il percorso è in `files`. Tipi `ai_code`/`manual_seen` e tipi sconosciuti → `passed: false`.

- [ ] **Step 1: Test che falliscono**

```gdscript
extends GutTest
func _snap(root = null) -> Dictionary:
    return {"scene": {"path": "", "root": root}, "input_actions": {}, "files": [],
        "main_screen": "2D", "selected": [], "game_ran": false}
func _chk(type: String, o := {}) -> Dictionary:
    var c := {"type": type, "node_type": "", "node_name": "", "parent_type": "",
        "action": "", "property": "", "value": "", "path": ""}
    c.merge(o, true); return c
func _run(c, s, rp := func(_n, _p): return null) -> bool:
    return TutorChecks.run(c, s, rp).passed
func _tree() -> Dictionary:
    return {"name": "Main", "type": "Node2D", "script": "", "children": [
        {"name": "Player", "type": "CharacterBody2D", "script": "res://player.gd", "children": []}]}

func test_no_scene_open_fails_with_message():
    var r := TutorChecks.run(_chk("node_exists", {"node_type": "Node2D"}), _snap(), Callable())
    assert_false(r.passed); assert_ne(r.message, "")
func test_node_exists_by_type_matches_subclass():
    assert_true(_run(_chk("node_exists", {"node_type": "PhysicsBody2D"}), _snap(_tree())))
func test_node_exists_with_name_and_parent():
    assert_true(_run(_chk("node_exists", {"node_type": "CharacterBody2D", "node_name": "Player", "parent_type": "Node2D"}), _snap(_tree())))
    assert_false(_run(_chk("node_exists", {"node_type": "CharacterBody2D", "node_name": "Hero"}), _snap(_tree())))
func test_script_attached():
    assert_true(_run(_chk("script_attached", {"node_name": "Player"}), _snap(_tree())))
    assert_false(_run(_chk("script_attached", {"node_name": "Main"}), _snap(_tree())))
func test_input_action_needs_at_least_one_event():
    var s := _snap(); s.input_actions = {"move_left": 1, "empty": 0}
    assert_true(_run(_chk("input_action_exists", {"action": "move_left"}), s))
    assert_false(_run(_chk("input_action_exists", {"action": "empty"}), s))
    assert_false(_run(_chk("input_action_exists", {"action": "jump"}), s))
func test_property_equals_uses_reader_and_str_to_var():
    var rp := func(n, p): return Vector2(10, 20) if n == "Player" and p == "position" else null
    assert_true(_run(_chk("property_equals", {"node_name": "Player", "property": "position", "value": "Vector2(10, 20)"}), _snap(_tree()), rp))
    assert_false(_run(_chk("property_equals", {"node_name": "Ghost", "property": "position", "value": "Vector2(10, 20)"}), _snap(_tree()), rp))
func test_file_exists_scene_saved_game_ran():
    var s := _snap(_tree()); s.files = ["res://main.tscn"]
    assert_true(_run(_chk("file_exists", {"path": "res://main.tscn"}), s))
    assert_false(_run(_chk("scene_saved"), s))
    s.scene.path = "res://main.tscn"; assert_true(_run(_chk("scene_saved"), s))
    assert_false(_run(_chk("game_ran"), s)); s.game_ran = true; assert_true(_run(_chk("game_ran"), s))
func test_unknown_and_non_deterministic_types_fail():
    for t in ["ai_code", "manual_seen", "bogus"]:
        assert_false(_run(_chk(t), _snap(_tree())))
```

- [ ] **Step 2:** Test: falliscono. **Step 3:** Implementare `TutorChecks.run`. **Step 4:** Test: passano.
- [ ] **Step 5:** Commit `feat: deterministic checks over project snapshot`.

---

### Task 4: Impostazioni e fotografia del progetto

**Files:**
- Create: `addons/godot_ai_tutor/editor/tutor_settings.gd`, `addons/godot_ai_tutor/editor/project_snapshot.gd`
- Test: `tests/unit/test_project_snapshot.gd`

**Interfaces:**
- Produces `class_name TutorSettings` (static, su `EditorInterface.get_editor_settings()`): `api_key() -> String`, `set_api_key(v)`, `model() -> String` (default `"claude-opus-5-5"`), `set_model(v)`, `level() -> String` (`"beginner"` | `"programmer"`, default `"beginner"`), `set_level(v)`, `consent() -> bool`, `set_consent(v)`. Chiavi con prefisso `godot_ai_tutor/`. `const MODELS := ["claude-opus-5-5", "claude-sonnet-5-5", "claude-haiku-5-5"]`.
- Produces `class_name ProjectSnapshot extends RefCounted`:
  - Costanti: `TEXT_EXT := ["gd","tscn","tres","godot","cfg","gdshader","json","txt","md"]`, `EXCLUDE_DIRS := ["addons",".godot",".godot_ai_tutor",".git"]`, `MAX_FILE_BYTES := 200_000`, `MAX_TOTAL_BYTES := 1_500_000`.
  - `static func node_to_dict(n: Node, scene_root: Node) -> Dictionary` — forma del Task 3; include solo i nodi posseduti dalla scena (`owner == scene_root` o la radice).
  - `static func list_files(root_dir: String) -> Array[String]` — tutti i file, ricorsivo, senza `EXCLUDE_DIRS`, come percorsi `res://` relativi a `root_dir`.
  - `static func collect_files(root_dir: String, max_file := MAX_FILE_BYTES, max_total := MAX_TOTAL_BYTES) -> Dictionary` → `{"contents": {path: text}, "omitted": [{"path", "reason"}]}`; solo `TEXT_EXT`; `reason` è `"too_large"` o `"total_limit"`. Mai troncare un file: o intero o omesso.
  - Istanza: `main_screen: String` (lo aggiorna `plugin.gd` dal segnale `main_screen_changed`), `mark_game_running()`, `reset_game_ran()`, `light() -> Dictionary`, `full() -> Dictionary` (light + `"scripts": {path: text}` per i `.gd`), `extended() -> Dictionary` (full + `"file_contents"` e `"omitted"`), `read_property(node_name: String, property: String) -> Variant`.
  - `input_actions` contiene solo le azioni definite dal progetto (`ProjectSettings` chiavi `input/*`, escluse quelle `ui_*` predefinite), con il numero di eventi.

- [ ] **Step 1: Test che falliscono** (le parti statiche; usano una cartella temporanea in `user://snap_test/`)

```gdscript
extends GutTest
const D := "user://snap_test"
func before_each():
    DirAccess.make_dir_recursive_absolute(D + "/addons/x"); DirAccess.make_dir_recursive_absolute(D + "/scenes")
    _w("/player.gd", "extends Node"); _w("/scenes/main.tscn", "[gd_scene]")
    _w("/addons/x/a.gd", "x"); _w("/icon.png", "bin"); _w("/big.gd", "a".repeat(50))
func _w(p, t): var f := FileAccess.open(D + p, FileAccess.WRITE); f.store_string(t); f.close()

func test_list_files_excludes_addons_and_is_res_relative():
    var files := ProjectSnapshot.list_files(D)
    assert_has(files, "res://player.gd"); assert_has(files, "res://scenes/main.tscn"); assert_has(files, "res://icon.png")
    assert_does_not_have(files, "res://addons/x/a.gd")
func test_collect_only_text_ext_and_omits_large_whole():
    var r := ProjectSnapshot.collect_files(D, 40, 1000)
    assert_eq(r.contents["res://player.gd"], "extends Node")
    assert_false(r.contents.has("res://icon.png")); assert_false(r.contents.has("res://big.gd"))
    assert_eq(r.omitted, [{"path": "res://big.gd", "reason": "too_large"}])
func test_collect_total_limit_reports_omitted():
    var r := ProjectSnapshot.collect_files(D, 1000, 20)
    assert_true(r.omitted.any(func(o): return o.reason == "total_limit"))
func test_node_to_dict_shape_and_ownership():
    var root := Node2D.new(); root.name = "Main"
    var p := CharacterBody2D.new(); p.name = "Player"; root.add_child(p); p.owner = root
    var foreign := Node.new(); root.add_child(foreign)
    var d := ProjectSnapshot.node_to_dict(root, root)
    assert_eq(d.type, "Node2D"); assert_eq(d.children.size(), 1); assert_eq(d.children[0].name, "Player")
    root.free()
```

- [ ] **Step 2:** Test: falliscono. **Step 3:** Implementare entrambe le classi. **Step 4:** Test: passano.
- [ ] **Step 5:** Commit `feat: settings and project snapshot`.

---

### Task 5: Client Claude

**Files:**
- Create: `addons/godot_ai_tutor/ai/claude_client.gd`
- Test: `tests/unit/test_claude_client.gd`

**Interfaces:**
- Produces `class_name ClaudeClient extends Node`:
  - `static func build_request(api_key: String, model: String, system: String, user: String, schema: Dictionary) -> Dictionary` → `{"url", "headers": PackedStringArray, "body": String}`.
    Corpo: `{"model", "max_tokens": 16000, "system": [{"type":"text","text":system,"cache_control":{"type":"ephemeral"}}], "messages": [{"role":"user","content":user}], "output_config": {"effort":"medium","format":{"type":"json_schema","schema":schema}}}`. Per `claude-opus-5-5` e `claude-sonnet-5-5` aggiungere `"fallbacks": "default"` e l'header `anthropic-beta: server-side-fallback-2026-07-01`; per `claude-haiku-5-5` no.
  - `static func parse_response(http_code: int, body_text: String) -> Dictionary` → `{"ok": bool, "data": Dictionary, "error": String}`. Con 200: errore se `stop_reason` è `"refusal"` o `"max_tokens"`; altrimenti prende il primo blocco di `content` con `type == "text"` (possono precederlo blocchi `thinking`) e ne fa il parse JSON.
  - `func ask(system: String, user: String, schema: Dictionary) -> Dictionary` — awaitable; crea un `HTTPRequest` figlio (`timeout = 180`), legge chiave e modello da `TutorSettings`, restituisce la stessa forma di `parse_response`. Senza chiave o senza consenso non invia nulla.
  - Messaggi d'errore (testo esatto):
    - chiave vuota: `"Manca la API key. Aprila da Impostazioni nel pannello Tutor."`
    - consenso mancante: `"Serve il tuo consenso all'invio del progetto ad Anthropic."`
    - rete (`result != RESULT_SUCCESS` o codice 0): `"Non riesco a contattare Claude. Controlla la connessione e riprova."`
    - 401/403: `"La API key non è valida o non ha i permessi."`
    - 429: `"Troppe richieste o credito esaurito. Riprova tra poco."`
    - 5xx/529: `"Claude è momentaneamente sovraccarico. Riprova tra poco."`
    - altri 4xx: `"Richiesta rifiutata: "` + `error.message` del corpo.
    - refusal: `"Claude ha rifiutato questa richiesta."`; max_tokens: `"La risposta era troppo lunga ed è stata interrotta. Riprova."`; JSON non valido: `"Risposta di Claude non leggibile. Riprova."`

- [ ] **Step 1: Test che falliscono**

```gdscript
extends GutTest
func _ok_body(text: String, stop := "end_turn") -> String:
    return JSON.stringify({"stop_reason": stop, "content": [
        {"type": "thinking", "thinking": ""}, {"type": "text", "text": text}]})

func test_build_request_headers_and_body():
    var r := ClaudeClient.build_request("k", "claude-opus-5-5", "SYS", "USR", {"type": "object"})
    assert_eq(r.url, "https://api.anthropic.com/v1/messages")
    assert_has(r.headers, "x-api-key: k"); assert_has(r.headers, "anthropic-version: 2026-10-21")
    assert_has(r.headers, "anthropic-beta: server-side-fallback-2026-07-01")
    var b: Dictionary = JSON.parse_string(r.body)
    assert_eq(b.model, "claude-opus-5-5"); assert_eq(b.fallbacks, "default")
    assert_eq(b.output_config.format.type, "json_schema"); assert_eq(b.output_config.effort, "medium")
    assert_eq(b.system[0].cache_control.type, "ephemeral")
    for k in ["temperature", "top_p", "thinking", "tool_choice"]: assert_false(b.has(k))
func test_haiku_has_no_fallbacks():
    var r := ClaudeClient.build_request("k", "claude-haiku-5-5", "S", "U", {})
    assert_false(JSON.parse_string(r.body).has("fallbacks"))
    assert_false(Array(r.headers).any(func(h): return h.begins_with("anthropic-beta")))
func test_parse_skips_thinking_and_returns_json():
    var r := ClaudeClient.parse_response(200, _ok_body('{"text":"ciao"}'))
    assert_true(r.ok); assert_eq(r.data.text, "ciao")
func test_parse_errors():
    assert_eq(ClaudeClient.parse_response(401, "{}").error, "La API key non è valida o non ha i permessi.")
    assert_eq(ClaudeClient.parse_response(429, "{}").error, "Troppe richieste o credito esaurito. Riprova tra poco.")
    assert_eq(ClaudeClient.parse_response(529, "").error, "Claude è momentaneamente sovraccarico. Riprova tra poco.")
    assert_eq(ClaudeClient.parse_response(0, "").error, "Non riesco a contattare Claude. Controlla la connessione e riprova.")
    assert_true(ClaudeClient.parse_response(400, '{"error":{"message":"bad"}}').error.ends_with("bad"))
    assert_false(ClaudeClient.parse_response(200, _ok_body("{}", "refusal")).ok)
    assert_false(ClaudeClient.parse_response(200, _ok_body('{"a":', "max_tokens")).ok)
    assert_false(ClaudeClient.parse_response(200, _ok_body("non json")).ok)
    assert_false(ClaudeClient.parse_response(200, "<html>").ok)
```

- [ ] **Step 2:** Test: falliscono. **Step 3:** Implementare. **Step 4:** Test: passano.
- [ ] **Step 5:** Commit `feat: Claude HTTP client`.

---

### Task 6: Prompt e chiamate tipizzate

**Files:**
- Create: `addons/godot_ai_tutor/ai/tutor_prompts.gd`, `addons/godot_ai_tutor/ai/tutor_ai.gd`
- Test: `tests/unit/test_tutor_ai.gd`

**Interfaces:**
- Consumes: `ClaudeClient.ask`, `StepSchema.*`, `TutorIds`.
- Produces `class_name TutorPrompts` (static): `system_prompt(level: String) -> String` e, per ogni chiamata, `*_user(...) -> String` che serializza gli argomenti in JSON dentro tag (`<request>`, `<outline>`, `<snapshot>`, `<step>`, `<description>`).
  Il prompt di sistema è identico tra chiamate dello stesso livello (serve alla cache) e contiene: ruolo e scopo (insegnare, mai fare al posto della persona, e perché); risposte in italiano con nomi dell'interfaccia in inglese; livello (`beginner`: spiega anche i concetti di programmazione; `programmer`: dà per noti variabili, funzioni, cicli); l'elenco completo di `TutorIds.TARGETS` (id, se vuole `arg`, desc) e `TutorIds.CHECKS` (tipo, campi); le regole sui passi dalla spec ("Cos'è un passo": obiettivo verificabile, navigazione solo come highlight, `observe` solo per guardare); usare i nomi reali di nodi e file presenti nella fotografia; le voci di menu non sono evidenziabili, si evidenzia `menu.*` e si nomina la voce nel testo; per i passi `code` l'`explanation` descrive cosa deve fare il codice e quali funzioni servono senza scrivere il codice risolutivo; revisione del codice: dire cosa non va senza dare la soluzione; suggerimenti: livello 1 indizio concettuale, 2 struttura a parole o pseudocodice, 3 frammento parziale mai completo; soluzione: elencare ogni file da toccare con contenuto e motivo.
- Produces `class_name TutorAI extends RefCounted`: `func _init(client)` (qualsiasi oggetto con `ask(system, user, schema)`); ogni metodo è awaitable e restituisce `{"ok", "data", "error"}`:
  - `outline(request: String, snap: Dictionary)`
  - `step_detail(outline: Dictionary, step_id: String, statuses: Dictionary, snap: Dictionary)`
  - `code_review(step: Dictionary, snap_full: Dictionary)` → data `{passed, feedback}`
  - `hint(step: Dictionary, level: int, snap_full: Dictionary)` → `{text}`
  - `solution(step: Dictionary, snap_ext: Dictionary)` → `{files, notes}`
  - `judge_different(step: Dictionary, description: String, snap_full: Dictionary)` → `{achieved, feedback}`
  - `revise_outline(outline: Dictionary, statuses: Dictionary, snap: Dictionary)` → `{steps}` (solo i passi ancora da fare, eventualmente invariati)
  - `explain(info: Dictionary, deep: bool)` → `{text}`
  - `outline` e `step_detail` validano con `StepSchema`. Se non valido: una seconda chiamata con gli errori aggiunti in `<validation_errors>`. Se ancora non valido: per `step_detail`, se **tutti** gli errori iniziano con `"target:"` restituisce `ok` con `StepSchema.strip_invalid_highlights`; altrimenti `ok: false`, `error: "Claude ha prodotto un passo non valido. Riprova."`.

- [ ] **Step 1: Test che falliscono** (client finto che registra le chiamate e restituisce risposte in coda)

```gdscript
extends GutTest
class FakeClient:
    var queue := []; var calls := []
    func ask(system, user, schema): calls.append({"system": system, "user": user}); return queue.pop_front()
func _good_step() -> Dictionary:  # come _step() del Task 2
    return {"explanation": "x", "kind": "action", "highlights": [{"target": "scene_dock.add_node_button", "arg": "", "text": "t"}],
        "check": {"type": "node_exists", "node_type": "Node2D", "node_name": "", "parent_type": "", "action": "", "property": "", "value": "", "path": ""},
        "code": {"script_path": "", "goal": "", "concepts": []}}
func _ai(q: Array):
    var c := FakeClient.new(); c.queue = q; return [TutorAI.new(c), c]

func test_system_prompt_lists_every_target_and_check_and_is_stable():
    var s := TutorPrompts.system_prompt("beginner")
    for id in TutorIds.TARGETS: assert_string_contains(s, id)
    for t in TutorIds.CHECKS: assert_string_contains(s, t)
    assert_eq(s, TutorPrompts.system_prompt("beginner"))
    assert_ne(s, TutorPrompts.system_prompt("programmer"))
func test_valid_step_single_call():
    var p = _ai([{"ok": true, "data": _good_step(), "error": ""}])
    var r = await p[0].step_detail({}, "s1", {}, {})
    assert_true(r.ok); assert_eq(p[1].calls.size(), 1)
func test_invalid_then_valid_retries_with_errors():
    var bad := _good_step(); bad.check.type = "bogus"
    var p = _ai([{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": _good_step(), "error": ""}])
    var r = await p[0].step_detail({}, "s1", {}, {})
    assert_true(r.ok); assert_string_contains(p[1].calls[1].user, "<validation_errors>")
func test_only_target_errors_twice_falls_back_to_text_only():
    var bad := _good_step(); bad.highlights[0].target = "nope"
    var p = _ai([{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": bad.duplicate(true), "error": ""}])
    var r = await p[0].step_detail({}, "s1", {}, {})
    assert_true(r.ok); assert_eq(r.data.highlights.size(), 0)
func test_other_errors_twice_is_readable_error():
    var bad := _good_step(); bad.kind = "weird"
    var p = _ai([{"ok": true, "data": bad, "error": ""}, {"ok": true, "data": bad, "error": ""}])
    var r = await p[0].step_detail({}, "s1", {}, {})
    assert_false(r.ok); assert_eq(r.error, "Claude ha prodotto un passo non valido. Riprova.")
func test_client_error_passes_through_without_retry():
    var p = _ai([{"ok": false, "data": {}, "error": "E"}])
    var r = await p[0].outline("x", {})
    assert_eq(r.error, "E"); assert_eq(p[1].calls.size(), 1)
```

- [ ] **Step 2:** Test: falliscono. **Step 3:** Implementare. **Step 4:** Test: passano.
- [ ] **Step 5:** Commit `feat: prompts and typed AI calls with validation`.

---

### Task 7: Stato del tutorial e salvataggio

**Files:**
- Create: `addons/godot_ai_tutor/core/tutorial_state.gd`, `addons/godot_ai_tutor/core/progress_store.gd`
- Test: `tests/unit/test_tutorial_state.gd`

**Interfaces:**
- Produces `class_name TutorialState extends RefCounted`: campi `request: String`, `title: String`, `steps: Array[Dictionary]` (ognuno `{"id","title","learn","status","detail"}`; `status` ∈ `pending | done | done_differently | skipped | seen`; `detail` = passo dettagliato o `{}`), `current: int`, `hint_level: int` (0–3).
  Metodi: `static from_outline(request: String, outline: Dictionary) -> TutorialState`; `current_step() -> Dictionary` (`{}` se finito); `is_finished() -> bool`; `close_current(status: String)` (imposta lo stato, avanza, azzera `hint_level`); `replace_remaining(new_steps: Array)` (sostituisce i passi da `current` in poi con nuovi passi `pending`, lasciando intatti quelli chiusi); `statuses() -> Dictionary` (`id -> status`); `outline() -> Dictionary`; `to_dict() -> Dictionary`; `static from_dict(d: Dictionary) -> TutorialState` (`null` se mancano campi o i tipi non tornano).
- Produces `class_name ProgressStore` (static): `const DEFAULT_PATH := "res://.godot_ai_tutor/progress.json"`; `save(state: TutorialState, path := DEFAULT_PATH)` (crea la cartella e un file `.gdignore` vuoto accanto); `load_state(path := DEFAULT_PATH) -> Dictionary` → `{"state": TutorialState|null, "corrupt": bool}` (`corrupt` vero se il file esiste ma non è leggibile); `clear(path := DEFAULT_PATH)`.

- [ ] **Step 1: Test che falliscono**

```gdscript
extends GutTest
const P := "user://state_test/progress.json"
func _state() -> TutorialState:
    return TutorialState.from_outline("req", {"title": "T", "steps": [
        {"id": "a", "title": "A", "learn": ""}, {"id": "b", "title": "B", "learn": ""}, {"id": "c", "title": "C", "learn": ""}]})

func test_close_advances_and_resets_hint():
    var s := _state(); s.hint_level = 2; s.close_current("done")
    assert_eq(s.current, 1); assert_eq(s.hint_level, 0); assert_eq(s.steps[0].status, "done")
func test_finishes_after_last_step():
    var s := _state(); for st in ["done", "skipped", "seen"]: s.close_current(st)
    assert_true(s.is_finished()); assert_eq(s.current_step(), {})
func test_replace_remaining_keeps_closed_steps():
    var s := _state(); s.close_current("done_differently")
    s.replace_remaining([{"id": "x", "title": "X", "learn": ""}])
    assert_eq(s.steps.size(), 2); assert_eq(s.steps[0].id, "a"); assert_eq(s.steps[1].status, "pending"); assert_eq(s.current, 1)
func test_round_trip_through_store():
    var s := _state(); s.close_current("done"); s.steps[1].detail = {"kind": "action"}
    ProgressStore.save(s, P)
    var r := ProgressStore.load_state(P)
    assert_false(r.corrupt); assert_eq(r.state.to_dict(), s.to_dict())
func test_missing_file_is_not_corrupt():
    ProgressStore.clear(P); var r := ProgressStore.load_state(P)
    assert_null(r.state); assert_false(r.corrupt)
func test_corrupt_or_wrong_shape_file():
    for content in ["{not json", '{"steps": "no"}']:
        DirAccess.make_dir_recursive_absolute(P.get_base_dir())
        var f := FileAccess.open(P, FileAccess.WRITE); f.store_string(content); f.close()
        var r := ProgressStore.load_state(P)
        assert_null(r.state); assert_true(r.corrupt)
```

- [ ] **Step 2:** Test: falliscono. **Step 3:** Implementare. **Step 4:** Test: passano.
- [ ] **Step 5:** Commit `feat: tutorial state and progress store`.

---

### Task 8: Motore del tutorial

**Files:**
- Create: `addons/godot_ai_tutor/core/tutorial_engine.gd`, `tests/unit/fake_ai.gd`
- Test: `tests/unit/test_tutorial_engine.gd`

**Interfaces:**
- Consumes: `TutorAI` (o `FakeAI` con gli stessi metodi), `TutorChecks.run`, `TutorialState`, `ProgressStore`.
- Produces `class_name TutorialEngine extends Node`:
  - `func setup(ai, snapshot, store_path := ProgressStore.DEFAULT_PATH)` — `snapshot` è un oggetto con `light()`, `full()`, `extended()`, `read_property(n, p)`, `reset_game_ran()`.
  - `var state: TutorialState`, `var busy: bool`.
  - Segnali: `busy_changed(busy: bool)`, `outline_changed(state: TutorialState)`, `step_ready(step: Dictionary)`, `step_closed(status: String)`, `feedback(text: String)`, `hint_ready(level: int, text: String)`, `solution_ready(data: Dictionary)`, `error(message: String)`, `finished()`, `notice(text: String)`.
  - Metodi (tutti awaitable; se `busy` ignorano la chiamata): `start(request: String)`, `resume() -> bool`, `verify()`, `tick()`, `observed()`, `did_differently(description: String)`, `skip()`, `hint()`, `solution()`, `abandon()`.
  - Comportamento:
    - `start`: outline → stato → salva → dettaglia il primo passo (`reset_game_ran()` prima di ogni dettaglio) → `step_ready`.
    - `tick()` (chiamato ogni secondo dal plugin): solo per passi `action`, esegue la verifica deterministica sulla fotografia leggera; se passa chiude con `done`. Non emette `feedback` se non passa.
    - `verify()`: `action` → come `tick` ma emette `feedback(message)` se non passa; `code` → `ai.code_review` con `full()`, chiude con `done` se `passed`, altrimenti `feedback`; `observe` → `feedback("Quando hai guardato, premi \"Ho visto\".")`.
    - `observed()`: chiude con `seen` solo se il passo è `observe`.
    - `did_differently(desc)`: `ai.judge_different`; se `achieved` chiude con `done_differently` e chiama `revise_outline`; altrimenti `feedback`.
    - `skip()`: chiude con `skipped` e chiama `revise_outline`.
    - Dopo `revise_outline` riuscito: `state.replace_remaining`, `outline_changed`. Se fallisce: la scaletta resta com'è e parte `notice("Non sono riuscito ad aggiornare la scaletta; continuo con quella attuale.")`.
    - `hint()`: solo passi `code`; livello successivo fino a 3, poi ripete il 3.
    - `solution()`: solo passi `code`; usa `extended()`; se `omitted` non è vuoto emette prima `notice` con l'elenco dei file non inviati.
    - Ogni chiusura: salva, `step_closed`, poi dettaglia il passo successivo o `finished` (e `ProgressStore.clear`).
    - Errore AI in qualsiasi punto: `error(message)`, stato invariato e salvato, `busy` torna falso; ripetere l'azione riprova. Se fallisce il dettaglio di un passo, `verify()`/`resume()` lo ritentano.
    - `resume()`: carica; se `corrupt` emette `notice("L'avanzamento salvato non era leggibile: si riparte da zero.")` e restituisce falso; se c'è uno stato, riemette `outline_changed` e `step_ready` (dettagliando se manca).
- Produces `tests/unit/fake_ai.gd` (`class_name FakeAI`): un `Dictionary` `responses` da nome metodo a coda di risposte, `calls: Array[String]`; ogni metodo registra e restituisce la prossima risposta (o `{"ok": false, "data": {}, "error": "no response"}`).

- [ ] **Step 1: Test che falliscono** — `FakeSnap` restituisce una fotografia modificabile dal test. Casi (ognuno un test, con `watch_signals(engine)`):
  - `test_start_emits_outline_and_first_step` — `outline_changed` e `step_ready` emessi, file di avanzamento creato.
  - `test_tick_closes_action_step_when_check_passes` — fotografia senza nodo: `tick()` non chiude e non emette `feedback`; con il nodo: `step_closed("done")` e `step_ready` del secondo passo.
  - `test_verify_emits_feedback_when_check_fails` — `feedback` con messaggio non vuoto, `state.current == 0`.
  - `test_code_step_review_fail_then_pass` — prima `{passed:false, feedback:"manca X"}` → `feedback("manca X")`; poi `{passed:true}` → `done`.
  - `test_hint_levels_progress_and_cap_at_three` — quattro `hint()` → livelli 1, 2, 3, 3.
  - `test_hint_and_solution_ignored_on_action_step` — nessuna chiamata AI.
  - `test_solution_reports_omitted_files` — `extended()` con `omitted` → `notice` prima di `solution_ready`.
  - `test_did_differently_achieved_revises_outline` — `done_differently`, `replace_remaining` applicato, `outline_changed` emesso due volte in totale.
  - `test_did_differently_not_achieved_keeps_step` — `feedback`, `state.current == 0`.
  - `test_skip_marks_skipped_and_revises`.
  - `test_revise_failure_keeps_outline_and_notifies` — `notice` emesso, passi invariati, si prosegue.
  - `test_observed_only_closes_observe_steps` — su passo `action` non fa nulla; su `observe` chiude con `seen`.
  - `test_ai_error_on_step_detail_keeps_state_and_retries` — `error` emesso, `busy == false`; una seconda `verify()` ritenta il dettaglio e arriva `step_ready`.
  - `test_finish_clears_progress_and_emits_finished`.
  - `test_resume_restores_current_step` — nuovo motore sullo stesso file: `resume()` vero, `step_ready` con il passo giusto senza chiamare `outline`.
  - `test_resume_with_corrupt_file_notifies_and_returns_false`.
  - `test_calls_ignored_while_busy` — due `verify()` concorrenti su passo `code` → una sola chiamata `code_review`.

- [ ] **Step 2:** Test: falliscono. **Step 3:** Implementare `TutorialEngine` e `FakeAI`. **Step 4:** Test: passano.
- [ ] **Step 5:** Commit `feat: tutorial engine`.

---

### Task 9: Maschera (da fare subito dopo il Task 1 se si vuole togliere prima il rischio)

**Files:**
- Create: `addons/godot_ai_tutor/editor/tutor_overlay.gd`
- Modify: `addons/godot_ai_tutor/plugin.gd` (voce temporanea in *Project → Tools* "Tutor: prova maschera")
- Create: `docs/manual-test.md` (sezione "Maschera")

**Interfaces:**
- Produces `class_name TutorOverlay extends Control`:
  - `func show_target(control: Control, local_rect: Rect2, text: String, keep_clickable: Array[Control])` — si aggancia come figlio di `control.get_window()` (finestra principale o finestra di dialogo: stesso codice), copre tutta la finestra, scurisce tutto tranne il ritaglio attorno al bersaglio (`local_rect` vuoto = tutto il controllo) e mostra un fumetto con `text` accanto al ritaglio, dentro la finestra. I controlli in `keep_clickable` (il pannello Tutor) restano non scuriti e cliccabili se stanno nella stessa finestra.
  - `func clear()`.
  - Segnali: `target_clicked()` (pressione del mouse dentro il ritaglio, rilevata dal segnale `window_input` della finestra), `target_lost()` (bersaglio liberato, non più visibile nell'albero, o finestra chiusa).
  - I click passano all'editor nel ritaglio e sui `keep_clickable` (override di `_has_point` che restituisce falso lì); altrove sono bloccati. `Esc` chiama `clear()` ed emette `target_lost`.
  - La posizione si ricalcola a ogni frame dal rettangolo globale del bersaglio.

- [ ] **Step 1:** Implementare `TutorOverlay` e la voce di prova, che evidenzia in sequenza a ogni click: il pulsante "+" del pannello Scene, poi (dopo che la finestra *Create New Node* si è aperta) il suo campo di ricerca.
- [ ] **Step 2:** Verifica manuale nell'editor (`"$GODOT" --path . -e`), annotando l'esito in `docs/manual-test.md`:
  - il ritaglio segue il pulsante ridimensionando i pannelli;
  - click nel ritaglio: la finestra si apre; click fuori: nulla;
  - il campo di ricerca nella finestra di dialogo è evidenziato e ci si può scrivere;
  - chiudendo la finestra con la maschera attiva non restano blocchi né errori nell'Output;
  - `Esc` toglie la maschera;
  - ripetere con *Editor Settings → Interface → Editor → Single Window Mode* attivo.
- [ ] **Step 3:** Se un punto fallisce nelle finestre di dialogo, il ripiego è: nessun blocco dei click in quella finestra, solo bordo evidenziato e fumetto. Annotare la scelta in `docs/manual-test.md`.
- [ ] **Step 4:** Commit `feat: highlight overlay`.

---

### Task 10: Catalogo dei bersagli, doctor, sequenza di evidenziazioni

**Files:**
- Create: `addons/godot_ai_tutor/editor/target_catalog.gd`, `addons/godot_ai_tutor/editor/highlight_runner.gd`
- Modify: `addons/godot_ai_tutor/plugin.gd` (voce *Project → Tools* "Tutor: doctor"; rimuovere la voce di prova del Task 9)
- Test: `tests/unit/test_highlight_runner.gd`

**Interfaces:**
- Produces `class_name TargetCatalog extends RefCounted`:
  - `func resolve(id: String, arg: String) -> Dictionary` → `{}` se non trovato, altrimenti `{"control": Control, "rect": Rect2}` (`rect` locale al controllo; vuoto = tutto). Per `scene_tree.node` e `filesystem.file` il controllo è il `Tree` e `rect` viene da `Tree.get_item_area_rect`. Solo controlli visibili nell'albero.
  - `func identify(control: Control) -> String` — id del bersaglio non parametrico che contiene `control` (lui o un antenato), o `""`.
  - `func doctor() -> Array[Dictionary]` — per ogni id non parametrico raggiungibile senza aprire finestre: `{"id", "found": bool}`.
  - Tecnica: partire da `EditorInterface.get_base_control()`; trovare i pannelli per classe (`SceneTreeDock`, `InspectorDock`/`EditorInspector`, `FileSystemDock`, `ScriptEditor`, `EditorRunBar`, …) con `find_children("*", classe, true, false)`; dentro, i pulsanti per posizione/icona/tooltip; le finestre di dialogo cercando tra i figli `Window` visibili (`CreateDialog`, `ScriptCreateDialog`, `ProjectSettingsEditor`). Ogni resolver è una funzione piccola e indipendente: uno rotto non rompe gli altri (`resolve` cattura il caso "non trovato" e restituisce `{}`).
- Produces `class_name HighlightRunner extends Node`:
  - `func setup(catalog, overlay, keep_clickable: Array[Control])` — `catalog` ha `resolve`; `overlay` ha `show_target`, `clear` e i due segnali.
  - `func run(highlights: Array)`, `func stop()`, `func poll()` (chiamato ogni 0,3 s da un Timer interno; pubblico per i test).
  - Segnale `text_only(text: String)` — l'evidenziazione corrente non si può mostrare: il pannello mostra solo il testo.
  - Regole: si mostra l'highlight all'indice corrente; `target_clicked` avanza all'indice successivo; se il bersaglio corrente non si risolve a un `poll`, si cerca all'indietro il primo highlight precedente che si risolve e si mostra quello (la persona ha chiuso una finestra); se nessuno si risolve: `overlay.clear()` e `text_only`. Finiti gli highlight: `overlay.clear()` e si resta in attesa (il passo lo chiude il motore). `target_lost` equivale a un `poll` immediato.

- [ ] **Step 1: Test che falliscono** per `HighlightRunner` con catalogo e maschera finti (il catalogo finto ha un insieme `resolvable` di id; la maschera finta registra `shown: Array` ed espone i segnali):
  - `test_shows_first_highlight`
  - `test_click_advances_to_next`
  - `test_unresolvable_current_falls_back_to_previous_resolvable`
  - `test_nothing_resolvable_clears_overlay_and_emits_text_only`
  - `test_becomes_resolvable_later_is_shown_on_poll`
  - `test_after_last_click_overlay_is_cleared`
  - `test_target_lost_triggers_reevaluation`
  - `test_stop_clears_overlay_and_ignores_further_clicks`
- [ ] **Step 2:** Test: falliscono. **Step 3:** Implementare `HighlightRunner`. **Step 4:** Test: passano.
- [ ] **Step 5:** Implementare i resolver di `TargetCatalog` per tutti gli id di `TutorIds.TARGETS` e `doctor()`.
- [ ] **Step 6:** Verifica manuale: nell'editor (in inglese) con una scena 2D aperta e un nodo selezionato, *Tutor: doctor* stampa nell'Output una riga per id; atteso: tutti `found` tranne quelli dentro finestre chiuse. Aprire a mano *Create New Node*, *Attach Script*, *Project Settings → Input Map* e controllare con una chiamata di prova che i relativi id si risolvano. Annotare l'esito in `docs/manual-test.md`; gli id che non si riescono a risolvere in 4.5.1 vanno tolti da `TutorIds.TARGETS` (così l'AI non li usa) ed elencati lì.
- [ ] **Step 7:** Commit `feat: target catalog, doctor, highlight runner`.

---

### Task 11: Pannello, impostazioni, consenso, collegamento finale

**Files:**
- Create: `addons/godot_ai_tutor/ui/tutor_dock.gd`, `addons/godot_ai_tutor/ui/settings_dialog.gd`, `addons/godot_ai_tutor/ui/consent_dialog.gd`
- Modify: `addons/godot_ai_tutor/plugin.gd`

**Interfaces:**
- Consumes: tutto ciò che precede.
- `plugin.gd` crea: `ClaudeClient` (figlio), `TutorAI`, `ProjectSnapshot`, `TutorialEngine` (figlio), `TutorOverlay`, `TargetCatalog`, `HighlightRunner` (figlio), `TutorDock` (aggiunto con `add_control_to_dock(DOCK_SLOT_RIGHT_BL, dock)`); un `Timer` da 1 s chiama `snapshot.mark_game_running()` se `EditorInterface.is_playing_scene()` e poi `engine.tick()`; collega `main_screen_changed` a `snapshot.main_screen`; all'avvio chiama `engine.resume()`. In `_exit_tree` rimuove tutto e pulisce la maschera.
- `TutorDock` (costruito in codice, `class_name TutorDock extends VBoxContainer`) mostra:
  - avviso se `Engine.get_version_info()` non è 4.5 (`"Plugin provato con Godot 4.5: alcune evidenziazioni potrebbero mancare."`) e se la lingua dell'editor non è l'inglese;
  - campo richiesta + pulsante *Crea tutorial* (se c'è un tutorial in corso chiede conferma prima di sostituirlo);
  - scaletta con stato di ogni passo (✓ fatto, ≠ fatto diversamente, ↷ saltato, 👁 visto, • corrente);
  - dopo la scaletta, quanti passi sono solo testuali non si sa in anticipo: la riga `"Evidenziazione non disponibile per questo passo: segui il testo."` compare sul singolo passo quando arriva `text_only` o il passo non ha highlight;
  - spiegazione del passo (RichTextLabel) e, per i passi `code`: script, scopo, concetti;
  - pulsanti per tipo di passo: `action` → *Verifica*, *L'ho fatto diversamente*, *Salta passo*; `code` → gli stessi più *Suggerimento*, *Mostra soluzione*; `observe` → *Ho visto*, *Salta passo*;
  - *L'ho fatto diversamente* apre un piccolo dialogo con campo di testo facoltativo;
  - *Mostra soluzione* chiede conferma (`"Vuoi davvero vedere la soluzione? Provare ancora o chiedere un suggerimento ti insegna di più."`); la soluzione appare in un'area di sola lettura con `selection_enabled = false` e `context_menu_enabled = false`, file per file con il motivo;
  - area messaggi per `feedback`, `notice`, `error` (gli errori in rosso con *Riprova*), indicatore di attesa quando `busy` (pulsanti disattivati);
  - interruttore *Cos'è questo?* (collegato nel Task 12), pulsante *Impostazioni*, pulsante *Nascondi evidenziazione*.
- `settings_dialog.gd`: API key (campo segreto), modello (`TutorSettings.MODELS`), livello ("Parto da zero" → `beginner`, "So già programmare" → `programmer`).
- `consent_dialog.gd`: al primo *Crea tutorial* o primo uso di *Cos'è questo?* con AI, testo: `"Per generare i tutorial, il contenuto di questo progetto (scene, script, impostazioni) viene inviato ad Anthropic tramite la tua API key. Vuoi continuare?"`. Rifiuto: nessuna chiamata.
- Collegamenti: `engine.step_ready` → il dock mostra il passo e `runner.run(step.highlights)`; `engine.step_closed` / `finished` → `runner.stop()`.

- [ ] **Step 1:** Implementare i tre file UI e il collegamento in `plugin.gd`.
- [ ] **Step 2:** Comando test completo: tutto verde (nessuna regressione).
- [ ] **Step 3:** Verifica manuale con API key vera, aggiungendo a `docs/manual-test.md` la sezione "Percorso di riferimento" ed eseguendola: progetto vuoto → richiesta `un personaggio 2D che muovo con le frecce` → seguire il tutorial fino in fondo. Controllare: ogni passo `action` si chiude da solo entro ~1 s dall'azione; le evidenziazioni puntano al controllo giusto, anche nelle finestre; nel passo di codice la spiegazione non contiene il codice risolutivo; *Verifica* con codice sbagliato spiega senza dare la soluzione; tre suggerimenti progressivi; la soluzione elenca i file e non è copiabile; *L'ho fatto diversamente* (es. `Area2D` al posto di `CharacterBody2D`, con descrizione) viene giudicato e la scaletta cambia; *Salta passo* funziona; chiudendo e riaprendo Godot a metà si riprende dal passo giusto; nessun file del progetto è stato creato o modificato dal plugin tranne `.godot_ai_tutor/progress.json` (`git status` in un progetto di prova).
- [ ] **Step 4:** Verifiche manuali d'errore: chiave vuota, chiave sbagliata, rete staccata → i messaggi del Task 5 compaiono, *Riprova* funziona dopo aver sistemato; consenso negato → nessuna richiesta; chiudere la scena a metà passo → nessun errore nell'Output, la verifica dice che manca una scena aperta.
- [ ] **Step 5:** Commit `feat: tutor dock, settings, consent, wiring`.

---

### Task 12: Esplorazione ("Cos'è questo?")

**Files:**
- Create: `addons/godot_ai_tutor/editor/explore_mode.gd`
- Modify: `addons/godot_ai_tutor/plugin.gd`, `addons/godot_ai_tutor/ui/tutor_dock.gd`
- Test: `tests/unit/test_explore_mode.gd`

**Interfaces:**
- Produces `class_name ExploreMode extends Node`:
  - `func setup(catalog, ai, overlay, keep_clickable: Array[Control])`; `var active: bool` (setter: attiva/disattiva un intercettatore trasparente a tutto schermo sulla finestra principale che ferma i click, tranne sui `keep_clickable`; cursore `CURSOR_HELP`). Attivarla mette in pausa le evidenziazioni del tutorial (`runner.stop()`), disattivarla le riprende.
  - `static func find_control_at(root: Control, global_pos: Vector2) -> Control` — il controllo visibile più profondo che contiene il punto (l'ultimo figlio vince a parità di profondità); `null` se nessuno.
  - `static func describe_control(c: Control) -> Dictionary` — `{"class", "text", "tooltip", "ancestors": Array[String]}` (classi degli antenati fino a 6 livelli; `text` solo se il controllo ha la proprietà).
  - Al click: trova il controllo; se `catalog.identify` dà un id, mostra subito `TutorIds.TARGETS[id].desc` nel fumetto della maschera sul controllo, senza AI; altrimenti chiama `ai.explain(describe_control(c), false)` e mostra il testo (o l'errore). Il fumetto ha *Approfondisci* (→ `ai.explain(info, true)`, includendo l'id se noto) e *Chiudi*. `Esc` disattiva la modalità. In questa versione l'esplorazione copre la finestra principale dell'editor, non le finestre di dialogo.

- [ ] **Step 1: Test che falliscono**

```gdscript
extends GutTest
func test_find_control_at_returns_deepest_visible():
    var root := Control.new(); root.size = Vector2(200, 200); add_child_autofree(root)
    var panel := Control.new(); panel.position = Vector2(10, 10); panel.size = Vector2(100, 100); root.add_child(panel)
    var btn := Button.new(); btn.position = Vector2(5, 5); btn.size = Vector2(20, 20); panel.add_child(btn)
    var hidden := Button.new(); hidden.size = Vector2(200, 200); hidden.visible = false; root.add_child(hidden)
    assert_eq(ExploreMode.find_control_at(root, Vector2(20, 20)), btn)
    assert_eq(ExploreMode.find_control_at(root, Vector2(90, 90)), panel)
    assert_eq(ExploreMode.find_control_at(root, Vector2(150, 150)), root)
    assert_null(ExploreMode.find_control_at(root, Vector2(500, 500)))
func test_describe_control_collects_class_text_tooltip_ancestors():
    var box := VBoxContainer.new(); add_child_autofree(box)
    var b := Button.new(); b.text = "Play"; b.tooltip_text = "Run the project"; box.add_child(b)
    var d := ExploreMode.describe_control(b)
    assert_eq(d["class"], "Button"); assert_eq(d.text, "Play"); assert_eq(d.tooltip, "Run the project")
    assert_eq(d.ancestors[0], "VBoxContainer")
```

- [ ] **Step 2:** Test: falliscono. **Step 3:** Implementare e collegare all'interruttore del pannello. **Step 4:** Test: passano.
- [ ] **Step 5:** Verifica manuale (aggiungere a `docs/manual-test.md`): con la modalità attiva, click sul "+" del pannello Scene → descrizione immediata e il nodo **non** viene creato; click su un controllo fuori catalogo → spiegazione dall'AI; *Approfondisci* funziona; `Esc` esce e il tutorial in corso riprende le evidenziazioni; rete staccata → messaggio d'errore nel fumetto, nessun blocco.
- [ ] **Step 6:** Commit `feat: explore mode`.

---

### Task 13: Windows e istruzioni d'uso

**Files:**
- Create: `README.md`
- Modify: `docs/manual-test.md`

- [ ] **Step 1:** `README.md` in italiano: cos'è, requisiti (Godot 4.5, editor in inglese, API key Anthropic), installazione (copiare `addons/godot_ai_tutor/` nel proprio progetto e abilitarlo in *Project Settings → Plugins*), dove mettere la chiave, cosa viene inviato ad Anthropic, limiti noti (id tolti nel Task 10, esplorazione solo nella finestra principale, voci di menu descritte a parole).
- [ ] **Step 2:** Su Windows con Godot 4.5.x: eseguire il comando test, *Tutor: doctor* e l'intera `docs/manual-test.md`. Annotare le differenze rispetto a macOS e correggere i resolver che divergono.
- [ ] **Step 3:** Commit `docs: README and Windows verification`.
