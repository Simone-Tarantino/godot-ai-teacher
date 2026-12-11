# Verifiche manuali

Verifiche che richiedono l'editor con interfaccia grafica e una persona
davanti allo schermo. I test automatici (`tests/unit`) coprono solo la logica
che non ha bisogno dello schermo.

Preparazione, da terminale nella cartella del progetto:

```sh
GODOT="$(ls -d /Applications/Godot*.app | head -1)/Contents/MacOS/Godot"
"$GODOT" --path . -e
```

Su Windows: aprire il progetto con l'eseguibile di Godot 4.5 (`Godot.exe --path . -e`).

## Maschera

Voce di prova: *Project → Tools → Tutor: prova maschera*. Evidenzia il
pulsante "+" del pannello Scene; dopo il click, quando si apre la finestra
*Create New Node*, evidenzia il suo campo di ricerca. Prima di ogni prova
tenere aperto il pannello Output (in basso) per vedere eventuali errori.

### Finestre separate (impostazione predefinita)

- [ ] **Il ritaglio segue il pulsante.** Avviare la voce di prova. Trascinare
  il divisore tra il pannello Scene e la vista centrale, e quello tra Scene e
  FileSystem. Atteso: il ritaglio e il bordo restano attorno al pulsante "+"
  mentre i pannelli si ridimensionano; il fumetto resta accanto al ritaglio,
  tutto dentro la finestra, senza coprire il pulsante.
- [ ] **Click fuori dal ritaglio: nulla.** Con la maschera sul "+", cliccare su
  altri pulsanti, menu, sull'albero della scena e nella vista centrale. Atteso:
  non succede niente, l'editor non reagisce.
- [ ] **Click nel ritaglio: la finestra si apre.** Cliccare il "+". Atteso: si
  apre *Create New Node* e la maschera passa sulla nuova finestra.
- [ ] **Campo di ricerca evidenziato e scrivibile.** Nella finestra *Create New
  Node* il campo di ricerca in alto è nel ritaglio, il resto della finestra è
  scurito e il fumetto è dentro la finestra. Cliccare nel campo e scrivere
  `Sprite`. Atteso: il testo compare e l'elenco si filtra; i click sull'elenco
  e sui pulsanti *Create*/*Cancel* sono bloccati.
- [ ] **Chiudere la finestra con la maschera attiva.** Con la maschera sul
  campo di ricerca, chiudere *Create New Node* (pulsante di chiusura della
  finestra, oppure `Esc`). Atteso: la maschera sparisce, l'editor principale
  risponde di nuovo a tutti i click, nessun errore nell'Output.
- [ ] **`Esc` toglie la maschera.** Riavviare la voce di prova e, con la
  maschera sul "+", premere `Esc`. Atteso: la maschera sparisce e l'editor
  risponde di nuovo a tutti i click. Ripetere con la maschera sul campo di
  ricerca: atteso lo stesso (la finestra può chiudersi anche lei, per via
  dello stesso `Esc`).

### Single Window Mode

Attivare *Editor → Editor Settings → Interface → Editor → Single Window Mode*,
riavviare l'editor come richiesto, poi ripetere:

- [ ] Il ritaglio segue il pulsante ridimensionando i pannelli.
- [ ] Click fuori dal ritaglio: nulla. Click nel ritaglio: la finestra si apre.
- [ ] Il campo di ricerca nella finestra di dialogo è evidenziato e ci si può
  scrivere; il resto della finestra di dialogo è scurito e bloccato.
- [ ] Chiudendo la finestra con la maschera attiva non restano blocchi né
  errori nell'Output.
- [ ] `Esc` toglie la maschera.

Alla fine disattivare di nuovo *Single Window Mode*.

### Ripiego se un punto fallisce nelle finestre di dialogo

Se una delle verifiche fallisce dentro la finestra di dialogo (campo non
scrivibile, click che passano dove non dovrebbero o bloccati dove non
dovrebbero, blocchi residui dopo la chiusura), il ripiego è: **nessun blocco
dei click in quella finestra, solo bordo evidenziato e fumetto.** Si attiva
con una riga, in `addons/godot_ai_tutor/editor/tutor_overlay.gd`:

```gdscript
var block_clicks_in_dialogs := false
```

Nella finestra principale la maschera continua a bloccare i click. Dopo il
cambio, ripetere le verifiche sulle finestre di dialogo.

### Esito

Da compilare da chi esegue le verifiche.

- Data, sistema operativo, versione di Godot:
- Esito con finestre separate:
- Esito con Single Window Mode:
- Ripiego attivato (sì/no) e motivo:
- Note ed errori visti nell'Output:

## Catalogo dei bersagli

Il catalogo (`addons/godot_ai_tutor/editor/target_catalog.gd`) trova il
controllo dell'editor per ogni id di `TutorIds.TARGETS`. Si controlla con
*Project → Tools → Tutor: doctor*, che stampa nell'Output una riga per id
(`[doctor] <id>: found|missing`, tra parentesi l'argomento provato, «in
dialog» se l'id vive in una finestra di dialogo e «text-dependent» se il
resolver dipende dal testo inglese). La stessa stampa si ottiene senza
interfaccia grafica:

```sh
GODOT_AI_TUTOR_DOCTOR=1 "$GODOT" --headless --path . -e
```

### Esito della verifica senza interfaccia grafica (automatica)

- Data: 2026-12-11. Godot 4.5.1.stable.official.f62fdbde1, macOS, `--headless`.
- Lingua dell'editor stampata dal doctor: `en`.
- Nessun resolver dipende dal testo: i controlli si trovano per classe,
  struttura, icona o nome interno del nodo (non tradotto).
- Gli id nelle finestre di dialogo e quelli che richiedono una scena sono
  stati verificati con una sonda provvisoria (non inclusa nel progetto) che
  crea una scena 2D non salvata con un nodo `Hero` (Sprite2D), apre le
  finestre via codice e chiama `resolve`. Nessun file scritto nel progetto,
  nessuna impostazione dell'editor o del progetto modificata.

| Id | Esito | Come è stato verificato | Dipende dal testo |
|---|---|---|---|
| `scene_dock` | found | doctor all'avvio | no |
| `scene_dock.add_node_button` | found | doctor all'avvio | no |
| `scene_dock.root_2d_button` | found | doctor all'avvio (scena vuota) | no |
| `scene_dock.attach_script_button` | found | sonda, con un nodo selezionato | no |
| `scene_tree.node` | found | sonda: `Hero` e il nodo radice trovati, nome inesistente e nome doppio → nessun bersaglio | no |
| `create_dialog.search` | found | sonda, finestra *Create New Node* aperta | no |
| `create_dialog.create_button` | found | sonda, finestra *Create New Node* aperta | no |
| `attach_script_dialog.create_button` | found | sonda, finestra *Attach Node Script* aperta | no |
| `inspector` | found | doctor all'avvio | no |
| `inspector.property` | found | sonda: `texture` di uno Sprite2D; `position` (sezione chiusa) → nessun bersaglio | no |
| `main_screen.2d` | found | doctor all'avvio | no |
| `main_screen.3d` | found | doctor all'avvio | no |
| `main_screen.script` | found | doctor all'avvio | no |
| `script_editor` | found | sonda, con la schermata Script attiva | no |
| `filesystem_dock` | found | doctor all'avvio | no |
| `filesystem.file` | found | sonda: file visibile trovato; file in cartella chiusa o fuori dall'area visibile → nessun bersaglio | no |
| `menu.scene` | found | doctor all'avvio (menu dentro la finestra) | no |
| `menu.project` | found | doctor all'avvio (menu dentro la finestra) | no |
| `project_settings.input_map_tab` | found | sonda, finestra *Project Settings* aperta | no |
| `project_settings.add_action_field` | found | sonda, scheda *Input Map* attiva | no |
| `project_settings.add_action_button` | found | sonda, scheda *Input Map* attiva | no |
| `run.play_button` | found | doctor all'avvio | no |
| `run.play_scene_button` | found | doctor all'avvio | no |
| `run.stop_button` | found | doctor all'avvio | no |
| `bottom.output` | found | doctor all'avvio (pulsante *Output*) e sonda (pannello aperto) | no |

Id tolti da `TutorIds.TARGETS`: nessuno.

Comportamenti attesi da sapere prima della verifica a schermo:

- `menu.scene` e `menu.project`: se l'editor usa il menu globale del sistema
  (macOS, barra dei menu in cima allo schermo) i menu non sono nella finestra
  e il doctor stampa `missing`: è voluto, il passo mostra solo il testo.
- `bottom.output`: con il pannello in basso chiuso il bersaglio è il pulsante
  *Output* che lo apre; con il pannello aperto è il pannello stesso.
- `scene_tree.node` e `filesystem.file`: se il nodo o il file è in un ramo
  chiuso o fuori dall'area visibile (bisogna scorrere), il bersaglio non si
  trova e il passo mostra solo il testo.

### Da verificare a schermo (persona davanti all'editor)

Editor in inglese. Tenere aperto il pannello Output.

- [ ] Con una scena 2D aperta e un nodo selezionato, *Project → Tools →
  Tutor: doctor* stampa una riga per id: tutti `found` tranne gli id «in
  dialog» e `script_editor` (se la schermata attiva non è Script); su macOS
  anche `menu.scene` e `menu.project` possono essere `missing`.
- [ ] Ripetere il doctor con l'editor in un'altra lingua (per esempio
  italiano): stesso risultato.
- [ ] Con *Create New Node* aperta, `create_dialog.search` e
  `create_dialog.create_button` si risolvono (chiamata di prova da uno script
  dell'editor) e l'evidenziazione cade sul campo di ricerca e sul pulsante
  *Create*.
- [ ] Con *Attach Node Script* aperta, `attach_script_dialog.create_button`
  si risolve e l'evidenziazione cade sul pulsante *Create*.
- [ ] Con *Project Settings → Input Map* aperta,
  `project_settings.input_map_tab`, `project_settings.add_action_field` e
  `project_settings.add_action_button` si risolvono e l'evidenziazione cade
  sulla scheda *Input Map*, sul campo *Add New Action* e sul pulsante *Add*.
- [ ] Per ogni id trovato, l'evidenziazione (bordo e ritaglio della maschera)
  cade esattamente sul controllo giusto, compresi i rettangoli parziali:
  titolo del menu *Scene*/*Project*, riga del nodo nel pannello Scene, riga
  del file nel pannello FileSystem, scheda *Input Map*.
