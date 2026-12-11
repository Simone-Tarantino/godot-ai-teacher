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
