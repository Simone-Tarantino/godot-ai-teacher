# Godot AI Tutor — allegati alle domande (screenshot e brevi video)

**Perché:** l'utente vuole poter mostrare all'AI quello che vede (l'editor o il gioco in esecuzione) invece di descriverlo a parole, e ricevere una spiegazione o una risposta.

## Approcci considerati (cattura del gioco)

- **A (scelto dall'utente):** uno script di supporto dentro il gioco (autoload aggiunto dal plugin) che manda fotogrammi al pannello attraverso il canale del debugger. Funziona con ogni fornitore che legge immagini, nessun permesso di macOS.
- **B:** l'utente registra con macOS e allega il file. Godot non decodifica `.mov`/`.mp4`: funzionerebbe solo con Gemini o con ffmpeg installato.

## Decisioni dell'utente

- Fino a **5 allegati** per domanda.
- Screenshot e brevi video, sia dell'editor sia del gioco in esecuzione.
- Cattura del gioco con l'approccio A (accettata la riga di autoload in `project.godot`).

## Progetto (scelte mie)

1. **Dove:** una nuova domanda libera **"Chiedi al tutor"** nel pannello Tutor (oggi non esiste: il pannello ha solo la richiesta di un nuovo tutorial e i commenti sul passo). Un campo di testo con pulsante di invio, sempre disponibile (con o senza tutorial in corso), distinto visivamente dal campo "Crea tutorial". La richiesta porta la domanda, la fotografia del progetto e, se c'è, il passo corrente; passa dal cancello chiave+consenso di `TutorFlow` come le altre chiamate. La risposta appare nel pannello, sotto il campo, in una scheda propria con lo stesso formato strutturato delle spiegazioni di "Cos'è questo?" (titolo, riassunto, punti, cosa provare) reso con `TutorText`, e resta visibile finché l'utente non la chiude o fa un'altra domanda. La risposta non cambia lo stato del tutorial e non fa mai il lavoro al posto dell'utente (stesse regole del prompt di sistema). Senza allegati la domanda passa dalla cache come le altre chiamate; allegati senza testo sono ammessi (domanda implicita: "cosa vedi e cosa devo fare?").
2. **Tipi di allegato:**
   - screenshot dell'editor (finestra principale dell'editor);
   - video dell'editor: fino a 5 s, 2 fotogrammi al secondo (max 10 fotogrammi), interrompibile prima;
   - screenshot del gioco e video del gioco (stessi limiti), disponibili solo mentre il gioco gira dall'editor;
   - immagine dal disco (PNG/JPG).
   Un video conta come **un** allegato.
3. **Dimensioni:** ogni immagine è ridotta prima dell'invio: lato lungo max 1568 px per gli screenshot e le immagini dal disco, max 1024 px per i fotogrammi dei video; codifica JPEG. Gli allegati vivono solo in memoria: mai scritti su disco, mai in `progress.json`, mai in cache; svuotati dopo l'invio.
4. **Interfaccia:** un pulsante a icona "allega" accanto al campo della domanda apre un menu con le cinque voci; le voci del gioco sono disattivate se il gioco non gira. Sotto il campo: miniature degli allegati con una X per toglierli e il contatore `n/5`; raggiunto 5 il pulsante si disattiva. Durante una registrazione: indicatore con i secondi e pulsante per fermarla. Preferire icone del tema dell'editor (verificare che esistano in 4.5.1) con tooltip in italiano.
5. **Cattura dell'editor:** immagine della viewport della finestra principale dell'editor. Se l'immagine non è disponibile (es. esecuzione headless) l'allegato non viene creato e il pannello lo dice.
6. **Cattura del gioco:** autoload `TutorGameProbe` (script in `addons/godot_ai_tutor/runtime/`), aggiunto dal plugin se manca (anche su un plugin già attivo, non solo all'attivazione) e tolto alla disattivazione. Lo script non fa nulla se il debugger non è attivo (gioco esportato o avviato fuori dall'editor). Editor e gioco si parlano con un `EditorDebuggerPlugin` e `EngineDebugger` (cattura messaggi con prefisso proprio). I fotogrammi sono ridotti e codificati nel gioco prima dell'invio. Se il gioco si chiude durante una registrazione, si tengono i fotogrammi arrivati (se almeno uno).
7. **Invio al modello:** immagini prima del testo della domanda, nell'ordine degli allegati; il testo dice al modello cosa sono (screenshot dell'editor / del gioco, o fotogrammi di un video a 0,5 s di distanza, in ordine di tempo). Formato nativo per Anthropic (blocchi `image` base64) e `image_url` con data URL per i fornitori compatibili OpenAI.
8. **Fornitori senza vista:** la tabella dei fornitori dice se il fornitore/modello legge immagini (da **verificare sulla documentazione ufficiale**; se dipende dal modello, regola per modello). Se no, il pulsante "allega" è disattivato con un tooltip che lo spiega. Con un modello scritto a mano non riconosciuto il pulsante resta attivo e l'eventuale errore del fornitore viene mostrato.
9. **Cache:** una domanda con allegati non legge né scrive la cache.
10. **Consenso:** il testo dell'avviso e della casella dice che possono essere inviate anche immagini dello schermo e del gioco quando l'utente le allega. Non serve richiedere di nuovo il consenso già dato: ogni allegato è un gesto esplicito.
11. **Test (GUT, senza rete):** limite di 5 e conteggio dei video, riduzione delle dimensioni, costruzione delle richieste con immagini per entrambi gli adattatori, niente cache con allegati, pulsante disattivato senza vista, gestione dei messaggi del gioco con un finto canale, autoload aggiunto/tolto. Le catture reali (schermo e gioco) vanno nelle caselle di `docs/manual-test.md`.
12. **Documentazione:** README e `docs/manual-test.md` aggiornati.

## Non obiettivi

- Video veri inviati come file; audio; allegati nelle altre richieste (suggerimento, verifica, esplora); cattura di altre finestre del sistema.
