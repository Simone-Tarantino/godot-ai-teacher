# Godot AI Tutor — Verifiche nuove, attesa con Annulla, effort per richiesta

**Perché:** oggi il plugin chiude da solo solo i passi più semplici, per il resto decide il modello; un'attesa lunga non dà segni di vita e non si può interrompere; ogni richiesta usa lo stesso effort fisso (`"medium"`).

## Richieste dell'utente

1. Più verifiche deterministiche, così che un passo si chiuda senza dipendere dal modello (punto 3 della revisione del 15/12).
2. Durante una richiesta al modello: tempo trascorso e pulsante *Annulla* (punto 4).
3. Poter scegliere l'effort ogni volta: «risposte più veloci ed economiche per le domande semplici, più qualità e approfondimenti sui tutorial difficili».

Strada scelta dall'utente per l'effort: **A** (vedi *Approcci*). Tutto il resto è una scelta di progetto, segnata come tale.

## Obiettivi, non obiettivi, anti-obiettivi

- **Obiettivi:** più passi `action` chiusi senza modello; i passi `code` non spendono una chiamata quando manca palesemente il metodo richiesto; l'attesa è visibile e interrompibile; l'effort è una scelta esplicita, chiara e che costa poco attenzione.
- **Non obiettivi:** streaming delle risposte; effort per singolo passo dentro un tutorial; *Annulla* nel fumetto di «Cos'è questo?»; cambiare il timeout (resta 300 s); verifiche su scene diverse da quella aperta.
- **Anti-obiettivi:** un menu dell'effort su ogni pulsante; una risposta data con effort *Basso* servita dalla cache a chi ha chiesto *Alto*; una richiesta annullata che lascia il pannello in uno stato bloccato o mostra un errore rosso; una verifica nuova che si fida di testo scritto dal modello in modo pericoloso (come oggi `property_equals` accetta solo letterali).

## Approcci (effort)

- **A. Scelta alla creazione del tutorial e a ogni messaggio di «Chiedi al tutor»** — scelta dall'utente. Una decisione per ogni momento in cui la difficoltà si decide davvero; contro: non si alza l'effort per un solo passo a metà tutorial.
- B. Un solo menu sempre visibile nel pannello, valido per tutto finché non si cambia. Scartato: facile dimenticarlo su *Alto* e pagare di più per domande banali.
- C. Un menu su ogni pulsante che chiama il modello. Scartato: troppo rumore nell'interfaccia.

## Parte 1 — Effort

**Livelli.** Tre: *Basso*, *Medio* (predefinito), *Alto* → valori interni `"low"`, `"medium"`, `"high"`.

**Dove si sceglie.**
- Pannello *Tutor*, riga di *Crea tutorial*: un `OptionButton` «Effort» accanto al pulsante. Il valore vale per **tutte** le richieste di quel tutorial (schema, dettaglio dei passi, revisione dello schema, revisione del codice, aiuti, soluzione, «L'ho fatto diversamente», riformulazione) ed è salvato nello stato del tutorial (`TutorialState.effort`, in `progress.json`). Un tutorial ripreso usa il suo valore salvato; un `progress.json` vecchio senza `effort` vale `"medium"`. Mentre un tutorial è in corso, l'intestazione del tutorial mostra «Effort: Alto» (sola lettura).
- Finestra *Chiedi al tutor*: lo stesso menu accanto a *Chiedi*; vale per il messaggio che si invia. La compattazione della chat (automatica o manuale) usa sempre `"low"`.
- «Cos'è questo?»: nessun menu. La spiegazione breve usa `"low"`, *Approfondisci* `"high"`; la rigenerazione con un commento usa il livello della spiegazione che rigenera.

**Valore iniziale dei menu** *(scelta di progetto)*: entrambi partono da *Medio* all'avvio dell'editor e ricordano l'ultima scelta solo per la sessione dell'editor (non salvata). Motivo: evita di trovarsi su *Alto* giorni dopo senza accorgersene, senza costringere a riscegliere a ogni messaggio di una conversazione impegnativa.

**Fornitori** *(scelta di progetto)*. `TutorProviders.TABLE` guadagna `"effort"`: il nome del parametro, o `""` se il fornitore non lo supporta.
- Anthropic: `output_config.effort` (come oggi, ma con il valore scelto).
- OpenAI: `reasoning_effort` nel corpo di `/chat/completions`.
- Gemini (endpoint compatibile OpenAI): `reasoning_effort`.
- DeepSeek, Z.ai: nessun parametro; il menu resta visibile ma disattivato, con tooltip «Questo fornitore non permette di scegliere l'effort.», e la richiesta parte senza parametro. Il valore scelto viene comunque salvato nel tutorial (se poi si cambia fornitore, vale).
- Modello scritto a mano che rifiuta il parametro (*scelta di progetto*): se un fornitore con effort risponde HTTP 400 e la richiesta conteneva il parametro dell'effort, il client la rifà una volta senza, in silenzio (senza la scritta «secondo tentativo»). Niente elenco di modelli.
- Il builder verifica nella documentazione dei fornitori il nome esatto e i valori accettati di `reasoning_effort` per i modelli suggeriti; se un modello non lo accetta, il fornitore va trattato come «non supportato».

**Cache.** L'effort entra nella chiave: `cache_key(system, user, schema, effort)`; `CACHE_VERSION` passa a 2 (le risposte già salvate non vengono più trovate: accettato). `key_for` e `remember` (usati dalla rigenerazione delle spiegazioni) ricevono anche l'effort, così una rigenerazione sostituisce la risposta del livello giusto. Le chiavi di `explanation_override` non cambiano.

**Plumbing.** `ClaudeClient.ask(..., effort := "medium")` → `build_request` e `OpenAICompat.build_request` ricevono l'effort. `TutorAI`: ogni metodo pubblico ha un parametro `effort := "medium"` passato fino a `_ask`; il secondo tentativo automatico usa lo stesso effort. `TutorialEngine` passa `state.effort`; `TutorQuestion.send(text, attachments, effort)`; `ExploreMode` passa `"low"`/`"high"`.

## Parte 2 — Attesa e Annulla

**Cosa si vede** — nel pannello *Tutor* e nella finestra *Chiedi al tutor*, al posto della scritta fissa di oggi:

```
Attendi la risposta… 23 s                [Annulla]
Attendi la risposta… 61 s · secondo tentativo   [Annulla]
```

- Il contatore parte all'inizio della richiesta e si aggiorna ogni secondo (un `Timer` dell'interfaccia, non del client). Una risposta dalla cache non mostra nulla di nuovo (arriva al frame dopo).
- «· secondo tentativo» compare quando `TutorAI` rifà la richiesta perché la prima risposta non era valida (o `ClaudeClient` la rifà in modalità `json_object`). Serve un segnale o una callback da client/`TutorAI` verso chi mostra l'attesa (*dettaglio lasciato al builder*).
- Durante la compattazione della chat la scritta resta quella di oggi («compatto…») con lo stesso contatore e *Annulla*.
- Il fumetto di «Cos'è questo?» mostra il contatore ma non *Annulla* (chiudere il fumetto basta già).

**Annulla.**
- `ClaudeClient.cancel()` interrompe le richieste HTTP in corso (`HTTPRequest.cancel_request()`) e fa restituire a `ask` `{"ok": false, "cancelled": true, "error": ERR_CANCELLED}` con `ERR_CANCELLED := "Richiesta annullata."`. Il seam `transport` dei test deve poter simulare l'annullamento.
- Un risultato annullato non viene messo in cache, non provoca il secondo tentativo di `TutorAI` e non viene trattato come errore rosso.
- Il client è condiviso e le richieste si sovrappongono davvero: motore, chat (`TutorQuestion`) ed esplorazione hanno ciascuno il proprio `busy`, quindi si può chiedere in chat mentre il tutorial aspetta. *Annulla* deve interrompere **solo** la richiesta di chi lo preme, e ogni vista ha il proprio contatore. Quindi `ask` restituisce o accetta un identificativo/oggetto di richiesta e `cancel` lo riceve (*forma lasciata al builder*).
- **Tutorial:** dopo l'annullamento il motore esce da `busy` e **la catena si ferma**: nessuna richiesta successiva parte da sola (*scelta di progetto*: chi preme *Annulla* vuole smettere di aspettare). Se era la creazione dello schema, il pannello torna allo stato iniziale con il testo della richiesta ancora nel campo. Se era il dettaglio di un passo, il passo mostra il messaggio neutro «Richiesta annullata.» con *Riprova* (lo stesso percorso di errore di oggi, ma con stile non rosso). Se era revisione del codice, aiuto, soluzione, «L'ho fatto diversamente» o riformulazione, il passo resta com'era, senza messaggi. `progress.json` non cambia per effetto di un annullamento. La creazione finisce quando lo schema è salvato: un annullamento durante il dettaglio del primo passo segue la regola del dettaglio (il tutorial resta, *Riprova* sul primo passo) e non annulla salvataggi già fatti. Se l'annullamento arriva durante la revisione dello schema dopo la chiusura di un passo, il passo resta chiuso, lo schema resta quello vecchio e il passo successivo mostra «Richiesta annullata.» con *Riprova*, senza chiedere il dettaglio da solo (*scelta di progetto*).
- **Chat:** il messaggio non viene aggiunto alla conversazione; testo e allegati tornano nel campo di scrittura, pronti per essere reinviati. Un annullamento della compattazione lascia la chat com'era.
- README: dire che il fornitore può addebitare comunque una richiesta annullata.

## Parte 3 — Verifiche nuove

Tutte sulla scena aperta, come le esistenti. Nomi dei nodi cercati come in `read_property` (la radice o `find_child(name, true, true)`). Ogni tipo nuovo va in `TutorIds.CHECKS` (campi obbligatori), `TutorPrompts.CHECK_NOTES` (descrizione per il modello), validazione in `StepSchema`, `TutorChecks.run`, e test.

| Tipo | Campi obbligatori | Facoltativi | Passa se |
|---|---|---|---|
| `signal_connected` | `node_name`, `signal`, `target_name` | `method` | il nodo `node_name` ha una connessione salvata nella scena dal segnale `signal` al nodo `target_name` (e al metodo `method`, se dato) |
| `node_in_group` | `node_name`, `group` | — | il nodo appartiene al gruppo, come salvato nella scena |
| `node_child_of` | `node_name`, `parent_name` | — | il genitore **diretto** del nodo si chiama `parent_name` |
| `property_set` | `node_name`, `property` | `value_type` | la proprietà esiste e non è `null`; con `value_type`, se è un oggetto deve essere di quella classe o di una sua sottoclasse (`is_class`), altrimenti `type_string(typeof(v))` deve essere uguale |

Messaggi di fallimento in italiano, concreti come gli esistenti (per esempio «Il segnale body_entered di Area2D non è collegato a Player.»). Un nodo non trovato dà il messaggio che dà oggi `property_equals` in quel caso.

**Dati nel riassunto della scena.** `ProjectSnapshot.node_to_dict` aggiunge per ogni nodo:
- `"groups"`: i gruppi salvati con la scena (`get_groups()` senza quelli interni che iniziano con `_`); omesso se vuoto;
- `"connections"`: `[{"signal", "target", "method"}]` per le connessioni in uscita con flag `CONNECT_PERSIST` il cui bersaglio è un nodo della scena (`target` = nome del nodo); omesso se vuoto.
Questi campi vanno anche al modello nel riassunto leggero: servono a capire lo stato della scena. Omettere i vuoti tiene contenuto l'aumento.

**Pre-verifica dei passi `code`.** `ai_code` guadagna due campi facoltativi, `node_name` e `method`. Se ci sono, quando la persona preme *Verifica* il motore controlla prima, senza modello, che lo script allegato a `node_name` definisca `func method(` (anche `static func`, righe commentate escluse; si legge il `source_code` dello `Script` in memoria). Se il nodo non esiste, non ha uno script o ha uno script incorporato nella scena senza testo leggibile, vale lo stesso esito con il messaggio adatto («non trovo lo script di Player»). Se manca: il passo non si chiude, messaggio «Nello script di Player non trovo la funzione _physics_process: scrivila e salva lo script, poi premi Verifica.», nessuna chiamata al modello. Se c'è (o i campi mancano): revisione del modello come oggi. I due campi devono essere entrambi presenti o entrambi assenti (validazione). *Scelta di progetto*: niente tipo `script_has_method` a sé, perché i passi `action` non scrivono codice e quelli `code` hanno già una verifica; la pre-verifica dà lo stesso beneficio senza un tipo in più. Il builder verifica se `source_code` riflette il testo non salvato dell'editor; il messaggio chiede comunque di salvare.

**Prompt.** Le note di `CHECK_NOTES` per i tipi nuovi dicono quando preferirli a `ai_code` o `manual_seen` e che `node_name`/`target_name`/`parent_name` sono nomi esatti di nodi. La nota di `ai_code` spiega i due campi facoltativi e quando usarli (quando il passo chiede di scrivere una funzione con un nome preciso).

## Vincoli

Testi in italiano con accenti corretti, nomi dell'interfaccia di Godot in inglese. API key mai in log. `project.godot` dell'utente e `.godot_ai_tutor/` toccati solo come oggi. Mai lambda o Callable in `static var`. Test GUT senza rete per ogni punto (corpo della richiesta con l'effort per ogni fornitore, chiave di cache, annullamento in ogni percorso del motore e della chat, ogni verifica nuova incluso il nodo mancante, snapshot con gruppi e connessioni, validazione dello schema). README (sezioni *Come funziona un tutorial*, *Chiedi al tutor*, *Cache delle risposte*, *Fornitori*) e `docs/manual-test.md` aggiornati.

## Lasciato al builder

Forma esatta dell'identificativo di richiesta per `cancel`; come il «secondo tentativo» arriva all'interfaccia; disposizione precisa dei controlli nella riga di *Crea tutorial* e di *Chiedi* (seguendo `TutorStyle`); ordine di implementazione delle tre parti.
