@tool
class_name TargetCatalog
extends RefCounted
## Trova nell'editor il controllo di ogni bersaglio di `TutorIds.TARGETS`.
##
## Ogni resolver è una funzione piccola e indipendente che restituisce
## `{"control": Control, "rect": Rect2}` (`rect` locale al controllo, vuoto =
## tutto il controllo) oppure `{}`. Regola: meglio nessuna evidenziazione che
## una sbagliata, quindi se i candidati sono zero o più di uno si restituisce
## `{}`. I controlli si cercano per classe, struttura, icona o nome interno del
## nodo (non tradotto), mai per testo visibile: nessun resolver dipende dalla
## lingua dell'editor (`TEXT_DEPENDENT` è vuoto).

## id -> metodo che lo risolve (riceve sempre l'argomento).
const RESOLVERS := {
	"scene_dock": "_scene_dock",
	"scene_dock.add_node_button": "_scene_add_button",
	"scene_dock.root_2d_button": "_scene_root_2d_button",
	"scene_dock.attach_script_button": "_scene_attach_button",
	"scene_tree.node": "_scene_tree_node",
	"create_dialog.search": "_create_search",
	"create_dialog.create_button": "_create_button",
	"attach_script_dialog.create_button": "_attach_script_create",
	"inspector": "_inspector",
	"inspector.property": "_inspector_property",
	"main_screen.2d": "_main_screen_2d",
	"main_screen.3d": "_main_screen_3d",
	"main_screen.script": "_main_screen_script",
	"script_editor": "_script_editor",
	"filesystem_dock": "_filesystem_dock",
	"filesystem.file": "_filesystem_file",
	"menu.scene": "_menu_scene",
	"menu.project": "_menu_project",
	"project_settings.input_map_tab": "_input_map_tab",
	"project_settings.add_action_field": "_add_action_field",
	"project_settings.add_action_button": "_add_action_button",
	"run.play_button": "_run_play",
	"run.play_scene_button": "_run_play_scene",
	"run.stop_button": "_run_stop",
	"bottom.output": "_bottom_output",
}
## Ids che si trovano solo con una finestra di dialogo aperta.
const IN_DIALOG := ["create_dialog.search", "create_dialog.create_button",
	"attach_script_dialog.create_button", "project_settings.input_map_tab",
	"project_settings.add_action_field", "project_settings.add_action_button"]
## Ids il cui resolver dipende dal testo inglese dei controlli.
const TEXT_DEPENDENT: Array[String] = []


func resolve(id: String, arg: String) -> Dictionary:
	if not RESOLVERS.has(id):
		return {}
	var r = call(RESOLVERS[id], arg)
	if not r is Dictionary or r.is_empty():
		return {}
	var c = r.get("control")
	if not is_instance_valid(c) or not c is Control or not _shown(c):
		return {}
	return {"control": c, "rect": r.get("rect", Rect2())}


## Id del bersaglio non parametrico che contiene `control` (lui o un antenato):
## il più interno se più d'uno. I bersagli che sono solo una parte di un
## controllo (`rect` non vuoto, come i menu) non si riconoscono dal controllo.
func identify(control: Control) -> String:
	if not is_instance_valid(control):
		return ""
	var best := ""
	var best_depth := -1
	for id in RESOLVERS:
		if not TutorIds.TARGETS.has(id) or TutorIds.TARGETS[id].arg:
			continue
		var r := resolve(id, "")
		if r.is_empty() or (r.rect as Rect2).has_area():
			continue
		var c: Control = r.control
		if not same_window(c, control) or (c != control and not c.is_ancestor_of(control)):
			continue
		var depth := str(c.get_path()).count("/")
		if depth > best_depth:
			best = id
			best_depth = depth
		elif depth == best_depth:
			best = ""
	return best


## Id del bersaglio non parametrico il cui controllo è proprio `control` (non
## un suo antenato, a differenza di `identify`); "" se nessuno o più d'uno.
func identify_exact(control: Control) -> String:
	if not is_instance_valid(control):
		return ""
	var found := ""
	for id in RESOLVERS:
		if not TutorIds.TARGETS.has(id) or TutorIds.TARGETS[id].arg:
			continue
		var r := resolve(id, "")
		if r.is_empty() or (r.rect as Rect2).has_area() or r.control != control:
			continue
		if found != "":
			return ""
		found = id
	return found


## Una riga per id di `TutorIds.TARGETS`: `{"id", "arg", "found",
## "text_dependent", "in_dialog"}`. Per gli id con argomento si prova un
## argomento preso dallo stato attuale (nodo selezionato, prima proprietà
## visibile, primo file visibile); `arg` vuoto se non ce n'è.
func doctor() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in TutorIds.TARGETS:
		var arg := _sample_arg(id)
		var needs_arg: bool = TutorIds.TARGETS[id].arg
		out.append({"id": id, "arg": arg,
			"found": RESOLVERS.has(id) and (not needs_arg or arg != "") and not resolve(id, arg).is_empty(),
			"text_dependent": TEXT_DEPENDENT.has(id), "in_dialog": IN_DIALOG.has(id)})
	return out


func _sample_arg(id: String) -> String:
	match id:
		"scene_tree.node":
			var sel := EditorInterface.get_selection().get_selected_nodes()
			return str(sel[0].name) if sel.size() == 1 else ""
		"inspector.property":
			for p in EditorInterface.get_inspector().find_children("*", "EditorProperty", true, false):
				if (p as Control).is_visible_in_tree() and _owner_inspector(p) == EditorInterface.get_inspector():
					return str((p as EditorProperty).get_edited_property())
		"filesystem.file":
			var t := _fs_tree()
			var it := t.get_root() if t != null else null
			while it != null:
				var m = it.get_metadata(0)
				if m is String and m.begins_with("res://") and not m.ends_with("/") and not _in_favorites(it) \
						and _item_rect(t, it).has_area():
					return m
				it = it.get_next_in_tree()
	return ""


# --- Aiutanti --------------------------------------------------------------

## La parte di `rect` dentro `view` se il centro di `rect` è in `view`,
## altrimenti un rettangolo vuoto (stessa regola delle righe dei Tree).
static func clip_to_view(rect: Rect2, view: Rect2) -> Rect2:
	if not rect.has_area() or not view.has_point(rect.get_center()):
		return Rect2()
	return rect.intersection(view)


## Vero se `a` e `b` stanno nella stessa finestra: un antenato in un'altra
## finestra (es. una finestra di dialogo figlia di un pannello) non conta.
static func same_window(a: Node, b: Node) -> bool:
	return a != null and b != null and a.is_inside_tree() and b.is_inside_tree() \
		and a.get_viewport() == b.get_viewport()


static func _hit(control: Control, rect := Rect2()) -> Dictionary:
	return {} if control == null else {"control": control, "rect": rect}


static func _shown(c: Control) -> bool:
	return c.is_inside_tree() and c.is_visible_in_tree() and c.get_window() != null and c.get_window().visible


static func _base() -> Control:
	return EditorInterface.get_base_control()


static func _icon(name: String) -> Texture2D:
	return _base().get_theme_icon(name, "EditorIcons")


## L'unico nodo di classe `cls` sotto `root`, o null (zero o più di uno).
static func _only(root: Node, cls: String) -> Node:
	if root == null:
		return null
	var found := root.find_children("*", cls, true, false)
	return found[0] if found.size() == 1 else null


## Tutti i nodi di classe `cls` dell'editor. I pannelli e le finestre si creano
## all'avvio: si tengono in memoria e si ricercano solo se uno non è più valido.
static var _cache := {}

static func _all(cls: String, pattern := "*") -> Array:
	var key := cls + ":" + pattern
	var nodes: Array = _cache.get(key, [])
	if nodes.is_empty() or nodes.any(func(n): return not is_instance_valid(n) or not n.is_inside_tree()):
		nodes = _base().find_children(pattern, cls, true, false)
		_cache[key] = nodes
	return nodes


## L'unico nodo di classe `cls` nell'editor, o null.
static func _unique(cls: String) -> Node:
	var nodes := _all(cls)
	return nodes[0] if nodes.size() == 1 else null


## L'unico elemento visibile di `nodes` che soddisfa `pred`, o null.
static func _only_shown(nodes: Array, pred: Callable) -> Control:
	var found: Array[Control] = []
	for n in nodes:
		if n is Control and _shown(n) and pred.call(n):
			found.append(n)
	return found[0] if found.size() == 1 else null


## L'unico pulsante visibile con l'icona `icon_name` tra `buttons`.
static func _button_with_icon(buttons: Array, icon_name: String) -> Control:
	var icon := _icon(icon_name)
	return _only_shown(buttons, func(b): return b is Button and (b as Button).icon == icon)


## L'unica finestra visibile di classe `cls` nell'editor.
static func _shown_window(cls: String) -> Window:
	var found: Array[Window] = []
	for w in _all(cls):
		if (w as Window).visible:
			found.append(w)
	return found[0] if found.size() == 1 else null


## Rettangolo di `item` nel `Tree`, vuoto se non si vede (antenato chiuso,
## centro della riga fuori dall'area visibile) o se il Tree non conferma che
## al centro della riga c'è proprio `item`.
static func _item_rect(tree: Tree, item: TreeItem) -> Rect2:
	var p := item.get_parent()
	while p != null:
		if p.collapsed:
			return Rect2()
		p = p.get_parent()
	var full := tree.get_item_area_rect(item)
	var r := clip_to_view(full, Rect2(Vector2.ZERO, tree.size))
	if not r.has_area() or tree.get_item_at_position(full.get_center()) != item:
		return Rect2()
	return r


# --- Pannello Scene --------------------------------------------------------

static func _scene_dock_node() -> Control:
	return _unique("SceneTreeDock") as Control


## I pulsanti della barra in cima al pannello Scene: le righe figlie dirette del
## pannello (Godot 4.5) o della sua colonna (dalla 4.6).
static func _scene_top_buttons() -> Array:
	var out := []
	var dock := _scene_dock_node()
	if dock != null:
		for c in dock.get_children():
			for bar in ([c] if c is HBoxContainer else c.get_children() if c is VBoxContainer else []):
				if bar is HBoxContainer:
					out.append_array(bar.get_children())
	return out


func _scene_dock(_arg: String) -> Dictionary:
	return _hit(_scene_dock_node())


func _scene_add_button(_arg: String) -> Dictionary:
	return _hit(_button_with_icon(_scene_top_buttons(), "Add"))


func _scene_attach_button(_arg: String) -> Dictionary:
	return _hit(_button_with_icon(_scene_top_buttons(), "ScriptCreate"))


## Nella scena vuota il pannello mostra i pulsanti per il nodo radice: il
## pulsante con l'icona Node2D accanto a quelli con le icone Node3D e Control
## (l'elenco dei nodi preferiti può avere altri pulsanti con le stesse icone).
func _scene_root_2d_button(_arg: String) -> Dictionary:
	var dock := _scene_dock_node()
	if dock == null:
		return {}
	var has_icon := func(box: Node, name: String) -> bool:
		return box.get_children().any(func(b): return b is Button and (b as Button).icon == _icon(name))
	var buttons := dock.find_children("*", "Button", true, false).filter(func(b):
		return has_icon.call(b.get_parent(), "Node3D") and has_icon.call(b.get_parent(), "Control"))
	return _hit(_button_with_icon(buttons, "Node2D"))


## L'albero dei nodi: il Tree dell'unico SceneTreeEditor del pannello nella sua
## stessa finestra (gli altri sono nelle finestre di dialogo del pannello).
static func _scene_tree() -> Tree:
	var dock := _scene_dock_node()
	if dock == null:
		return null
	var editors := dock.find_children("*", "SceneTreeEditor", true, false).filter(func(c): return same_window(c, dock))
	if editors.size() != 1:
		return null
	var trees := (editors[0] as Node).find_children("*", "Tree", true, false).filter(func(c): return same_window(c, dock))
	return trees[0] if trees.size() == 1 else null


## Il nodo di una riga dell'albero: il percorso è assoluto fino a Godot 4.7, relativo alla
## radice della scena aperta dalla 4.8.
static func _node_of(path: Variant, tree: Node, scene_root: Node) -> Node:
	if not path is NodePath or (path as NodePath).is_empty():
		return null
	var from := tree if (path as NodePath).is_absolute() else scene_root
	return from.get_node_or_null(path) if from != null else null


func _scene_tree_node(arg: String) -> Dictionary:
	var tree := _scene_tree()
	if tree == null or arg.is_empty():
		return {}
	var hit_item: TreeItem = null
	var it := tree.get_root()
	while it != null:
		var node := _node_of(it.get_metadata(0), tree, EditorInterface.get_edited_scene_root())
		if node != null and str(node.name) == arg:
			if hit_item != null:
				return {}
			hit_item = it
		it = it.get_next_in_tree()
	var r := _item_rect(tree, hit_item) if hit_item != null else Rect2()
	return _hit(tree, r) if r.has_area() else {}


# --- Finestre Create New Node e Attach Node Script --------------------------

## La finestra Create New Node del pannello Scene (è figlia diretta del
## pannello; quella dentro ScriptCreateDialog è un'altra).
static func _create_dialog() -> ConfirmationDialog:
	var dock := _scene_dock_node()
	if dock == null:
		return null
	var found: Array[ConfirmationDialog] = []
	for c in dock.get_children(true):
		if c.is_class("CreateDialog") and (c as Window).visible:
			found.append(c)
	return found[0] if found.size() == 1 else null


func _create_search(_arg: String) -> Dictionary:
	var dialog := _create_dialog()
	if dialog == null:
		return {}
	# L'unico LineEdit della finestra (gli altri sono in popup interni).
	return _hit(_only_shown(dialog.find_children("*", "LineEdit", true, false),
		func(le): return (le as Control).get_window() == dialog))


func _create_button(_arg: String) -> Dictionary:
	var dialog := _create_dialog()
	return _hit(dialog.get_ok_button()) if dialog else {}


func _attach_script_create(_arg: String) -> Dictionary:
	var dialog := _shown_window("ScriptCreateDialog") as AcceptDialog
	return _hit(dialog.get_ok_button()) if dialog else {}


# --- Inspector --------------------------------------------------------------

static func _owner_inspector(n: Node) -> Node:
	var p := n.get_parent()
	while p != null and not p is EditorInspector:
		p = p.get_parent()
	return p


func _inspector(_arg: String) -> Dictionary:
	return _hit(_unique("InspectorDock") as Control)


## La proprietà `arg` dell'oggetto modificato (non delle sotto-risorse).
func _inspector_property(arg: String) -> Dictionary:
	var insp := EditorInterface.get_inspector()
	if insp == null or arg.is_empty():
		return {}
	var prop := _only_shown(insp.find_children("*", "EditorProperty", true, false),
		func(p): return str((p as EditorProperty).get_edited_property()) == arg and _owner_inspector(p) == insp)
	if prop == null:
		return {}
	# L'Inspector scorre: una proprietà fuori dall'area visibile resta "visibile"
	# ma il suo rettangolo cade su altri pannelli.
	var view := clip_to_view(prop.get_global_rect(), insp.get_global_rect())
	return _hit(prop, Rect2(view.position - prop.get_global_rect().position, view.size)) if view.has_area() else {}


# --- Schermate principali ----------------------------------------------------

## La schermata principale `name`: il nome del nodo è quello interno del plugin
## ("2D", "3D", "Script"), non tradotto. È un pulsante della barra del titolo fino
## a Godot 4.7, una scheda dalla 4.8.
static func _main_screen(name: String) -> Dictionary:
	var tabs := _unique("EditorMainScreen") as TabContainer
	if tabs != null:
		return _tab_of(tabs, tabs.get_node_or_null(name) as Control)
	var bars := _all("HBoxContainer", "EditorMainScreenButtons")
	if bars.size() != 1:
		return {}
	return _hit(bars[0].get_node_or_null(name) as Button)


## La scheda di `page` in `tabs`, {} se è nascosta o fuori dalla parte visibile della barra.
static func _tab_of(tabs: TabContainer, page: Control) -> Dictionary:
	var bar := tabs.get_tab_bar()
	var idx := tabs.get_tab_idx_from_control(page) if page != null else -1
	if idx < 0 or bar == null or tabs.is_tab_hidden(idx):
		return {}
	var r := bar.get_tab_rect(idx)
	if not r.has_area() or bar.get_tab_idx_at_point(r.get_center()) != idx:
		return {}
	return _hit(bar, r)


## Il nome interno della schermata principale aperta fra `names`, "" se non si riconosce.
static func current_main_screen(names: Array) -> String:
	var tabs := _unique("EditorMainScreen") as TabContainer
	if tabs != null:
		var page := tabs.get_current_tab_control()
		return str(page.name) if page != null and names.has(str(page.name)) else ""
	for n in names:
		var b: Variant = _main_screen(n).get("control")
		if b is BaseButton and b.button_pressed:
			return n
	return ""


func _main_screen_2d(_arg: String) -> Dictionary:
	return _main_screen("2D")


func _main_screen_3d(_arg: String) -> Dictionary:
	return _main_screen("3D")


func _main_screen_script(_arg: String) -> Dictionary:
	return _main_screen("Script")


func _script_editor(_arg: String) -> Dictionary:
	return _hit(EditorInterface.get_script_editor())


# --- FileSystem ---------------------------------------------------------------

func _filesystem_dock(_arg: String) -> Dictionary:
	return _hit(EditorInterface.get_file_system_dock())


## L'albero dei file: l'unico Tree visibile figlio diretto del pannello, in
## una sua sezione (gli altri sono nelle finestre di dialogo del pannello).
static func _fs_tree() -> Tree:
	var dock := EditorInterface.get_file_system_dock()
	if dock == null:
		return null
	return _only_shown(dock.find_children("*", "Tree", true, false),
		func(t): return (t as Control).get_window() == dock.get_window()) as Tree


func _filesystem_file(arg: String) -> Dictionary:
	var tree := _fs_tree()
	if tree == null or not arg.begins_with("res://"):
		return {}
	var hit_item: TreeItem = null
	var it := tree.get_root()
	while it != null:
		# Il ramo "Favorites" ripete i file: si guarda solo sotto "res://".
		if it.get_metadata(0) is String and it.get_metadata(0) == arg and not _in_favorites(it):
			if hit_item != null:
				return {}
			hit_item = it
		it = it.get_next_in_tree()
	var r := _item_rect(tree, hit_item) if hit_item != null else Rect2()
	return _hit(tree, r) if r.has_area() else {}


static func _in_favorites(item: TreeItem) -> bool:
	var p := item.get_parent()
	while p != null:
		if p.get_metadata(0) is String and p.get_metadata(0) == "Favorites":
			return true
		p = p.get_parent()
	return false


# --- Menu ---------------------------------------------------------------------

## Vero se la barra dei menu dell'editor è quella di sistema (macOS): i menu
## non sono controlli dell'editor e non si possono evidenziare.
static func native_menu_bar() -> bool:
	var bar := _unique("MenuBar") as MenuBar
	return bar != null and bar.is_native_menu()


## Il titolo del menu il cui popup si chiama `popup_name` (nome interno, non
## tradotto). Il rettangolo si calcola come fa MenuBar e si accetta solo se la
## somma torna con la larghezza minima della barra. Con il menu nativo del
## sistema (macOS) o la scrittura da destra a sinistra: `{}`.
static func _menu(popup_name: String) -> Dictionary:
	var bar := _unique("MenuBar") as MenuBar
	if bar == null or bar.is_native_menu() or bar.is_layout_rtl():
		return {}
	var font := bar.get_theme_font("font")
	var font_size := bar.get_theme_font_size("font_size")
	var pad := bar.get_theme_stylebox("normal").get_minimum_size()
	var sep := bar.get_theme_constant("h_separation")
	var x := 0.0
	var found := Rect2()
	var shown := 0
	for i in bar.get_menu_count():
		if bar.is_menu_hidden(i):
			continue
		var line := TextLine.new()
		line.add_string(bar.atr(bar.get_menu_title(i)), font, font_size, bar.language)
		var w := line.get_size().x + pad.x
		if shown > 0:
			x += sep
		if str(bar.get_menu_popup(i).name) == popup_name:
			found = Rect2(x, 0, w, bar.size.y)
		x += w
		shown += 1
	if not found.has_area() or absf(x - bar.get_minimum_size().x) > 1.0:
		return {}
	return _hit(bar, found)


func _menu_scene(_arg: String) -> Dictionary:
	return _menu("Scene")


func _menu_project(_arg: String) -> Dictionary:
	return _menu("Project")


# --- Project Settings → Input Map ----------------------------------------------

static func _action_map_editor() -> Control:
	var pse := _shown_window("ProjectSettingsEditor")
	return _only(pse, "ActionMapEditor") as Control if pse else null


## Il campo e il pulsante per aggiungere un'azione: l'unica riga del pannello
## con un LineEdit e un Button (non CheckButton) come figli diretti.
static func _add_action_row() -> HBoxContainer:
	var ame := _action_map_editor()
	if ame == null:
		return null
	var rows: Array[HBoxContainer] = []
	for row in ame.find_children("*", "HBoxContainer", true, false):
		var edits := row.get_children().filter(func(c): return c is LineEdit)
		var buttons := row.get_children().filter(func(c): return c is Button and not c is CheckButton)
		if edits.size() == 1 and buttons.size() == 1 and (row as Control).get_window() == ame.get_window():
			rows.append(row)
	return rows[0] if rows.size() == 1 else null


func _input_map_tab(_arg: String) -> Dictionary:
	var ame := _action_map_editor()
	var tabs := ame.get_parent() as TabContainer if ame else null
	return _tab_of(tabs, ame) if tabs != null else {}


func _add_action_field(_arg: String) -> Dictionary:
	var row := _add_action_row()
	return _hit(row.get_children().filter(func(c): return c is LineEdit)[0]) if row else {}


func _add_action_button(_arg: String) -> Dictionary:
	var row := _add_action_row()
	return _hit(row.get_children().filter(func(c): return c is Button and not c is CheckButton)[0]) if row else {}


# --- Barra di esecuzione --------------------------------------------------------

static func _run_buttons() -> Array:
	var bar := _unique("EditorRunBar")
	return bar.find_children("*", "Button", true, false) if bar else []


func _run_play(_arg: String) -> Dictionary:
	return _hit(_button_with_icon(_run_buttons(), "MainPlay"))


func _run_play_scene(_arg: String) -> Dictionary:
	return _hit(_button_with_icon(_run_buttons(), "PlayScene"))


func _run_stop(_arg: String) -> Dictionary:
	return _hit(_button_with_icon(_run_buttons(), "Stop"))


# --- Pannello in basso ------------------------------------------------------------

## Il pannello Output se è aperto; altrimenti ciò che lo apre in basso: la sua
## scheda (da Godot 4.6) o il pulsante il cui segnale `toggled` gli è legato (4.5).
func _bottom_output(_arg: String) -> Dictionary:
	var log := _unique("EditorLog") as Control
	if log == null:
		return {}
	if _shown(log):
		return _hit(log)
	var panel := _unique("EditorBottomPanel")
	if panel == null:
		return {}
	if panel is TabContainer:
		return _tab_of(panel, log)
	return _hit(_only_shown(panel.find_children("*", "Button", true, false), func(b):
		for c in (b as Button).get_signal_connection_list("toggled"):
			if (c.callable as Callable).get_bound_arguments().has(log):
				return true
		return false))
