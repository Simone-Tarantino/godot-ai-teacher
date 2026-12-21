class_name TutorIds
extends RefCounted
## Ids of the editor controls the tutor can highlight and of the checks it can run.

const TARGETS := {
	"scene_dock": {"arg": false, "desc": "Il pannello Scene, con l'albero dei nodi della scena corrente."},
	"scene_dock.add_node_button": {"arg": false, "desc": "Il pulsante + del pannello Scene, che apre la finestra per aggiungere un nodo."},
	"scene_dock.root_2d_button": {"arg": false, "desc": "Il pulsante «2D Scene» nel pannello Scene, che crea un nodo radice di tipo Node2D."},
	"scene_dock.attach_script_button": {"arg": false, "desc": "Il pulsante del pannello Scene che allega uno script al nodo selezionato."},
	"scene_tree.node": {"arg": true, "desc": "Un nodo specifico nell'albero della scena; l'argomento è il nome del nodo."},
	"create_dialog.search": {"arg": false, "desc": "Il campo di ricerca nella finestra «Create New Node»."},
	"create_dialog.create_button": {"arg": false, "desc": "Il pulsante «Create» nella finestra «Create New Node»."},
	"attach_script_dialog.create_button": {"arg": false, "desc": "Il pulsante «Create» nella finestra «Attach Node Script»."},
	"inspector": {"arg": false, "desc": "Il pannello Inspector, che mostra le proprietà del nodo selezionato."},
	"inspector.property": {"arg": true, "desc": "Una proprietà specifica nell'Inspector; l'argomento è il nome della proprietà."},
	"main_screen.2d": {"arg": false, "desc": "La scheda 2D in alto, per la vista dell'editor 2D."},
	"main_screen.3d": {"arg": false, "desc": "La scheda 3D in alto, per la vista dell'editor 3D."},
	"main_screen.script": {"arg": false, "desc": "La scheda Script in alto, per aprire l'editor di codice."},
	"script_editor": {"arg": false, "desc": "L'editor di script, dove si scrive il codice GDScript."},
	"filesystem_dock": {"arg": false, "desc": "Il pannello FileSystem, con i file del progetto."},
	"filesystem.file": {"arg": true, "desc": "Un file specifico nel pannello FileSystem; l'argomento è il percorso res://."},
	"menu.scene": {"arg": false, "desc": "Il menu «Scene» nella barra in alto."},
	"menu.project": {"arg": false, "desc": "Il menu «Project» nella barra in alto."},
	"project_settings.input_map_tab": {"arg": false, "desc": "La scheda «Input Map» nella finestra «Project Settings»."},
	"project_settings.add_action_field": {"arg": false, "desc": "Il campo dove scrivere il nome di una nuova azione nella scheda «Input Map»."},
	"project_settings.add_action_button": {"arg": false, "desc": "Il pulsante «Add» che crea la nuova azione nella scheda «Input Map»."},
	"run.play_button": {"arg": false, "desc": "Il pulsante Play in alto a destra, che avvia il progetto."},
	"run.play_scene_button": {"arg": false, "desc": "Il pulsante che avvia solo la scena corrente."},
	"run.stop_button": {"arg": false, "desc": "Il pulsante Stop, che ferma il gioco in esecuzione."},
	"bottom.output": {"arg": false, "desc": "Il pannello Output in basso, con i messaggi del gioco e degli script."},
}

## Check type -> required fields (keys of the step's "check" object).
const CHECKS := {
	"node_exists": ["node_type"],
	"script_attached": ["node_name"],
	"input_action_exists": ["action"],
	"property_equals": ["node_name", "property", "value"],
	"signal_connected": ["node_name", "signal", "target_name"],
	"node_in_group": ["node_name", "group"],
	"node_child_of": ["node_name", "parent_name"],
	"property_set": ["node_name", "property"],
	"file_exists": ["path"],
	"scene_saved": [],
	"game_ran": [],
	"ai_code": [],
	"manual_seen": [],
}
