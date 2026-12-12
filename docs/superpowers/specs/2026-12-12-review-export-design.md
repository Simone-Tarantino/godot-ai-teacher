# Godot AI Tutor — Anteprime, ritaglio, Esc, passi precedenti, esportazione

**Perché:** sei osservazioni dell'utente dopo aver usato il pannello e la chat.

## Richieste dell'utente (alla lettera)

1. «Non mi piace che è disallineato il bottone con l'icona con l'input» (riga di scrittura di «Chiedi al tutor»).
2. «Quando allego o uno screen o un video mi piacerebbe poterlo rivedere al volo prima di inviarlo.»
3. «Per gli screenshot vorrei avere un modo per poter selezionare solo una parte di schermo.»
4. «Al click su un elemento linkato vorrei che con "esc" si chiuda l'evidenziazione dell'elemento.»
5. «Vorrei che si potesse tornare indietro nei passi precedenti per rivederli.»
6. «Dei tutorial che uno genera, si possa esportare il singolo passaggio. Da capire se possibile esportare tutto il tutorial come documento.»

Tutto il resto qui sotto è una scelta di progetto, non una richiesta.

## Parte A — Chat, allegati, Esc

**A1. Riga di scrittura.** Un'unica cornice: sopra il campo, senza bordo proprio; sotto, dentro la stessa cornice, una riga con l'icona «allega» a sinistra e *Chiedi* a destra, stessa altezza e stesso centro verticale. La cornice prende il bordo d'accento quando il campo ha il focus. Non devono vedersi riquadri annidati (l'utente li ha già bocciati due volte).

**A2. Anteprima.** Clic sulla miniatura di un allegato non ancora inviato (anche da tastiera) → finestra non bloccante con l'immagine grande, adattata alla finestra e mai ingrandita oltre il 100%. Per un video: i fotogrammi scorrono in ciclo a `FRAME_INTERVAL`, con play/pausa e un cursore. Dalla finestra si può anche togliere l'allegato. `Esc` la chiude. Si mostra ciò che il modello riceverà davvero (i JPEG dell'allegato). Se l'allegato viene tolto o inviato la finestra si chiude. Niente su disco.

**A3. Ritaglio.** Due voci nuove nel menu «allega»: «Parte dell'editor…» e «Parte del gioco…». Si cattura l'immagine intera (stesso percorso degli screenshot di oggi), poi la si mostra ferma con un velo scuro: si trascina un rettangolo, al rilascio quella parte diventa l'allegato. `Esc` o clic destro annulla senza allegare nulla e senza errore. Un rettangolo più piccolo di 8×8 pixel dell'immagine si ignora e si può ritentare. Il ritaglio avviene sull'immagine a piena risoluzione, **prima** della riduzione, con la conversione corretta da coordinate a schermo a pixel (schermi Retina, immagine adattata). Tipo dell'allegato: `editor_shot` / `game_shot`, con una nota per il modello che è solo una parte. La finestra di «Chiedi al tutor» resta nascosta durante la selezione dell'editor e torna sempre, anche se si annulla.

**A4. Esc sui riferimenti.** Oggi `Esc` arriva solo alla finestra che contiene l'elemento evidenziato, mentre dopo il clic il focus è nella finestra della chat. Con un riferimento attivo `Esc` deve chiuderlo da qualunque finestra dell'editor abbia il focus: quella della chat (anche con il cursore nel campo, senza perdere il testo), la principale, quella dell'elemento. Chiude **solo** il riferimento: l'evidenziazione del passo, se c'era, riparte da dove era (cambia il comportamento attuale, che nascondeva anche quella). Senza riferimento attivo `Esc` si comporta come oggi e non viene consumato.

## Parte B — Passi precedenti ed esportazione

**B1. Rivedere i passi.** I passi chiusi dell'elenco «Percorso» sono cliccabili (anche da tastiera), e la scheda ha due frecce *precedente* / *successivo*. Il passo rivisto si apre in sola lettura in una **seconda** scheda, al posto di quella corrente, che resta nascosta ma viva e continua a ricevere aggiornamenti. Si vede chiaramente che è un passo passato, con il suo stato (fatto, fatto diversamente, saltato, visto) e un pulsante «Torna al passo corrente». Nella scheda in sola lettura nessun pulsante che agisca sul motore. Non cambia `current`, né `progress.json`, né chiama il modello. Durante la revisione l'evidenziazione del passo corrente si ferma e al ritorno riprende se stava girando. Se il passo corrente si chiude da solo nel frattempo, la revisione resta aperta e il pannello lo dice. I passi futuri non sono apribili. A tutorial finito i passi restano consultabili. Un passo chiuso senza dettaglio mostra titolo e «Cosa impari».

**B2. Esportazione.** Pulsante sulla scheda (corrente o rivista): esporta quel passo. Pulsante in «Percorso»: esporta tutto il tutorial. Finestra di salvataggio con nome proposto dal titolo; formati **Markdown** (`.md`) e **HTML** (`.html`, un file unico, stampabile in PDF dal browser). Contenuto: titolo, stato, «Cosa impari», «Perché», «Cosa fare» numerato, codice da scrivere (script, scopo, concetti), «Dove guardare». Nel tutorial intero: richiesta iniziale, indice, tutti i passi; quelli non ancora preparati compaiono con titolo e «Cosa impari» e la nota «Passo non ancora preparato». Nessuna chiamata al modello. Le soluzioni non si esportano (non sono salvate, e il tutor non le dà da copiare). Il testo del modello è sempre reso innocuo (escape HTML; in Markdown niente HTML grezzo). Errore di scrittura: lo si dice nel pannello.

## Vincoli

Testi in italiano con accenti corretti; nomi dell'interfaccia di Godot in inglese. Allegati mai su disco, in cache o nei log. `.godot_ai_tutor/` e `project.godot` dell'utente non si toccano. Mai lambda o Callable in `static var`. Test GUT senza rete per ogni punto; README e `docs/manual-test.md` aggiornati.

## Non obiettivi

Catturare finestre fuori dall'editor o dal gioco; annotare le immagini; rieseguire un passo chiuso; PDF o DOCX diretti.
