# Verifiche manuali

> **Stato: le verifiche di questo file non sono state completate** e le caselle sono
> tutte da spuntare. Il plugin è stato usato su macOS durante lo sviluppo; su Windows e
> con i fornitori diversi da Anthropic (OpenAI, DeepSeek, Gemini, Z.ai) non è stato
> provato. I test automatici (`tests/unit`) girano senza interfaccia
> grafica e senza rete: coprono solo la logica (validazione, motore, flusso,
> maschera e pannello con input simulato), non quello che si vede sullo schermo.

Verifiche che richiedono l'editor con interfaccia grafica e una persona
davanti allo schermo.

Le etichette citate qui sono quelle italiane: scegliere *Italiano* in
*Settings → Language* (il pannello si chiama *Teacher* in inglese, *Tutor* in italiano).

## Primo avvio (dieci minuti)

Da fare per primo; il resto del file dopo.

- [ ] Aprire questo repository con Godot 4.5 (comando qui sotto). Atteso: il
  pannello *Tutor* compare nella colonna di destra, nessun errore nell'Output.
- [ ] *Project → Tools → Tutor: doctor*. Atteso: una riga `[doctor] <id>:
  found|missing` per id nell'Output (vedi «Catalogo dei bersagli»).
- [ ] *Project → Tools → Tutor: prova maschera*. Atteso: il "+" del pannello
  Scene evidenziato; click sul "+" apre *Create New Node* (vedi «Maschera»).
- [ ] *Impostazioni* nel pannello: incollare la API key, lasciare la spunta
  del consenso come si preferisce, *Salva*.
- [ ] In un progetto di prova (vedi «Percorso di riferimento») chiedere
  `un personaggio 2D che muovo con le frecce` e fare i primi tre passi.
  Atteso: ogni click sul controllo evidenziato funziona al primo colpo e porta
  all'evidenziazione successiva; ogni passo si chiude da solo dopo l'azione.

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
con una riga, in `addons/godot_ai_teacher/editor/tutor_overlay.gd`:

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

Il catalogo (`addons/godot_ai_teacher/editor/target_catalog.gd`) trova il
controllo dell'editor per ogni id di `TutorIds.TARGETS`. Si controlla con
*Project → Tools → Tutor: doctor*, che stampa nell'Output una riga per id
(`[doctor] <id>: found|missing`, tra parentesi l'argomento provato, «in
dialog» se l'id vive in una finestra di dialogo e «text-dependent» se il
resolver dipende dal testo inglese). La stessa stampa si ottiene senza
interfaccia grafica:

```sh
GODOT_AI_TEACHER_DOCTOR=1 "$GODOT" --headless --path . -e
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
- [ ] Con *Create New Node* aperta (con *Tutor: prova maschera* o durante il
  Percorso di riferimento), l'evidenziazione cade sul campo di ricerca e sul
  pulsante *Create*.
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

## Percorso di riferimento

Verifica completa del tutor con una API key Anthropic vera. Serve un
**progetto di prova separato** (vuoto, sotto git) in cui copiare
`addons/godot_ai_teacher/` e abilitare il plugin in *Project → Project Settings
→ Plugins*. Prima di cominciare, nel progetto di prova: `git init`, `git add
-A`, `git commit -m base`, così alla fine `git status` mostra solo ciò che è
cambiato.

La API key si inserisce **solo** dal pannello: pulsante *Impostazioni* del
pannello *Tutor* → campo *API key* (fornitore *Anthropic (Claude)*) → *Salva*. Non va mai scritta in
file del progetto, in script, nel terminale o in chat. Nella stessa finestra
scegliere il modello e il livello (*Parto da zero* per questa prova).

Editor in inglese, pannello Output aperto. Tutta la sezione va ripetuta su
Windows.

- [ ] **Avvio e consenso.** Nel campo del pannello *Tutor* scrivere
  `un personaggio 2D che muovo con le frecce` e premere *Crea tutorial*.
  Atteso: al primo uso compare la finestra del consenso con il testo «Per
  generare i tutorial, il contenuto di questo progetto (scene, script,
  impostazioni) viene inviato ad Anthropic tramite la tua API key. Vuoi
  continuare?» seguito da «La scelta vale per tutti i progetti aperti con
  questo editor; puoi revocarla in Impostazioni.»; con *Continua* compare l'indicatore di attesa, i pulsanti sono
  disattivati, poi il Percorso (titolo, «Passo 1 di N», barra di avanzamento,
  passi ripiegati) e la scheda del primo passo con *Perché*, *Cosa fare* ed
  evidenziazione.
- [ ] **Passi `action` che si chiudono da soli.** Seguire ogni passo `action`
  facendo l'azione evidenziata. Atteso: entro circa 1 secondo dall'azione il
  passo si chiude da solo (✓ verde nel Percorso) senza premere *Verifica*,
  e arriva il passo successivo.
- [ ] **Evidenziazioni sul controllo giusto.** A ogni evidenziazione il
  ritaglio cade sul controllo indicato dal testo, anche nelle finestre di
  dialogo (*Create New Node*, *Attach Node Script*, *Project Settings → Input
  Map*). Se un bersaglio non si trova, la sezione *Dove guardare* dice
  «Evidenziazione non disponibile per questo passo.» ed elenca i testi delle
  evidenziazioni; mai un ritaglio sul controllo sbagliato.
- [ ] **Il click sul controllo evidenziato arriva al controllo.** Nei passi
  con più evidenziazioni di fila (per esempio nodo nell'albero della scena →
  pulsante per allegare lo script; nodo → proprietà nell'Inspector; campo
  *Add New Action* → pulsante *Add* nella Input Map) un solo click sul
  controllo evidenziato lo usa davvero (il nodo risulta selezionato, il campo
  riceve il cursore e si può scrivere) e la maschera passa al controllo
  successivo. Mai un click «a vuoto» che sposta solo la maschera.
- [ ] **Evidenziazione saltata in avanti.** Su macOS con la barra dei menu di
  sistema (o su un nodo in un ramo chiuso dell'albero): la riga «Evidenziazione
  non disponibile…» con il testo dell'evidenziazione mancante; aprendo a mano
  la finestra indicata (per esempio *Project Settings*) compare
  l'evidenziazione successiva (per esempio la scheda *Input Map*). Su macOS le
  spiegazioni descrivono a parole il menu in cima allo schermo.
- [ ] **Pannello che scorre.** Con una scaletta lunga, un passo di codice, un
  suggerimento e la soluzione aperti, il pannello *Tutor* scorre in verticale;
  l'Inspector e la finestra dell'editor non vengono schiacciati o allargati.
- [ ] **Gioco già avviato.** In un passo «avvia il gioco», se il gioco era
  rimasto aperto da un passo precedente il passo non si chiude da solo:
  serve fermarlo e avviarlo di nuovo.
- [ ] **Pannello usabile sotto la maschera.** Con un'evidenziazione attiva i
  pulsanti del pannello *Tutor* rispondono ai click. *Nascondi
  evidenziazione* toglie la maschera e la scheda mostra *Dove guardare* con
  «Hai nascosto l'evidenziazione.», i testi delle evidenziazioni in elenco e
  il piccolo pulsante *Mostra evidenziazione*, che rimette l'evidenziazione
  del passo corrente. Con `Esc` sulla maschera: stessa sezione, con il testo
  dell'evidenziazione tolta nell'elenco, e lo stesso *Mostra evidenziazione*
  (mai «Evidenziazione non disponibile»).
- [ ] **Finestre del plugin sopra la maschera (finestre separate).** Con
  un'evidenziazione attiva aprire una alla volta: *Impostazioni*, la finestra
  del consenso (prima volta, o dopo aver tolto `godot_ai_teacher/consent_v2` da
  *Editor Settings*), la conferma di *Mostra soluzione*, il dialogo di *L'ho
  fatto diversamente* e la conferma di sostituzione (*Crea tutorial* con un
  tutorial in corso). Atteso per ciascuna: compare sopra la parte scurita, non
  è scurita, i suoi campi e pulsanti si possono usare, `Esc` chiude la
  finestra (e non fa altro).
- [ ] **Finestre del plugin sopra la maschera (Single Window Mode).** Stessa
  prova con *Single Window Mode* attivo (riavviare l'editor); alla fine
  disattivarlo.
- [ ] **Invio nel campo richiesta durante l'attesa.** Mentre è visibile
  «Attendi la risposta…», scrivere una richiesta nel campo e premere Invio.
  Atteso: non succede nulla (nessuna nuova richiesta, nessuna conferma).
- [ ] **Passo di codice senza soluzione.** Arrivati al passo dello script
  (pulsanti *Verifica*, *L'ho fatto diversamente*, *Salta passo*,
  *Suggerimento*, *Mostra soluzione*; righe Script, Scopo, Concetti). Atteso:
  la spiegazione dice cosa deve fare il codice e quali funzioni servono, ma
  non contiene il codice risolutivo.
- [ ] ***Verifica* con codice sbagliato.** Scrivere uno script che non muove
  il personaggio, salvarlo, premere *Verifica*. Atteso: il pannello spiega
  cosa non va, senza dare la soluzione; il passo resta aperto.
- [ ] **Tre suggerimenti progressivi.** Premere *Suggerimento* tre volte.
  Atteso: «Suggerimento 1 di 3» (indizio concettuale), «2 di 3» (struttura a
  parole), «3 di 3» (frammento parziale, mai completo); un quarto click ripete
  il livello 3.
- [ ] **Soluzione su richiesta, non copiabile.** Premere *Mostra soluzione*.
  Atteso: prima la conferma «Vuoi davvero vedere la soluzione? Provare ancora
  o chiedere un suggerimento ti insegna di più.»; con *Annulla* non succede
  nulla; con *OK* compare la soluzione con l'elenco dei file da toccare, per
  ciascuno cosa metterci e perché. Il testo non si può selezionare, il clic
  destro non apre menu, `Cmd+C` / `Ctrl+C` non copia nulla e non c'è alcun
  pulsante che inserisca il codice. Ricopiato a mano lo script, *Verifica*
  chiude il passo.
- [ ] ***L'ho fatto diversamente*.** In un passo che chiede un
  `CharacterBody2D`, aggiungere invece un `Area2D`, premere *L'ho fatto
  diversamente* e descrivere cosa si è fatto e perché. Atteso: l'AI giudica;
  se accetta, il passo è segnato «(fatto diversamente)» e la scaletta cambia per seguire la strada
  scelta (le modifiche si vedono nel pannello); se non accetta, il pannello
  spiega cosa manca e il passo resta aperto.
- [ ] ***Salta passo*.** Premere *Salta passo* su un passo. Atteso: il passo
  è segnato «(saltato)», si passa al successivo (la scaletta può essere rivista).
- [ ] **Passo di sola osservazione.** Se il tutorial ha un passo `observe`,
  ha solo *Ho visto* (pulsante principale) e *Salta passo*; *Ho visto* lo
  segna «(visto)».
- [ ] **Percorso e passo corrente si distinguono.** Con il pannello alla
  larghezza predefinita (colonna di destra), a colpo d'occhio: il Percorso in
  alto (titolo in grassetto più grande, «Passo n di N», barra) e sotto la
  scheda del passo con sfondo proprio e bordo d'accento a sinistra. Nella
  scheda si leggono senza scorrere di lato «PASSO n DI N», il titolo,
  «Cosa impari», *Perché* (solo il concetto) e *Cosa fare* (azioni numerate,
  una per riga); *Verifica* (o *Ho visto*) spicca, *Salta passo* è piatto.
- [ ] **Elenco dei passi lungo.** Con un tutorial di molti passi l'elenco aperto
  resta basso e scorre al suo interno, partendo dal passo corrente; arrivati in
  fondo la rotella fa scorrere il pannello. Con pochi passi non c'è barra.
- [ ] **Passi ripiegati e aperti.** Con un passo in corso l'elenco dei passi
  è ripiegato; *Mostra tutti i passi* lo apre (il pulsante diventa *Nascondi
  i passi*): fatti con ✓ verde e testo attenuato, saltati con «(saltato)», il
  corrente con → in colore d'accento e grassetto su sfondo evidenziato, i
  futuri numerati. Il passo corrente si riconosce subito; i segni si vedono
  (nessun quadratino al posto di un carattere).
- [ ] **Rivedere un passo chiuso.** Con almeno due passi chiusi e il corrente
  evidenziato: aprire l'elenco e cliccare un passo fatto. Atteso: sotto il
  mouse la riga si illumina; la scheda mostra il passo con il bordo attenuato,
  «Stai rivedendo un passo passato. Stato: …», nessun *Verifica*; nessun
  riquadro dentro la scheda; l'evidenziazione sparisce e l'occhio è
  disattivato. Con le frecce si sfogliano i passi chiusi; *Torna al passo
  corrente* riporta la scheda di prima e l'evidenziazione riparte dallo stesso
  controllo. Un passo futuro non si clicca.
- [ ] **Rivedere da tastiera.** Con `Tab` si arriva alle righe dei passi chiusi
  (bordo d'accento) e `Invio` le apre; sulle frecce `Invio` ripetuto continua
  a sfogliare senza perdere il focus.
- [ ] **Il passo si chiude mentre se ne rivede un altro.** Con un passo
  `action` corrente, aprire un passo passato e fare a mano l'azione richiesta.
  Atteso: la revisione resta aperta e dice che il passo corrente si è chiuso;
  al ritorno c'è il passo nuovo con la sua evidenziazione.
- [ ] **Revisione, «Cos'è questo?» e riferimenti.** Durante una revisione
  accendere e spegnere *Cos'è questo?*, poi cliccare un riferimento nella chat
  e chiuderlo con `Esc`: l'evidenziazione del passo non ricompare finché non si
  torna al passo corrente.
- [ ] **Esportare un passo.** Il dischetto nella scheda (corrente e poi
  rivista): la finestra di salvataggio si apre sopra l'editor con «Passo n -
  titolo.md»; cambiando il filtro in HTML l'estensione cambia. Salvare in
  entrambi i formati: la riga in fondo al pannello dice dove, senza spostare il
  testo che si sta leggendo. Esportare di nuovo dopo un HTML: il nome proposto
  finisce in `.html`, non in `.md.html`. Aprire l'`.html` nel browser:
  accenti giusti, numeri e grassetto a posto; l'anteprima di stampa (PDF) è
  leggibile e non lascia titoli soli in fondo alla pagina.
- [ ] **Esportare il tutorial.** Il dischetto accanto a «PERCORSO», a metà
  tutorial e a tutorial finito: indice con collegamenti (HTML), tutti i passi,
  quelli futuri con «Passo non ancora preparato», nessuna soluzione.
- [ ] **Esportazione che non riesce.** Salvare in una cartella senza permesso di
  scrittura: errore in rosso, senza *Riprova*. Salvare sopra un file esistente:
  Godot chiede conferma. Annullare la finestra: non succede nulla.
- [ ] **A tutorial finito** i passi si aprono ancora dall'elenco; creando un
  tutorial nuovo la revisione si chiude da sola.
- [ ] **Contrasto sul tema scuro e su quello chiaro.** Con il tema
  predefinito (scuro) e poi con *Editor Settings → Interface → Theme →
  Preset* «Light» (riavviando se serve): testo attenuato («Cosa impari», la
  didascalia, i passi fatti) leggibile, riquadro «Non ancora:» e riquadro del
  suggerimento distinguibili dalla scheda, testo di *Verifica* leggibile sul
  colore d'accento. Alla fine rimettere il tema di prima.
- [ ] **Avanzamento salvato prima di questa versione.** Riprendere un
  tutorial salvato con una versione precedente del plugin. Atteso: si riapre
  allo stesso passo; il passo già dettagliato mostra la sua spiegazione in
  un'unica sezione *Spiegazione*, senza *Cosa fare*; i passi successivi
  arrivano con *Perché* e *Cosa fare*.
- [ ] **Ripresa dopo la chiusura di Godot.** A metà tutorial chiudere Godot e
  riaprire il progetto. Atteso: il pannello mostra la stessa scaletta con gli
  stessi segni e riprende dal passo corrente.
- [ ] **Fine.** Completato l'ultimo passo il pannello dice «Tutorial
  completato! Puoi scrivere una nuova richiesta.»; una nuova richiesta parte
  senza chiedere conferma. Con un tutorial in corso, invece, *Crea tutorial*
  chiede prima se sostituirlo.
- [ ] **Nessun file toccato dal plugin.** Nel progetto di prova eseguire
  `git status` (e `git status --ignored`). Atteso: oltre ai file creati a mano
  seguendo il tutorial (scene, script, `project.godot` per l'Input Map
  modificata dalla persona), l'unico file scritto dal plugin è
  `.godot_ai_teacher/progress.json` (presente durante il tutorial, cancellato a
  tutorial finito). Nessuna scena, script o impostazione del progetto è stata
  creata o cambiata da un pulsante del tutor.

## Errori e consenso

Stesso progetto di prova, pannello Output aperto. Dopo ogni prova
controllare che nell'Output non compaiano errori di script.

- [ ] **Chiave vuota.** In *Impostazioni* svuotare il campo della API key e
  salvare; premere *Crea tutorial*. Atteso: il pannello chiede di inserire la
  API key e si apre *Impostazioni*; nessuna richiesta parte. Inserita la
  chiave e premuto *Salva*, la richiesta parte da sola. Ripetere chiudendo
  *Impostazioni* con *Cancel*: il pannello dice «Non è stato inviato nulla:
  senza API key il tutor non può chiamare il modello.».
- [ ] **Chiave sbagliata.** Inserire una chiave inventata, premere *Crea
  tutorial*. Atteso: in rosso «La API key non è valida o non ha i permessi.» e
  il pulsante *Riprova*. Inserire la chiave giusta in *Impostazioni*, premere
  *Riprova*: la richiesta riparte e arriva la scaletta.
- [ ] **Rete staccata.** Staccare la rete (Wi‑Fi spento o cavo scollegato) e
  premere *Verifica* su un passo di codice, oppure creare un tutorial.
  Atteso: in rosso «Non riesco a contattare il modello. Controlla la connessione e
  riprova.» con *Riprova*. Riattaccare la rete e premere *Riprova*: la stessa
  azione riparte e va a buon fine.
- [ ] **Dettaglio del passo non arrivato.** Staccare la rete subito prima che
  un passo si chiuda (o mentre il passo successivo viene preparato). Atteso:
  errore in rosso con *Riprova* e, nel passo, «Questo passo non è ancora
  pronto.» con un altro *Riprova* e *Salta passo* al posto degli altri
  pulsanti del passo (durante l'attesa, invece, il passo dice «Preparo il
  passo…» senza *Riprova* né *Salta passo*). Con la rete di nuovo attiva,
  *Riprova* prepara il passo; *Salta passo* lo segna «(saltato)» e passa al successivo.
- [ ] ***Crea tutorial* fallito sopra un tutorial in corso.** Con un tutorial
  in corso e un'evidenziazione attiva, staccare la rete e premere *Crea
  tutorial* con una nuova richiesta, confermando la sostituzione. Atteso:
  errore in rosso; il tutorial di prima resta e la sua evidenziazione
  ricompare.
- [ ] **Revoca del consenso.** In *Impostazioni* togliere la spunta «Consento
  l'invio del progetto ad Anthropic» e salvare. Atteso: alla richiesta
  successiva ricompare la finestra del consenso e, con *No, non inviare*, non
  parte nulla. Riaprendo *Impostazioni* la spunta riflette la scelta. La scelta
  vale anche aprendo un altro progetto con lo stesso editor.
- [ ] **Salvataggio dei progressi impossibile.** Rendere la cartella
  `.godot_ai_teacher/` del progetto di prova di sola lettura durante un
  tutorial. Atteso: una sola volta il pannello dice «Non riesco a salvare i
  progressi: …»; il tutorial continua. (Su Windows provare anche con
  `progress.json` aperto in un altro programma.)
- [ ] **Consenso negato.** Su un'installazione nuova (o dopo aver tolto
  l'impostazione `godot_ai_teacher/consent_v2` da *Editor Settings*), premere *Crea
  tutorial* e nella finestra del consenso scegliere *No, non inviare* (o
  chiuderla). Atteso: il pannello dice «Non è stato inviato nulla: senza il tuo
  consenso il tutor non può chiamare il modello.» e non parte nessuna richiesta
  (nessun indicatore di attesa).
- [ ] **Tutorial ripreso senza consenso.** A metà tutorial chiudere Godot,
  togliere `godot_ai_teacher/consent_v2` da *Editor Settings* (o metterlo a
  `false`) e riaprire il progetto. Atteso: nessuna finestra all'avvio; il
  pannello mostra la scaletta salvata. Premere *Verifica* (passo già
  preparato) o *Riprova* (passo da preparare, con l'avviso «Tutorial ripreso.
  Per preparare il passo serve il modello: premi Riprova.»): compare la finestra
  del consenso. Con *No, non inviare* il tutorial resta com'era e il pannello
  dice che non è stato inviato nulla; premendo di nuovo e scegliendo
  *Continua* lo **stesso** tutorial prosegue dal passo corrente, senza
  passare da *Crea tutorial*.
- [ ] **Tutorial ripreso senza API key.** Come sopra, ma svuotando la API key
  in *Impostazioni* prima di chiudere Godot. Atteso: alla riapertura nessuna
  finestra; *Riprova* apre *Impostazioni*; salvata la chiave, lo stesso
  tutorial prosegue.
- [ ] **Scena chiusa a metà passo.** Durante un passo `action` chiudere la
  scena aperta. Atteso: nessun errore nell'Output; premendo *Verifica* il
  pannello dice che manca una scena aperta; la maschera, se il bersaglio
  sparisce, torna al solo testo.
- [ ] **Lingua e versione.** Con l'editor in un'altra lingua il pannello
  mostra l'avviso sulla lingua; con una versione di Godot fuori da 4.5–4.8
  mostra «Plugin provato con Godot dalla 4.5 alla 4.8: con questa versione
  alcune evidenziazioni potrebbero
  mancare.» e il plugin funziona comunque.
- [ ] **Disattivare e riattivare il plugin.** In *Project Settings →
  Plugins* disattivare e riattivare il plugin più volte. Atteso: un solo
  pannello *Tutor*, una sola coppia di voci *Tutor: …* nel menu *Project →
  Tools*, nessuna maschera rimasta sull'editor, nessun errore nell'Output.

## Fornitori

Servono chiavi vere per ogni fornitore. Pannello Output aperto; dopo ogni
prova controllare che nell'Output non compaiano errori di script né la chiave.

- [ ] **Chi aveva già configurato Anthropic.** Con un editor in cui il plugin
  era già configurato (chiave, modello, consenso), aprire *Impostazioni*.
  Atteso: *Fornitore* è *Anthropic (Claude)*, chiave, modello e spunta del
  consenso sono quelli di prima; *Crea tutorial* funziona senza chiedere nulla.
- [ ] **Valori per fornitore.** In *Impostazioni* scegliere *OpenAI (GPT)*:
  chiave vuota, modello `gpt-6.2-sol`, spunta «Consento l'invio del progetto
  a OpenAI» tolta. Scrivere una chiave, tornare ad *Anthropic (Claude)*:
  compaiono i valori di Anthropic; tornare a OpenAI: la chiave scritta è
  ancora lì. *Cancel* e riaprire: la chiave di OpenAI non c'è più. Ripetere e
  premere *Salva*: riaprendo, OpenAI è il fornitore scelto con la sua chiave.
- [ ] **Modelli suggeriti.** Per ogni fornitore il menu *Suggeriti* elenca i
  modelli della tabella della guida e una voce riempie il campo *Modello*; il
  campo accetta anche un nome scritto a mano.
- [ ] **Consenso separato.** Con il consenso dato ad Anthropic, passare a
  DeepSeek con una chiave e premere *Crea tutorial*. Atteso: la finestra del
  consenso si intitola «Invio del progetto a DeepSeek» e nomina DeepSeek nel
  testo; con *No, non inviare* non parte nulla. Tornati ad Anthropic, nessuna
  finestra.
- [ ] **OpenAI** (`gpt-6.2-sol`): *Crea tutorial*, un passo, un
  suggerimento, una spiegazione di «Cos'è questo?». Atteso: tutto arriva,
  nessun «Risposta del modello non leggibile».
- [ ] **DeepSeek** (`deepseek-v4-pro`, poi `deepseek-flash`): come sopra.
- [ ] **Gemini** (`gemini-3.8-flash`): come sopra. Da controllare in
  particolare: che `response_format: json_schema` sia accettato e che
  `max_tokens` sia rispettato (nella documentazione non è verificato); un
  errore «Richiesta rifiutata: …» va annotato con il suo testo.
- [ ] **Z.ai** (`glm-5.4`): come sopra.
- [ ] **Chiave sbagliata per ogni fornitore.** Atteso: «La API key non è
  valida o non ha i permessi.».
- [ ] **Cache condivisa.** Con Anthropic aprire «Cos'è questo?» su un
  controllo fuori catalogo; passare a OpenAI e cliccare lo stesso controllo.
  Atteso: la stessa spiegazione subito, senza richiesta. *Rigenera* con
  OpenAI, poi tornare ad Anthropic: si vede la spiegazione rigenerata.

## Windows

Da fare su Windows con Godot 4.5.x, da una persona davanti allo schermo.
Nessuna verifica di questo file è stata ancora fatta a schermo, né su macOS né
su Windows. Segnare ogni punto solo dopo averlo visto.

Preparazione: Godot 4.5.x per Windows, il progetto scaricato (per esempio con
`git clone`), un terminale PowerShell nella cartella del progetto. In tutti i
comandi `<PERCORSO>\Godot.exe` va sostituito con il percorso dell'eseguibile di
Godot (per esempio `C:\Godot\Godot_v4.5.1-stable_win64.exe`; usare la versione
`_console.exe` per tutti i comandi PowerShell di questa sezione: l'eseguibile
normale non fa aspettare PowerShell e non scrive nel terminale, quindi
`$LASTEXITCODE` può restare vuoto o vecchio).

- [ ] **Versione.** Annotare la versione esatta di Godot
  (`& "<PERCORSO>\Godot.exe" --version`) e la versione di Windows.
- [ ] **Test automatici.** Eseguire, nella cartella del progetto:

  ```powershell
  & "<PERCORSO>\Godot.exe" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit
  ```

  Atteso: stessa conclusione che su macOS. Leggere la riga finale «All tests
  passed!» e il numero di script di test eseguiti (riga `Scripts`, da
  confrontare con quello di macOS); il codice di uscita (`$LASTEXITCODE`
  subito dopo il comando) da solo non basta, perché GUT esce con 0 anche se
  uno script di test non si carica. Annotare l'esito e l'eventuale test che
  fallisce.
- [ ] **Doctor senza interfaccia.** Eseguire:

  ```powershell
  $env:GODOT_AI_TEACHER_DOCTOR = "1"
  & "<PERCORSO>\Godot.exe" --headless --path . -e
  Remove-Item Env:GODOT_AI_TEACHER_DOCTOR
  ```

  Confrontare le righe `[doctor] <id>: ...` con la tabella della sezione
  «Catalogo dei bersagli». Annotare ogni differenza.
- [ ] **Doctor dall'editor.** Aprire il progetto (`& "<PERCORSO>\Godot.exe"
  --path . -e`), aprire una scena 2D con un nodo selezionato, eseguire
  *Project → Tools → Tutor: doctor* e leggere l'Output. Atteso: come nella
  prima voce di «Da verificare a schermo» del catalogo. Su Windows il menu è
  dentro la finestra: `menu.scene` e `menu.project` devono risultare `found` e
  l'evidenziazione deve cadere sul titolo del menu *Scene* / *Project* (a
  differenza di macOS, dove ripiegano sul testo).
- [ ] **Ripetere ogni sezione di questo file su Windows**, annotando l'esito
  separatamente da macOS:
  - [ ] *Maschera*: finestre separate, Single Window Mode, HiDPI (al posto di
    `Cmd` usare `Ctrl`); compilare «Esito» per Windows.
  - [ ] *Catalogo dei bersagli*: tutti i punti di «Da verificare a schermo».
  - [ ] *Percorso di riferimento*: tutta la sezione, con una API key vera
    inserita solo dal pannello *Impostazioni*.
  - [ ] *Errori e consenso*: tutta la sezione.
- [ ] **Avanzamento salvato a ogni passo.** Il file
  `.godot_ai_teacher/progress.json` viene riscritto a ogni passo: il plugin
  scrive `progress.json.tmp` e lo rinomina su `progress.json`, e su Windows
  rinominare sopra un file esistente può comportarsi diversamente che su
  macOS. Nel progetto di prova, durante un tutorial: dopo il primo passo
  chiuso aprire `progress.json` e annotare il passo corrente e la data di
  modifica del file; chiudere il secondo passo e controllare che il file sia
  cambiato (passo corrente avanzato e data di modifica più recente), che non
  resti `progress.json.tmp` e che non compaiano errori nell'Output. Poi
  chiudere Godot, riaprire il progetto e controllare che il pannello riprenda
  dal secondo passo (non dal primo). Se il file non si aggiorna dal secondo
  passo in poi, è un difetto: annotarlo.
- [ ] **Nessun file toccato.** `git status` e `git status --ignored` nel
  progetto di prova: l'unico file scritto dal plugin è
  `.godot_ai_teacher/progress.json` (più `.gdignore` nella stessa cartella).
  Controllare anche che le fini di riga di quei file non facciano comparire
  modifiche spurie (`core.autocrlf`).
- [ ] **Tasti e finestre.** `Esc` toglie l'evidenziazione senza chiudere le
  finestre di dialogo; `Ctrl+C` sulla soluzione non copia nulla; il pulsante di
  chiusura della barra del titolo di *Create New Node* con la maschera attiva
  funziona e non lascia blocchi.

### Differenze da annotare rispetto a macOS

Per ogni punto sotto scrivere «uguale» o descrivere la differenza (con la
riga dell'Output o il passo in cui si è visto):

- Data, versione di Windows, versione di Godot, scala del monitor:
- `menu.scene` / `menu.project` (atteso: `found` e evidenziabili):
- Test automatici (esito, test falliti):
- Doctor: id con esito diverso dalla tabella del catalogo:
- Posizione del ritaglio e del fumetto (finestre separate, Single Window Mode,
  HiDPI):
- `progress.json` aggiornato a ogni passo, ripresa dopo la chiusura:
- Altre differenze, errori nell'Output:

Dove un resolver del catalogo (`addons/godot_ai_teacher/editor/target_catalog.gd`)
dà un esito diverso su Windows, correggerlo in un lavoro a parte e ripetere
questa sezione.

## Esplorazione

Interruttore *Cos'è questo?* nel pannello *Tutor*. Pannello Output aperto:
dopo ogni prova controllare che non compaiano errori di script. Nulla di
questa sezione è ancora stato verificato a schermo.

Comportamento deciso per i tasti e i pulsanti del mouse, da confermare qui:
con la modalità attiva il click sinistro apre il fumetto, il click destro e
quello centrale sono ignorati (non aprono menu e non chiudono schede), la
rotellina e i gesti del trackpad passano all'editor (si può scorrere), la
tastiera passa all'editor tranne `Esc`, che spegne la modalità.

- [ ] **Controllo del catalogo.** Attivare *Cos'è questo?* e cliccare sul «+»
  del pannello Scene. Atteso: cursore a punto interrogativo, cornice attorno
  al «+», fumetto con la descrizione del catalogo («Il pulsante + del pannello
  Scene, che apre la finestra per aggiungere un nodo.») subito, senza attesa;
  la finestra *Create New Node* **non** si apre e nessun nodo viene creato.
- [ ] **Controllo fuori catalogo.** Cliccare su un controllo che non è nel
  catalogo (per esempio un pulsante della barra degli strumenti della vista
  2D, come *Select Mode*). Atteso: il
  fumetto dice «Sto chiedendo al modello…» e poi mostra la spiegazione di
  Claude; il controllo non viene azionato.
- [ ] **Controllo dentro un pannello del catalogo.** Cliccare sul campo
  *Filter Nodes* del pannello Scene (poi su una riga del pannello FileSystem
  e su un campo dell'Inspector). Atteso: non compare la descrizione del
  pannello intero ma «Sto chiedendo al modello…» e poi una spiegazione del
  controllo cliccato che tiene conto del pannello in cui si trova. Cliccando
  su una zona vuota del pannello Scene compare invece subito la descrizione
  del pannello.
- [ ] **Approfondisci.** Nel fumetto premere *Approfondisci* (sia su un
  controllo del catalogo sia su uno fuori catalogo). Atteso: «Sto chiedendo al
  modello…», poi una spiegazione più ampia con un esempio d'uso; il pulsante
  *Approfondisci* sparisce. *Chiudi* chiude il fumetto e la modalità resta
  attiva.
- [ ] **Esc.** Con un tutorial in corso e un'evidenziazione visibile,
  attivare la modalità: l'evidenziazione del tutorial sparisce. Premere `Esc`.
  Atteso: la modalità si spegne, l'interruttore nel pannello torna spento da
  solo, il cursore torna normale e il tutorial riprende le evidenziazioni del
  passo corrente. Lo stesso spegnendo l'interruttore a mano.
- [ ] **Rete staccata.** Staccare la rete e cliccare su un controllo fuori
  catalogo. Atteso: nel fumetto «Non riesco a contattare il modello. Controlla la
  connessione e riprova.»; l'editor non si blocca e un altro click funziona.
- [ ] **Senza API key o senza consenso.** Con la API key vuota, un click fuori
  catalogo apre *Impostazioni*; con *Cancel* il fumetto dice «Non è stato
  inviato nulla: senza API key il tutor non può chiamare il modello.». Senza
  consenso si apre la finestra del consenso; con *No, non inviare* il fumetto
  dice «Non è stato inviato nulla: senza il tuo consenso il tutor non può
  chiamare il modello.» e non parte nessuna richiesta. I controlli del catalogo
  mostrano la descrizione anche senza chiave e senza consenso.
- [ ] **Risposta vecchia.** Cliccare su un controllo fuori catalogo e, prima
  che arrivi la risposta, cliccare su un altro controllo (o premere
  *Chiudi*). Atteso: la risposta arrivata dopo non sostituisce il fumetto
  nuovo (né riapre quello chiuso).
- [ ] **Pannello Tutor.** Con la modalità attiva i pulsanti e i campi del
  pannello *Tutor* funzionano normalmente (per esempio *Impostazioni*, e
  l'interruttore stesso, che spegne la modalità).
- [ ] **Finestre di dialogo.** Aprire una finestra di dialogo prima di
  attivare la modalità (per esempio *Project Settings*), attivarla e
  cliccare su un controllo dentro la finestra di dialogo. Atteso: il click
  non viene intercettato e il controllo funziona (in questa versione
  l'esplorazione copre solo la finestra principale). Provare sia con finestre
  separate sia in Single Window Mode.
- [ ] **Pulsante destro, centrale e rotellina.** Con la modalità attiva: il
  click destro su un nodo del pannello Scene non apre il menu contestuale; il
  click centrale su una scheda di script non la chiude; la rotellina (e lo
  scorrimento con due dita sul trackpad) scorre il pannello FileSystem e
  l'Inspector. Spenta la modalità, tutto torna come prima. Nessun blocco
  dell'editor in nessun caso.
- [ ] **Barra dei menu di sistema (macOS).** Se Godot usa il menu globale in
  cima allo schermo, con la modalità attiva le voci di quel menu funzionano
  ancora normalmente (non sono coperte). Annotare cosa succede.
- [ ] **Finestre staccate.** Staccare un pannello (per esempio FileSystem) o
  l'editor di script in una finestra a parte. Atteso: con la modalità attiva
  i click in quelle finestre non sono intercettati e funzionano normalmente.
- [ ] **Rotellina su un campo numerico o un menu a tendina.** Con la modalità
  attiva portare il puntatore su un campo numerico dell'Inspector (per
  esempio *Position* di un nodo) e poi su un `OptionButton` e girare la
  rotellina. Annotare se il valore cambia (la rotellina passa all'editor:
  se cambia, è una modifica fatta dalla persona, da annullare con
  `Ctrl+Z`/`Cmd+Z`).
- [ ] **Scorciatoie da tastiera.** Attenzione prima di provare: con la
  modalità attiva il plugin non blocca le scorciatoie (cattura solo `Esc`),
  quindi agiscono come sempre. In una scena di prova, con la modalità
  attiva, premere `Ctrl+S`/`Cmd+S` (atteso: la scena viene salvata). Poi
  selezionare un nodo nel pannello Scene prima di attivare la modalità e
  premere `Delete`: annotare se il nodo viene eliminato (dipende da quale
  controllo ha il focus; annullare con `Ctrl+Z`/`Cmd+Z`).
- [ ] **Pulsanti avanti/indietro del mouse.** Con la modalità attiva premere i
  pulsanti laterali del mouse (se ci sono) sopra l'editor. Atteso: ignorati,
  nessuna azione e nessun blocco.
- [ ] **Plugin disattivato durante una richiesta.** Cliccare su un controllo
  fuori catalogo e, mentre il fumetto dice «Sto chiedendo al modello…»,
  disattivare il plugin da *Project Settings → Plugins*. Atteso: nessun
  errore nell'Output, nessun fumetto né cursore rimasti.
- [ ] **Pannello nascosto e plugin disattivato.** Con la modalità attiva
  passare a un'altra scheda nello stesso riquadro del pannello *Tutor*:
  la modalità si spegne e i click tornano all'editor. Riattivarla e
  disattivare il plugin da *Project Settings → Plugins*: nessun cursore a
  punto interrogativo né fumetto rimasti, i click arrivano all'editor,
  nessun errore nell'Output.

## Cache delle risposte

Pannello Output aperto: nessun errore di script dopo ogni prova.

- [ ] **Stesso controllo due volte.** Con *Cos'è questo?* attivo cliccare un
  controllo fuori catalogo (per esempio il campo *Filter Nodes* del pannello
  Scene) e aspettare la spiegazione; chiudere il fumetto e cliccarlo di nuovo.
  Atteso: la seconda volta la spiegazione compare subito, senza «Sto chiedendo
  al modello…» visibile a lungo.
- [ ] ***Verifica* due volte sullo stesso codice.** In un passo di codice
  premere *Verifica* (passo non superato), poi di nuovo senza toccare lo
  script né la scena. Atteso: la seconda risposta arriva subito ed è identica.
- [ ] ***Svuota la cache*.** *Impostazioni* nel pannello *Tutor*: la riga
  «Risposte salvate in cache: N» ha N maggiore di 0; premere
  *Svuota la cache* (N torna 0 e il pulsante si disattiva). Cliccare di nuovo
  il controllo della prima prova: atteso, si chiama di nuovo il modello.
- [ ] **Il file non è nel progetto.** Dopo le prove sopra, il file
  `godot_ai_teacher_responses.json` esiste in `~/Library/Caches/Godot/` (su
  Windows nella cartella della cache dell'editor, vedi `guide.it.md`) e nella
  cartella del progetto non c'è nessun file nuovo oltre a
  `.godot_ai_teacher/progress.json`.

## Rigenerare con un commento

Pannello Output aperto: nessun errore di script dopo ogni prova.

- [ ] **Icona nel fumetto.** Con *Cos'è questo?* attivo cliccare il pulsante
  *+* del pannello Scene. Atteso: accanto ad *Approfondisci* e *Chiudi* c'è
  un piccolo pulsante a icona (freccia circolare), riconoscibile, con il
  tooltip «Rigenera con un commento»; nessun quadratino o carattere mancante.
- [ ] **Campo usabile nel fumetto.** Premere l'icona: compare il campo «Cosa
  non ti è chiaro? (facoltativo)» con *Rigenera*. Cliccare nel campo e
  scrivere (anche lettere come W, E, Q, che nell'editor sono scorciatoie):
  il testo va nel campo e l'editor non reagisce. `Invio` chiede la nuova
  spiegazione («Sto chiedendo al modello…», poi il testo nuovo).
- [ ] **Esc.** Con il campo aperto e il cursore dentro, `Esc` chiude solo il
  campo: il fumetto resta e la modalità resta attiva. Un secondo `Esc` spegne
  la modalità.
- [ ] **Ricordata.** Dopo una rigenerazione, chiudere il fumetto e cliccare di
  nuovo lo stesso controllo: compare subito il testo rigenerato. *Svuota la
  cache* nelle *Impostazioni* e ricliccare il *+*: torna la descrizione di
  serie.
- [ ] **Fumetto vicino ai bordi e finestre di dialogo.** Rigenerare la
  spiegazione di un controllo in basso a destra: il fumetto con il campo
  aperto resta dentro la finestra. Con una finestra di dialogo aperta (per
  esempio *Project Settings*) la modalità non la copre: annotare che il campo
  del fumetto resta usabile nella finestra principale dopo averla chiusa.
- [ ] **Icona nella scheda.** In un passo di codice: accanto a «Perché» c'è
  la stessa icona. Aprire il campo, scrivere «dammi il codice» e premere
  *Rigenera*. Atteso: cambiano solo «Perché» e «Cosa fare», nessun codice
  compare, il testo rimanda a *Suggerimento* / *Mostra soluzione*;
  riscontro, suggerimento ed evidenziazione restano.
- [ ] **Verifica invariata.** In un passo `action` riformulato, fare l'azione
  indicata: il passo si chiude come prima (stessa verifica). Chiudere e
  riaprire Godot: il passo mostra il testo riformulato.

## Testi da scorrere

Pannello *Tutor* alla larghezza predefinita.

- [ ] **Fumetto leggibile.** *Cos'è questo?* su un controllo fuori catalogo
  (per esempio *Filter Nodes*): titolo in grassetto, una frase, 2-4 punti con
  il pallino e il rientro, «Prova:» in grassetto su una riga a parte. Si
  capisce in pochi secondi; nessuna riga lunghissima. Con *Approfondisci*
  fino a 6 punti, sempre leggibili.
- [ ] **Scheda del passo leggibile.** «Perché» e «Cosa fare» sono titoli ben
  distinti dal testo (più grandi, in grassetto); «Perché» ha al massimo tre
  righe brevi; le azioni hanno il numero in grassetto colorato e un po' di
  spazio tra una e l'altra.
- [ ] **Suggerimento ed esito.** Un suggerimento e un *Verifica* non superato
  cominciano con la parola in grassetto («Suggerimento 1 di 3:», «Non
  ancora:»), poi una frase e al massimo tre punti.
- [ ] **Grassetto vero, niente segni grezzi.** In nessun testo compaiono `**`
  o tag tra parentesi quadre come `[b]`: il grassetto è reso con il font in
  grassetto del tema. Una parentesi quadra scritta da Claude (per esempio in
  un percorso o nel codice della soluzione) si vede com'è.
- [ ] **Soluzione.** *Mostra soluzione*: le spiegazioni («Perché:», «Note:»)
  sono formattate, il codice è in monospazio e non si può selezionare.
- [ ] **Passo salvato con la versione precedente.** Con un
  `.godot_ai_teacher/progress.json` salvato prima di questa versione (una copia
  di prova, non il tutorial in corso), riaprire il progetto: il passo corrente
  si legge come prima, in un unico blocco, senza errori.

## Chiedi al tutor e allegati

Pannello Output aperto. Dopo ogni prova: nell'Output nessun errore di script,
nessuna chiave, nessun dato delle immagini; in `.godot_ai_teacher/` e nella
cartella della cache nessun file nuovo con le immagini.

- [ ] **Barra del pannello.** In alto, nell'ordine: *Cos'è questo?* (libro
  «DOC»), *Chiedi al tutor* (punto di domanda in un cerchio), separatore
  verticale, occhio dell'evidenziazione, separatore verticale, *Impostazioni*.
  Le due prime icone si distinguono a colpo d'occhio; i tooltip sono in
  italiano. Nel pannello non c'è più la sezione «Chiedi al tutor».
- [ ] **Finestra non bloccante.** Clic su *Chiedi al tutor*: si apre la
  finestra «Chiedi al tutor», sopra l'editor. Con la finestra aperta si
  lavora nell'editor (selezionare nodi, scrivere in uno script, premere i
  pulsanti del passo): tutto risponde e la finestra non si chiude né finisce
  dietro l'editor. Un secondo clic sull'icona la porta in primo piano, non ne
  apre un'altra.
- [ ] **Riga di scrittura.** In basso un'unica cornice: sopra il campo, sotto
  l'icona «allega» a sinistra e *Chiedi* a destra, alti uguali e sulla stessa
  linea. Nessun riquadro dentro la cornice. Cliccando nel campo (o sul bordo
  della cornice) la cornice diventa del colore d'accento; cliccando altrove
  torna grigia. Scrivere 6 righe: il campo cresce e i pulsanti restano sotto.
  Tema chiaro e scuro.
- [ ] **Sposta, ridimensiona, riduci.** Spostare la finestra di lato e
  ridimensionarla (anche sotto la dimensione minima: si ferma lì). Una
  conversazione lunga scorre dentro la finestra, mentre campo e allegati
  restano fermi in basso. *Riduci a una barra*: resta una barra con l'icona
  del tutor (la stessa del pannello), «Tutor», il titolo della chat (con «…» se
  lungo) e il pulsante *Espandi* con icona e scritta, ben visibile; durante
  una domanda dice «sta pensando…», all'arrivo della risposta «nuova
  risposta». I comandi delle chat non ci sono. *Espandi*: torna alla
  dimensione di prima con i comandi.
- [ ] **Posizione ricordata.** Spostare, ridimensionare e ridurre la
  finestra, chiudere l'editor e riaprirlo: *Chiedi al tutor* la riapre nello
  stesso punto, della stessa dimensione e ridotta. Con un secondo schermo:
  lasciarla sul secondo schermo, chiudere l'editor, staccare lo schermo,
  riaprire: la finestra si apre centrata sull'editor.
- [ ] **Chiudere non perde nulla.** Scrivere una domanda, aggiungere un
  allegato, chiudere la finestra con la X e riaprirla: domanda e allegato ci
  sono. Fare una domanda e chiudere subito la finestra: quando arriva la
  risposta l'icona *Chiedi al tutor* nel pannello prende il colore d'accento
  (tooltip «c'è una risposta da leggere»); riaprendo la finestra la risposta
  c'è e l'icona torna normale. Lo stesso con la finestra ridotta: l'icona la
  riespande. Con un riferimento evidenziato, chiudere la finestra: la maschera
  resta.
- [ ] **Sempre disponibile.** Senza tutorial, poi con un tutorial in corso e
  mentre il pannello dice «Attendi la risposta…»: il campo «Chiedi al tutor» e
  *Chiedi* rispondono. Una domanda (`cos'è un nodo?`) dà, sotto la domanda, una
  scheda con titolo, frase, punti e «Prova:»; il tutorial non cambia.
- [ ] **Una chat.** Dopo `cos'è un nodo?`, chiedere `e come ne aggiungo uno?`
  senza ripetere il contesto: la risposta continua il discorso (parla di
  nodi). La domanda compare subito nella conversazione con «Il tutor sta
  pensando…» sotto, e il campo si svuota; la vista scorre in fondo a ogni
  risposta. Risalire a una risposta vecchia e cliccare un riferimento non
  evidenziabile: la riga che compare non fa saltare la vista in fondo.
  `Invio` manda, `Maiusc+Invio` va a capo nel campo. Scrivere qualcosa mentre il
  tutor pensa: arrivata la risposta il testo nuovo resta nel campo. Senza rete:
  la domanda sparisce dalla conversazione e torna nel campo (con gli allegati e,
  sotto, quello scritto nel frattempo), con l'errore in rosso.
- [ ] **Cambio di modello a metà chat.** Una domanda con uno screenshot, poi in
  *Impostazioni* un modello senza vista (DeepSeek `deepseek-v4-pro`), poi una
  domanda senza allegati: la risposta arriva (nessun errore 400), lo
  screenshot di prima non viene inviato.
- [ ] **Video durante la registrazione.** Durante il *Video dell'editor*, clic
  sull'icona *Chiedi al tutor* nel pannello: la finestra non compare nei
  fotogrammi e si apre a registrazione finita.
- [ ] **Titolo e chat salvate.** Il titolo della chat nell'intestazione è
  «Nuova chat» finché non arriva la prima risposta, poi il suo titolo. In
  `.godot_ai_teacher/chats/` c'è un file `chat-….json` (più `.gitignore` con `*`
  e `.gdignore`); aprendolo: domande, risposte, titolo e date, nessun dato
  delle immagini (solo il tipo di allegato), nessuna chiave. `git status` nel
  progetto non mostra la cartella.
- [ ] **Nuova, riapri, elimina.** *Nuova chat* (foglio con il più): la conversazione si
  svuota e il titolo torna «Nuova chat». *Chat salvate* (orologio con la freccia): l'elenco ha
  titolo, data e ora, quella aperta spuntata; scegliendo la prima la si
  ritrova tutta e si può continuare. I riferimenti cliccabili delle risposte
  riaperte funzionano. Una domanda riaperta che aveva allegati dice «Allegati:
  1 screenshot dell'editor» al posto delle miniature. *Elimina questa chat*
  (cestino): chiede conferma nominando la chat; *Annulla* non fa nulla,
  *Elimina* toglie il file e apre una chat nuova. Mentre il tutor pensa questi
  pulsanti sono grigi.
- [ ] **All'avvio.** Chiudere e riaprire l'editor: *Chiedi al tutor* mostra
  l'ultima chat.
- [ ] **Compattazione.** In una chat con almeno 2 risposte, *Compatta*: la
  finestra dice «Compatto la conversazione…», poi
  compare la riga «Conversazione compattata fin qui» prima dell'ultima
  domanda; tutti i messaggi restano leggibili. La domanda successiva continua
  il discorso (il riepilogo è arrivato al modello). Con una sola risposta il
  pulsante è grigio. Senza rete, *Compatta*: un avviso dice
  che la compattazione non è riuscita e la chat continua. Una chat molto lunga
  (oltre circa 24.000 caratteri di conversazione) si compatta da sola dopo una
  risposta, lasciando interi gli ultimi 3 scambi.
- [ ] **Grafica della risposta.** Con un tutorial in corso, la scheda della
  risposta e quella del passo si somigliano: stesso sfondo, bordo d'accento a
  sinistra, stessi margini interni, titolo grande, didascalia piccola e
  attenuata («RISPOSTA DEL TUTOR» come «PASSO n DI m»), «Prova:» in un
  riquadro come il suggerimento. **Un solo sfondo per blocco**: «Prova:» è un
  riquadro unico con il bordo d'accento, senza un secondo rettangolo più scuro
  dentro; frase e punti stanno direttamente sulla scheda, senza un fondo
  proprio; lo stesso per spiegazione, verifica e suggerimento della scheda
  del passo. Tema chiaro e scuro: entrambe seguono i colori.
- [ ] **Riferimenti cliccabili.** Domanda `dove aggiungo un nodo?`. Atteso:
  nella risposta alcuni nomi (per esempio il pulsante + o il pannello Scene)
  sono sottolineati nel colore d'accento; il puntatore diventa la mano e il
  tooltip dice «Mostra dov'è». Clic: l'elemento è evidenziato con la stessa
  maschera e lo stesso fumetto dei passi. `Esc` la toglie.
- [ ] **`Esc` da ogni finestra.** Con un passo evidenziato, clic su un
  riferimento e subito `Esc`, senza cliccare altro (il focus è nella chat):
  sparisce solo il riferimento e torna l'evidenziazione del passo. Ripetere con
  del testo scritto e il cursore nel campo (il testo resta); con la chat
  ridotta a barra; dopo un clic nell'editor; con un riferimento dentro *Project
  Settings* (la finestra resta aperta; un altro `Esc` la chiude, o prima
  nasconde il passo se è evidenziato lì); con l'anteprima di un allegato aperta
  (il primo `Esc` toglie il riferimento, il secondo chiude l'anteprima). Senza
  riferimento `Esc` fa quello di sempre (nella finestra dell'elemento nasconde
  l'evidenziazione del passo, chiude dialoghi e barra di ricerca). Ripetere in
  *Single Window Mode*.
- [ ] **Riferimento e passo.** Con un passo che ha un'evidenziazione: clic su
  un riferimento della risposta → l'evidenziazione del passo lascia il posto a
  quella del riferimento, l'interruttore nella barra resta acceso. Clic
  sull'elemento evidenziato → torna l'evidenziazione del passo. Di nuovo un
  riferimento, poi l'interruttore spento → niente evidenziato, la scheda del
  passo dice «Hai nascosto l'evidenziazione.»; interruttore acceso → torna
  quella del passo (non il riferimento).
- [ ] **Riferimento a metà del passo.** Passo con più evidenziazioni: clic
  sulla prima, poi su un riferimento a un altro elemento, poi sull'elemento:
  torna la seconda del passo, non la prima. Riferimento allo stesso elemento
  della corrente del passo, cliccato (anche con doppio clic): il passo va
  avanti di una sola evidenziazione.
- [ ] **Riferimento che sparisce.** Riferimento alla scheda «Input Map» con
  *Project Settings* aperto, poi chiudere la finestra con la X: la maschera
  sparisce, la scheda della risposta dice «L'elemento evidenziato non si vede
  più…», torna l'evidenziazione del passo; riaprendo la finestra la maschera
  del riferimento non ricompare.
- [ ] **Domanda nuova o altra chat.** Con un riferimento evidenziato, fare
  un'altra domanda (o passare a un'altra chat): l'evidenziazione del
  riferimento sparisce e torna quella del passo.
- [ ] **Passo senza evidenziazioni.** Riferimento, poi `Esc`: la scheda del
  passo mostra di nuovo «Evidenziazione non disponibile per questo passo.»,
  non «Hai nascosto l'evidenziazione.».
- [ ] **Nuovo tutorial.** Con un riferimento evidenziato, *Crea tutorial*:
  la maschera sparisce e l'interruttore torna com'era prima del riferimento.
- [ ] **Riferimento senza tutorial.** Senza tutorial, clic su un riferimento:
  l'interruttore si accende; spento, torna grigio.
- [ ] **Riferimento non visibile.** Riferimento alla scheda «Input Map» con
  *Project Settings* chiuso: niente maschera, nella scheda della risposta una
  riga «Adesso questo elemento non si vede…». Su macOS con la barra dei menu
  di sistema, un riferimento a un menu (se il modello lo scrive) dà la riga
  sulla barra dei menu di sistema.
- [ ] **Riferimenti dalla cache.** La stessa prima domanda senza allegati in
  due chat nuove: la seconda risposta arriva subito e i link funzionano come la
  prima.
- [ ] **«Cos'è questo?» acceso.** Clic su un riferimento con *Cos'è questo?*
  attivo: la modalità si spegne e il riferimento è evidenziato.
- [ ] **Link con la finestra aperta.** Con la finestra «Chiedi al tutor»
  aperta sopra l'editor, clic su un riferimento: l'elemento è evidenziato,
  la finestra resta aperta e utilizzabile (si scrive nel campo, si scorre),
  la maschera non la copre e non la scurisce; il clic sull'elemento
  evidenziato nell'editor arriva all'editor (eventualmente dopo un primo clic
  che porta l'editor in primo piano: annotarlo). Con *Cos'è questo?* attivo,
  un clic dentro la finestra del tutor non apre il fumetto: la finestra
  funziona normalmente. Ripetere in *Single Window Mode*.
- [ ] **Autoload.** Al primo caricamento del plugin `project.godot` riceve la
  riga `TutorGameProbe="*res://addons/godot_ai_teacher/runtime/tutor_game_probe.gd"`
  (*Project Settings → Globals → Autoload*). Disattivando il plugin la riga
  sparisce; riattivandolo torna.
- [ ] **Screenshot dell'editor.** Menu con l'immagine → *Screenshot
  dell'editor*. Atteso: la finestra «Chiedi al tutor» sparisce per un istante
  e torna; compare una miniatura nitida della finestra dell'editor (senza il
  menu aperto e **senza la finestra del tutor**, anche quando era sopra
  l'editor), il contatore dice `1/5`, il tooltip della miniatura dice
  «Screenshot dell'editor». Ripetere in *Single Window Mode*.
- [ ] **Video dell'editor.** *Video dell'editor (fino a 5 s)*: la finestra
  «Chiedi al tutor» si nasconde e nella barra del pannello compare il
  pulsante stop (tooltip con i secondi); muovere qualcosa nell'editor. Dopo
  5 s si ferma da solo, la finestra torna con una miniatura «Video dell'editor:
  10 fotogrammi» e nei fotogrammi la finestra non c'è. Ripetere fermandolo
  dopo 1-2 s con lo stop della barra: meno fotogrammi, lo stop sparisce.
- [ ] **Parte dell'editor.** Menu → *Parte dell'editor…*: la chat sparisce e
  l'editor appare fermo sotto un velo scuro, alla stessa grandezza e nella
  stessa posizione (nessun salto), con il puntatore a croce e la scritta
  «Trascina per scegliere…» (che non finisce nell'immagine). Trascinare un
  rettangolo su un pannello: la parte scelta resta chiara; al rilascio torna la
  chat con la miniatura «Parte dell'editor». L'anteprima mostra esattamente
  quella parte, senza spostamenti (schermo Retina e, se c'è, uno normale).
  Ripetere con l'editor a schermo intero, con l'editor sul secondo schermo e in
  *Single Window Mode*.
- [ ] **Annullare il ritaglio.** Di nuovo *Parte dell'editor…*, poi `Esc`; di
  nuovo, poi clic destro (anche a metà del trascinamento): la chat torna,
  nessun allegato, nessun errore. Un clic senza trascinare: non succede nulla
  e si può riprovare. Durante la scelta i clic non arrivano all'editor.
- [ ] **Parte del gioco.** Con il gioco avviato (finestra separata, poi
  incorporata): l'immagine del gioco compare ferma, intera e non ingrandita;
  scegliere una scritta piccola: nell'anteprima è nitida. Con il gioco a schermo
  intero su uno schermo 4K/Retina l'immagine arriva (nessun errore nell'Output
  sulla dimensione dei messaggi). Alla domanda `cosa vedi?` il modello non si
  lamenta che manca il resto dell'immagine. A gioco fermo la voce è grigia.
- [ ] **Catture del gioco con la finestra aperta.** Screenshot e video del
  gioco: la finestra «Chiedi al tutor» resta dov'è.
- [ ] **Gioco non avviato.** Le voci del gioco sono grigie con il tooltip
  «Avvia il gioco dall'editor per catturarlo.».
- [ ] **Screenshot e video del gioco.** Avviare una scena con F5/F6: le voci
  del gioco si attivano. *Screenshot del gioco*: miniatura del gioco.
  *Video del gioco*: muovere il personaggio; miniatura «Video del gioco: N
  fotogrammi». Chiudere il gioco a metà di un video: restano i fotogrammi
  arrivati (se almeno uno). Fermato il gioco, le voci tornano grigie.
- [ ] **Gioco con finestra incorporata** (macOS, *Game* nell'editor) e **in
  finestra separata**: lo screenshot del gioco funziona in entrambi i casi.
- [ ] **Immagine dal disco.** *Immagine dal disco (PNG o JPG)…*: un PNG e un
  JPG vanno; un file di altro tipo dà «Non riesco a leggere questa immagine:
  scegli un file PNG o JPG.».
- [ ] **Limite di 5.** Con 5 allegati il pulsante è grigio con il tooltip
  «Hai già 5 allegati…»; la croce su una miniatura la toglie e lo riattiva.
- [ ] **Anteprima di uno screenshot.** Clic sulla miniatura: si apre una
  finestra con l'immagine grande e nitida, sopra la chat; l'editor e la chat
  restano usabili. Ridimensionarla: l'immagine si adatta e non si ingrandisce
  mai oltre il 100%. `Esc` la chiude (l'allegato resta). Lo stesso con `Tab`
  fino alla miniatura e `Invio`. Con un'immagine piccola dal disco (per
  esempio `icon.svg` esportata a 64 px): resta piccola, al centro.
- [ ] **Anteprima di un video.** I fotogrammi scorrono in ciclo, due al
  secondo, con il contatore `n/10`; *Pausa* li ferma, il cursore sceglie un
  fotogramma (e ferma il video), *Riproduci* riparte.
- [ ] **Anteprima che si chiude.** *Togli l'allegato* nell'anteprima: spariscono
  miniatura e finestra. Con l'anteprima aperta: togliere quell'allegato con la
  croce, oppure premere *Chiedi*, oppure chiudere la chat con la X → si
  chiude. Ripetere apertura e chiusura in *Single Window Mode*.
- [ ] **Invio con allegati** (per ogni fornitore che legge immagini, con un
  modello della tabella della guida): screenshot del gioco con un errore
  visibile e la domanda `cosa vedi?`. Atteso: la risposta parla di ciò che si
  vede; dopo la risposta campo e miniature sono vuoti e la domanda nella
  conversazione mostra la miniatura. Solo allegati, senza testo: risposta a
  «Cosa vedi e cosa devo fare?». Subito dopo, senza allegati, `e adesso?`: la
  risposta tiene conto dell'immagine di prima.
- [ ] **Video al modello.** Un video del gioco di 5 s: la risposta descrive
  un movimento (i fotogrammi sono in ordine di tempo).
- [ ] **Nessuna cache con allegati.** La stessa domanda con lo stesso
  screenshot due volte: due richieste (il numero di risposte in
  *Impostazioni* non cresce). La stessa prima domanda senza allegati in due
  chat nuove: la seconda arriva subito. Una seconda domanda nella stessa chat
  non fa crescere il numero di risposte in *Impostazioni*.
- [ ] **Modello senza vista.** DeepSeek con `deepseek-v4-pro`, Z.ai con
  `glm-5.3`: il pulsante «allega» è grigio e il tooltip nomina il modello.
  Con un modello scritto a mano (per esempio `glm-9`) il pulsante è attivo;
  inviando un'immagine l'errore del fornitore compare in rosso e domanda e
  allegati restano.
- [ ] **Consenso.** Con il consenso non ancora dato, *Chiedi* apre la
  finestra del consenso, che nomina le conversazioni con il tutor e le
  immagini allegate; *No, non inviare* non manda nulla e lo dice sotto il
  campo.
- [ ] **Finestre figlie sopra.** Dalla finestra «Chiedi al tutor» (spostata
  sopra il centro dell'editor): il consenso, *Impostazioni* aperte dal
  cancello (senza API key) e *Immagine dal disco (PNG o JPG)…* si aprono sopra
  la finestra del tutor, non dietro, e si usano senza spostarla. Le stesse
  finestre aperte dal pannello si aprono come prima.
- [ ] **Disattivare il plugin.** Con la finestra aperta, *Project Settings →
  Plugins* → disattivare Godot AI Teacher: la finestra sparisce, nessun errore
  nell'Output; riattivandolo e aprendo *Chiedi al tutor* torna nel punto di
  prima, con l'ultima chat salvata.
- [ ] **Gioco esportato o avviato da terminale** (senza editor): nessun
  messaggio o errore dello script del tutor nell'Output del gioco.

## Verifiche nuove, attesa con Annulla, effort

Pannello Output aperto: nessun errore di script dopo ogni prova. Le prove di
rete (attesa, Annulla, effort) richiedono chiavi vere.

### Verifiche nuove (in una scena reale)

- [ ] **`signal_connected`.** In una scena con un `Area2D` e un `Player` con
  script, un passo che chiede di collegare `body_entered` a `Player`. Prima
  del collegamento *Verifica* dice «Il segnale body_entered di «Area2D» non è
  collegato a «Player».»; dopo il collegamento dal pannello *Node* il passo si
  chiude da solo. Provare anche con un metodo preciso (`method`) sbagliato e
  giusto.
- [ ] **`node_in_group`.** Un passo che chiede di mettere un nodo nel gruppo
  `enemies` (*Node > Groups*): non si chiude prima, si chiude dopo.
- [ ] **`node_child_of`.** Un passo che chiede di spostare un nodo sotto un
  altro: non si chiude se è figlio di un nodo diverso o nipote, si chiude
  quando il genitore diretto è quello giusto.
- [ ] **`property_set`.** Un passo che chiede di scegliere una *Shape* in un
  `CollisionShape2D`: non si chiude con la proprietà vuota, si chiude dopo
  averla scelta; con un tipo atteso (per esempio `CircleShape2D`) non si chiude
  con una `RectangleShape2D`.
- [ ] **Nodo mancante.** Per ognuna delle quattro verifiche, rinominare il
  nodo: *Verifica* dà un messaggio chiaro e non lascia errori nell'Output.
- [ ] **Pre-verifica di un passo di codice.** In un passo `code` che chiede
  `_physics_process` in `Player`: con lo script senza la funzione, *Verifica*
  mostra «Nello script di Player non trovo la funzione _physics_process:
  scrivila e salva lo script, poi premi Verifica.» e **non** compare
  l'attesa del modello. Scrivere la funzione e salvare: *Verifica* chiama il
  modello. Provare anche senza script sul nodo («Non trovo lo script di
  Player…») e con la funzione scritta ma non salvata, per vedere cosa succede.

### Attesa, tempo trascorso e Annulla

- [ ] **Pannello.** *Crea tutorial*: compare «Attendi la risposta… N s» con N
  che sale ogni secondo e *Annulla*. Premere *Annulla*: il pannello torna allo
  stato iniziale con il testo ancora nel campo, nessun errore rosso.
- [ ] **Dettaglio di un passo.** Annullare durante la preparazione di un passo:
  il passo mostra «Richiesta annullata.» (non rosso) con *Riprova*, e nessuna
  richiesta parte da sola. *Riprova* funziona. `progress.json` non cambia.
- [ ] **Altre richieste del passo.** Annullare una revisione del codice, un
  *Suggerimento*, *Mostra soluzione* e *L'ho fatto diversamente*: il passo
  resta com'era, senza messaggi, e i pulsanti tornano attivi.
- [ ] **Chat.** In *Chiedi al tutor* inviare una domanda con un allegato e
  premere *Annulla*: il messaggio non compare nella conversazione, testo e
  allegato tornano nel campo e si possono reinviare. Con *Compatta*, annullare:
  la chat resta com'era.
- [ ] **Secondo tentativo.** Se capita una risposta non valida, accanto al
  tempo compare «· secondo tentativo».
- [ ] **Richieste sovrapposte.** Con il tutorial in attesa, fare una domanda in
  *Chiedi al tutor* e annullare solo quella: il tutorial continua ad aspettare
  e riceve la sua risposta (e viceversa). Ogni vista ha il proprio contatore.
- [ ] **«Cos'è questo?».** Su una spiegazione fuori catalogo il fumetto mostra
  il tempo trascorso ma non *Annulla*.
- [ ] **Cache.** Una risposta già in cache non mostra l'attesa.

### Effort

- [ ] **Anthropic.** Con *Basso*, *Medio* e *Alto* la richiesta parte e la
  risposta arriva (con *Alto* più lenta di *Basso*, di norma).
- [ ] **OpenAI e Gemini.** Con una chiave vera, i tre livelli funzionano con
  `reasoning_effort`: nessun errore HTTP 400. Un modello scritto a mano che lo
  rifiuta funziona comunque, senza messaggi (la richiesta è rifatta senza
  effort).
- [ ] **DeepSeek e Z.ai.** Il menu *Effort* è visibile ma disattivato, con il
  tooltip «Questo fornitore non permette di scegliere l'effort.»; le richieste
  funzionano. Tornando ad Anthropic il menu si riattiva.
- [ ] **Menu in due posti.** Il menu c'è accanto a *Crea tutorial* e accanto a
  *Chiedi*, parte da *Medio* a ogni avvio dell'editor e ricorda l'ultima scelta
  fino alla chiusura dell'editor.
- [ ] **Tutorial ripreso.** Creare un tutorial con *Alto*, chiudere Godot e
  riaprirlo: l'intestazione mostra «Effort: Alto» e le richieste usano *Alto*
  anche se il menu dice *Medio*. Un `progress.json` vecchio senza effort mostra
  «Effort: Medio».
- [ ] **Cache e effort.** La stessa domanda di «Chiedi al tutor» con *Basso* e
  poi con *Alto* chiama il modello due volte; ripetuta con *Basso* arriva
  subito. Le risposte salvate prima dell'aggiornamento non vengono riusate.

## Consumi

- [ ] Crea un tutorial: sotto il percorso compare «Questo tutorial: … token» e il numero
      cresce a ogni passo preparato, suggerimento o revisione del codice.
- [ ] Confronta il totale con la console del fornitore (Anthropic, e se puoi Gemini: il
      suo ragionamento si ricava dal totale e non è mai stato provato con una chiave vera).
- [ ] Premi *Annulla* durante una richiesta: il testo diventa «almeno …».
- [ ] Chiudi e riapri Godot a metà tutorial: il totale riparte da dov'era.
- [ ] *Chiedi al tutor*: «Questa chat: … token» sotto il campo; una chat nuova non lo mostra,
      una chat riaperta mostra il suo.

## Riepilogo, sfida e memoria

- [ ] Con un consenso dato a una versione precedente: alla prima richiesta la finestra del
      consenso ricompare una volta e parla dei concetti di altri progetti.
- [ ] Finisci un tutorial saltando un passo: «Cosa hai imparato» elenca i passi completati,
      «Passi saltati» quello saltato. Nessuna richiesta parte da sola (i token non cambiano).
- [ ] *Proponi una sfida*: dice cosa ottenere, senza istruzioni né codice. *Verifica* senza
      aver fatto nulla dice «Non ancora:»; dopo averla fatta e salvata dice «Fatto:».
- [ ] Rivedi un passo chiuso: riepilogo e sfida spariscono e tornano con *Chiudi il passo*.
- [ ] In un altro progetto crea un tutorial su un tema vicino: la scaletta richiama un
      concetto già visto invece di rispiegarlo.
- [ ] *Impostazioni*: il numero dei concetti è giusto; *Dimentica tutto* lo porta a 0 e
      `godot_ai_teacher_memory.json` non c'è più.

## Pulsanti a icona

- [ ] **Icone riconoscibili.** Barra del pannello (libro «DOC», punto di
  domanda in un cerchio, occhio barrato, chiave inglese; lo stop durante il
  video dell'editor), finestra «Chiedi al tutor» (punto di domanda accanto a
  «Tutor», foglio con il più di
  *Nuova chat*, orologio con la freccia di *Chat salvate*, cestino di *Elimina questa chat*,
  frecce di *Riduci a una barra* / *Espandi la finestra*), scheda del passo (occhio, freccia circolare,
  matita, avanti di un passo), fumetto («i», matita, croce), «Passi» con la
  freccia: ogni icona si vede nitida e nessuna è un quadratino vuoto.
- [ ] **Tooltip.** Passando il mouse su ogni pulsante a icona compare il suo
  nome (per esempio «Salta passo», «Impostazioni»); su *Cos'è questo?* la
  frase «Cos'è questo? Clicca un controllo dell'editor per sapere cos'è.».
- [ ] **Interruttore premuto.** Con *Cos'è questo?* attivo il pulsante appare
  premuto; spento (anche con `Esc`) torna normale.
- [ ] **Tema chiaro e scuro.** In *Editor Settings → Interface → Theme*
  passare da un tema scuro a uno chiaro: le icone restano visibili e con
  contrasto, anche il segno di spunta su *Verifica*.
- [ ] **Disattivati durante l'attesa.** Mentre il pannello dice «Attendi la
  risposta…», i pulsanti a icona del passo appaiono attenuati e non
  rispondono; tornano normali alla risposta.
- [ ] **Bersagli comodi.** Le icone sono abbastanza grandi e distanziate da
  non premere quella accanto per sbaglio.

## Lingua

- [ ] **Automatica.** Con un profilo nuovo e il sistema in italiano il pannello
  è *Tutor*, in italiano; con il sistema in un'altra lingua è *Teacher*, in inglese.
- [ ] **Cambio a pannello aperto.** Con un passo a schermo, la soluzione aperta
  e una domanda scritta a metà in «Chiedi al tutor», passare da *Italiano* a
  *English* in *Impostazioni* e salvare. Atteso: cambiano subito pannello, nome
  della scheda, finestra delle domande, tooltip e voci di *Project → Tools*; il
  tutorial, la conversazione e ciò che si era scritto restano. Tornare indietro.
- [ ] **Scheda al suo posto.** Spostare il pannello in un'altra colonna, cambiare
  lingua: la scheda e la voce in *Editor → Editor Docks* hanno il nome nuovo e il
  pannello non si sposta, nemmeno dopo aver riavviato l'editor.
- [ ] **Pannello staccato o chiuso.** Cambiare lingua con il pannello staccato in una
  finestra: il contenuto cambia lingua e la finestra resta dov'è, con il titolo di
  prima; riagganciandolo la scheda prende il nome nuovo entro un secondo. Lo stesso
  con il pannello chiuso e poi riaperto.
- [ ] **Risposte nella lingua scelta.** In inglese chiedere un tutorial, una
  domanda e «What's this?» su un controllo fuori catalogo: tutto in inglese,
  anche se la domanda è in italiano. Tornando in italiano, lo stesso controllo
  dà una risposta in italiano (non quella inglese dalla cache).
- [ ] **Larghezza.** In inglese e in italiano nessun testo è tagliato nel
  pannello stretto, nelle impostazioni e nella barra ridotta.
