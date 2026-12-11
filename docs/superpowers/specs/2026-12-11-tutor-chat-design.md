# Godot AI Tutor — «Chiedi al tutor» come chat

**Perché:** oggi «Chiedi al tutor» è domanda singola → risposta singola. L'utente vuole «una vera e propria chat temporanea, in cui puoi rispondere e avere risposte», con «un meccanismo di compact e di salvataggio delle chat in locale».

## Decisioni dell'utente

- Conversazione a più turni nella finestra «Chiedi al tutor» (non bloccante, già esistente).
- Compattazione della conversazione quando diventa lunga.
- Chat salvate in locale.
- Nella scheda della risposta non piacciono i riquadri annidati di «Prova:» (un riquadro dentro l'altro): un solo livello.
- La finestra ridotta (compatta) deve far capire, anche da ridotta, di che cosa si tratta e in che stato è.

## Progetto (scelte mie)

1. **Conversazione:** la finestra mostra i messaggi in ordine, i più recenti in basso: quelli dell'utente (testo + miniature degli allegati) e quelli del tutor (stessa scheda strutturata di oggi: titolo, riassunto, punti, «Prova», riferimenti cliccabili). Campo di scrittura e allegati in basso, sempre visibili; all'arrivo di un messaggio la vista scorre in fondo. Invio con Invio, a capo con Maiusc+Invio. I riferimenti cliccabili funzionano in ogni messaggio del tutor, anche in quelli ricaricati da disco.
2. **Richiesta al modello:** ogni turno invia la cronologia (messaggi utente/tutor alternati) più il nuovo messaggio. La fotografia del progetto e il passo corrente accompagnano **solo l'ultimo messaggio** (sono lo stato di adesso), non quelli vecchi. Le risposte passate del tutor entrano in cronologia come testo. Stesso formato per Anthropic e per i fornitori compatibili OpenAI (ruoli user/assistant). Le regole del tutor (non fare il lavoro al posto dell'utente, formato della risposta) restano quelle di oggi.
3. **Allegati in cronologia:** le immagini restano nella richiesta finché il loro turno non è compattato o la chat non è ricaricata da disco; tetto di 20 immagini per richiesta, togliendo prima le più vecchie. Un turno senza più immagini porta una nota testuale («[allegati non più disponibili: 1 screenshot dell'editor]»).
4. **Compattazione:** automatica quando la cronologia inviata supera una soglia (stima sui caratteri; valore prudente e configurabile in una costante) e manuale con un pulsante a icona «Compatta». Una chiamata al modello riassume i turni vecchi in un riepilogo; gli ultimi turni restano integrali. Da lì in poi si inviano riepilogo + turni recenti. A schermo la conversazione resta tutta leggibile, con una riga divisoria «Conversazione compattata fin qui». Se la compattazione fallisce la chat continua con la cronologia intera e il pannello lo dice.
5. **Salvataggio:** ogni chat è un file JSON in `.godot_ai_tutor/chats/` nel progetto (accanto al tutorial in corso), scritto a ogni messaggio. La cartella contiene un `.gitignore` che esclude tutto, così le chat non finiscono per sbaglio in un repository. Si salvano testi, risposte, riepilogo di compattazione, titolo e date; **mai le immagini** (solo la loro descrizione) e mai la API key. Massimo 50 chat: oltre, si elimina la più vecchia. File illeggibile o di versione sconosciuta: ignorato senza errori.
6. **Gestione delle chat:** nell'intestazione della finestra: «Nuova chat» (icona), elenco delle chat salvate (titolo preso dalla prima risposta, data) da cui riaprirne una e continuarla, ed eliminazione di una chat (con conferma). All'apertura dell'editor si ritrova l'ultima chat.
7. **Cache:** solo il primo messaggio di una chat, senza allegati, passa dalla cache come oggi; i turni successivi no.
8. **Finestra ridotta:** la barra compatta mostra un'icona riconoscibile, la scritta «Tutor», il titolo della chat corrente (troncato) e lo stato («sta pensando…», «nuova risposta»), con il pulsante per riespandere ben visibile.
9. **Riquadri:** nella scheda della risposta un solo livello di sfondo per blocco: «Prova:» è un riquadro unico con il bordo d'accento, senza un secondo riquadro dentro; lo stesso controllo va fatto sul corpo della risposta e, per coerenza, sul suggerimento della scheda del passo.
10. **Consenso e chiave:** ogni turno passa dal cancello di `TutorFlow` come oggi. Il testo del consenso dice che le conversazioni vengono inviate al fornitore.
11. **Test (GUT, senza rete):** costruzione della cronologia per i due adattatori, fotografia solo nell'ultimo messaggio, tetto delle immagini, compattazione (soglia, riepilogo, fallimento), salvataggio/ricarica/limite di 50/file corrotto/niente immagini su disco, elenco e cambio chat, link nei messaggi ricaricati, barra compatta, riquadro unico.
12. **Documentazione:** README e `docs/manual-test.md`.

## Non obiettivi

- Risposte in streaming; ricerca nelle chat; sincronizzazione tra progetti; modifica di messaggi già inviati.
