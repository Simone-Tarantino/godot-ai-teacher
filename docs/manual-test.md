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
tenere aperto il pannello Output (in basso): la voce di prova vi scrive righe
`[tutor-probe] ...` (click rilevato, bersaglio perso, evidenziazione tolta con
Esc) e lì compaiono eventuali errori.

**Tutta la sezione va ripetuta su Windows** (stessi passi; dove è indicato
`Cmd` usare `Ctrl`). Annotare l'esito separatamente per macOS e Windows.

### Finestre separate (impostazione predefinita)

- [ ] **Il ritaglio segue il pulsante.** Con la maschera attiva i divisori dei
  pannelli sono bloccati, quindi lo spostamento del pulsante va provocato
  dall'esterno della finestra, che la maschera non tocca. Preparazione, *prima*
  di avviare la voce di prova: spostare il pannello Scene in uno slot sul lato
  destro dell'editor (dal menu della scheda *Scene*, con le frecce di
  spostamento, oppure trascinando la scheda), così la posizione del "+"
  dipende dalla larghezza della finestra. Avviare la voce di prova, poi
  ridimensionare la finestra dell'editor dal sistema operativo: trascinare il
  bordo sinistro o destro della finestra; su macOS anche *Window → Zoom* dalla
  barra dei menu in cima allo schermo; su Windows `Win+←`/`Win+→` o il
  pulsante Ingrandisci/Ripristina della barra del titolo. Atteso: mentre la
  finestra cambia larghezza il ritaglio e il bordo restano attorno al "+", il
  fumetto resta accanto al ritaglio, tutto dentro la finestra, senza coprire
  il pulsante. Alla fine rimettere la disposizione con *Editor → Editor Layout
  → Default*.
- [ ] **Click fuori dal ritaglio: nulla.** Con la maschera sul "+", cliccare su
  altri pulsanti, menu, sull'albero della scena e nella vista centrale. Atteso:
  non succede niente, l'editor non reagisce.
- [ ] **Click nel ritaglio: la finestra si apre.** Cliccare il "+". Atteso:
  nell'Output `[tutor-probe] click rilevato sul pulsante +`, si apre *Create
  New Node* e la maschera passa sulla nuova finestra.
- [ ] **Campo di ricerca evidenziato e scrivibile.** Nella finestra *Create New
  Node* il campo di ricerca in alto è nel ritaglio, il resto della finestra è
  scurito e il fumetto è dentro la finestra. Cliccare nel campo e scrivere
  `Sprite`. Atteso: il testo compare e l'elenco si filtra; i click sull'elenco
  e sui pulsanti *Create*/*Cancel* sono bloccati.
- [ ] **Click rilevato in una finestra nativa.** Con le finestre separate
  *Create New Node* è una finestra del sistema operativo a sé. Cliccare nel
  campo di ricerca evidenziato. Atteso: nell'Output `[tutor-probe] click
  rilevato sul campo di ricerca` (una riga per click) e il campo prende il
  focus.
- [ ] **Menu a comparsa aperti dal controllo evidenziato.** Con la maschera sul
  campo di ricerca, clic destro nel campo. Atteso: il menu contestuale del
  campo (*Cut*, *Copy*, *Paste*, *Select All*...) compare sopra la parte
  scurita, non è scurito e le sue voci si possono cliccare (provare *Select
  All*, poi scrivere: il testo selezionato viene sostituito).
- [ ] **Scorciatoie da tastiera fuori dal ritaglio.** Prima di avviare la voce
  di prova cliccare un nodo nel pannello Scene (per dargli il focus) e
  controllare che `Cmd+A` apra *Create New Node*; chiuderla. Avviare la voce
  di prova (maschera sul "+") e premere `Cmd+A`. Atteso: *Create New Node* si
  apre comunque (la maschera non blocca la tastiera), nell'Output non compare
  `[tutor-probe] click rilevato`, il campo di ricerca **non** viene
  evidenziato (la prova non avanza) e, chiusa la finestra, la maschera è
  ancora sul "+".
- [ ] **Chiudere la finestra con la maschera attiva.** Con la maschera sul
  campo di ricerca, chiudere *Create New Node* con il pulsante di chiusura
  della barra del titolo. Atteso: nell'Output `[tutor-probe] bersaglio perso`,
  la maschera sparisce, l'editor principale risponde di nuovo a tutti i
  click, nessun errore nell'Output.
- [ ] **`Esc` toglie l'evidenziazione e basta.** Avviare la voce di prova e,
  con la maschera sul "+", premere `Esc`. Atteso: nell'Output
  `[tutor-probe] evidenziazione tolta con Esc`, la maschera sparisce, non si
  riattiva da sola, l'editor risponde di nuovo a tutti i click e lo stesso
  `Esc` non produce altri effetti nell'editor. Ripetere con la maschera sul
  campo di ricerca: atteso lo stesso, e *Create New Node* **resta aperta**;
  un secondo `Esc` (ora senza maschera) la chiude come al solito.
- [ ] **Fumetto con scala dell'editor sopra il 100% (HiDPI).** Impostare
  *Editor → Editor Settings → Interface → Editor → Display Scale* a 150% e poi
  a 200% (l'editor chiede di riavviarsi). A ogni scala avviare la voce di
  prova più volte, guardando il primo istante in cui compare il fumetto, sia
  sul "+" sia sul campo di ricerca. Atteso: testo leggibile e della scala
  giusta, a capo dentro il fumetto (larghezza massima circa 320 punti × la
  scala), fumetto tutto dentro la finestra e accanto al ritaglio già dal primo
  fotogramma (niente fumetto stretto, tagliato o fuori posto che poi si
  sistema). Alla fine rimettere la scala precedente.

### Single Window Mode

Attivare *Editor → Editor Settings → Interface → Editor → Single Window Mode*,
riavviare l'editor come richiesto, poi ripetere:

- [ ] Il ritaglio segue il pulsante ridimensionando la finestra dell'editor dal
  sistema operativo, con il pannello Scene a destra (stessa preparazione di
  sopra).
- [ ] Click fuori dal ritaglio: nulla. Click nel ritaglio: la finestra si apre.
- [ ] Il campo di ricerca nella finestra di dialogo è evidenziato e ci si può
  scrivere; il resto della finestra di dialogo è scurito e bloccato.
- [ ] Il clic destro nel campo evidenziato apre il menu contestuale sopra la
  parte scurita e le sue voci si possono cliccare.
- [ ] Con la maschera sul campo di ricerca, il pulsante di chiusura nella barra
  del titolo della finestra incorporata *Create New Node* funziona (la barra
  del titolo non è coperta dalla maschera): la finestra si chiude,
  nell'Output `[tutor-probe] bersaglio perso`, nessun blocco residuo né
  errori.
- [ ] `Cmd+A` con la maschera sul "+" apre *Create New Node* e la prova non
  avanza (come sopra).
- [ ] `Esc` toglie l'evidenziazione senza chiudere la finestra di dialogo (come
  sopra).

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

Da compilare da chi esegue le verifiche, una volta per macOS e una per Windows.

- Data, sistema operativo, versione di Godot:
- Esito con finestre separate:
- Esito con Single Window Mode:
- Esito HiDPI (150%, 200%):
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
- Colonna «Doctor senza interfaccia»: l'esito del comando qui sopra, così
  com'è all'avvio (nessuna scena, schermata 2D, cartelle chiuse). Si
  riproduce con quel comando.
- Colonna «Con la sonda di sviluppo»: l'esito di una sonda provvisoria **non
  inclusa nel progetto** (quindi non riproducibile senza riscriverla), che
  crea una scena 2D non salvata con un nodo `Hero` (Sprite2D), lo seleziona,
  apre le cartelle del FileSystem, passa alla schermata Script, apre le
  finestre di dialogo via codice e chiama `resolve`. Nessun file scritto nel
  progetto, nessuna impostazione dell'editor o del progetto modificata.
  «—» = non serviva la sonda.

| Id | Doctor senza interfaccia | Con la sonda di sviluppo (non inclusa) | Dipende dal testo |
|---|---|---|---|
| `scene_dock` | found | — | no |
| `scene_dock.add_node_button` | found | — | no |
| `scene_dock.root_2d_button` | found | — (all'avvio la scena è vuota) | no |
| `scene_dock.attach_script_button` | missing (nessun nodo selezionato) | found, con un nodo selezionato | no |
| `scene_tree.node` | missing (nessuna scena) | found: `Hero` e il nodo radice; nome inesistente e nome doppio → nessun bersaglio | no |
| `create_dialog.search` | missing (in dialog) | found, *Create New Node* aperta | no |
| `create_dialog.create_button` | missing (in dialog) | found, *Create New Node* aperta | no |
| `attach_script_dialog.create_button` | missing (in dialog) | found, *Attach Node Script* aperta | no |
| `inspector` | found | — | no |
| `inspector.property` | missing (nessun oggetto modificato) | found: `texture` di uno Sprite2D; `position` (sezione chiusa) → nessun bersaglio | no |
| `main_screen.2d` | found | — | no |
| `main_screen.3d` | found | — | no |
| `main_screen.script` | found | — | no |
| `script_editor` | missing (schermata 2D attiva) | found, schermata Script attiva | no |
| `filesystem_dock` | found | — | no |
| `filesystem.file` | missing (cartelle chiuse) | found per un file visibile; cartella chiusa o riga fuori dall'area visibile → nessun bersaglio | no |
| `menu.scene` | found (menu dentro la finestra) | — | no |
| `menu.project` | found (menu dentro la finestra) | — | no |
| `project_settings.input_map_tab` | missing (in dialog) | found, *Project Settings* aperta | no |
| `project_settings.add_action_field` | missing (in dialog) | found, scheda *Input Map* attiva | no |
| `project_settings.add_action_button` | missing (in dialog) | found, scheda *Input Map* attiva | no |
| `run.play_button` | found | — | no |
| `run.play_scene_button` | found | — | no |
| `run.stop_button` | found | — | no |
| `bottom.output` | found (pulsante *Output*) | found anche con il pannello aperto (il pannello stesso) | no |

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
- [ ] **Bersaglio che sparisce.** Con il tutor che evidenzia il campo di
  ricerca di *Create New Node*, chiudere la finestra; ripetere spostando il
  pannello Scene su un'altra scheda del suo slot mentre il "+" è evidenziato.
  Atteso: la maschera smette subito di bloccare i click e il tutor torna
  all'evidenziazione precedente che si trova (o al solo testo).
- [ ] **Proprietà in fondo all'Inspector.** Finestra dell'editor piccola, un
  nodo con molte proprietà, evidenziare una proprietà in fondo all'elenco
  (non visibile senza scorrere). Atteso: solo testo, oppure l'evidenziazione
  sulla proprietà quando la si fa scorrere in vista; mai un ritaglio sopra un
  altro pannello.
- [ ] **Riga dell'albero della scena che si sposta.** Con una riga del pannello
  Scene evidenziata, aggiungere un nodo sopra di essa, poi scorrere l'albero.
  Atteso: entro un attimo l'evidenziazione segue la riga del nodo giusto.
- [ ] **Finestre che riusano *Create New Node*.** Aprire *Change Type* e
  *Reparent to New Node* dal menu contestuale di un nodo con il tutor su
  `create_dialog.search` / `create_dialog.create_button`. Annotare che cosa
  viene evidenziato (atteso: il campo di ricerca e il pulsante di conferma di
  quella finestra, anche se si chiama *Change* o simile).
- [ ] ***Attach Node Script* e *New Script*.** Aprire *New Script* dal pannello
  FileSystem e dall'editor di script. Annotare se
  `attach_script_dialog.create_button` lo evidenzia (è la stessa classe di
  finestra) e se è un problema per i tutorial.
- [ ] **Pannelli staccati.** Rendere flottanti i pannelli Scene, FileSystem e
  Inspector e aprire l'editor di script in una finestra separata. Atteso: per
  ogni id di quei pannelli l'evidenziazione cade sul controllo giusto nella
  finestra staccata, oppure il passo mostra solo il testo.
- [ ] **macOS con il menu globale.** `menu.scene` e `menu.project` danno solo
  il testo (doctor: `missing`), senza ritagli fuori posto.
- [ ] **Editor non in inglese.** Gli id che si affidano a nomi interni dei
  nodi, `main_screen.2d`, `main_screen.3d`, `main_screen.script`,
  `menu.scene` e `menu.project`, risultano `found` come in inglese.
