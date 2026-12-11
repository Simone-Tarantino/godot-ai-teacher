# Godot AI Tutor — design

Data: 2026-12-11

## Intento

Un plugin per l'editor di Godot che insegna a usare Godot mentre lo si usa.
Chi impara vuole diventare capace di programmare videogiochi: il tutor guida,
evidenzia e spiega, ma il lavoro (click, nodi, codice) lo fa sempre la persona.
L'ispirazione è Godot Tours di GDQuest, con la differenza che i percorsi non
sono scritti in anticipo: li genera un'AI a partire da una richiesta libera.

## Obiettivi

1. **Esplorazione ("Cos'è questo?")**: si attiva una modalità, si clicca su un
   elemento dell'editor (pulsante, pannello, icona) e compare una spiegazione
   di cosa fa.
2. **Tutorial su richiesta**: si scrive un obiettivo in linguaggio naturale
   (es. "un personaggio che muovo con le frecce") e il tutor genera un percorso
   passo passo. Ogni passo evidenzia sull'editor dove agire e spiega perché.
3. **Avanzamento verificato**: un passo si chiude solo quando il plugin
   constata che è stato fatto davvero (nodo creato, script collegato, ecc.).
4. **Passi di codice in modalità "ci provo io"**: il passo descrive cosa deve
   fare il codice e quali funzioni servono, senza mostrarlo. La persona scrive,
   poi chiede una verifica. Può chiedere suggerimenti via via più espliciti e,
   come ultima risorsa, la soluzione.
5. **Soluzione con contesto di progetto**: quando viene chiesta la soluzione,
   l'AI riceve l'intera cartella del progetto e risponde indicando quali file
   toccare e cosa metterci, anche se sono più di uno.
6. **Adattamento**: il tutorial segue lo stato reale del progetto. Se un nodo
   ha un nome diverso o un passo è stato fatto in altro modo, i passi
   successivi ne tengono conto.

## Non-obiettivi

- Funzionare con programmi diversi da Godot.
- Godot 3, C#, visual scripting.
- Un curriculum fisso o percorsi scritti a mano.
- Account, sincronizzazione, condivisione dei tutorial.
- Insegnare grafica, audio o game design: solo l'uso dell'editor e GDScript.

## Anti-obiettivi

Il progetto è fallito, anche se tecnicamente funziona, se:

- l'AI modifica file, scene o impostazioni del progetto al posto della persona;
- un passo avanza senza che la persona abbia fatto l'azione;
- un'evidenziazione punta all'elemento sbagliato (meglio nessuna evidenziazione
  e una spiegazione a parole);
- la soluzione del codice compare senza che sia stata chiesta esplicitamente.

## Vincoli

- Deve girare su Windows; lo sviluppo avviene su macOS. Un plugin dell'editor
  è multipiattaforma, ma va provato su entrambi.
- Il catalogo dei bersagli dipende dalla struttura interna dell'interfaccia
  dell'editor, che cambia tra versioni minori. Il plugin dichiara una versione
  di Godot 4 supportata (l'ultima stabile al momento della costruzione) e
  avvisa se gira su un'altra.
- L'AI è a consumo: serve una API key di chi usa il plugin. La chiave sta
  nelle impostazioni dell'editor, mai nei file del progetto.
- Il contenuto del progetto (scene, script, impostazioni) viene inviato al
  fornitore dell'AI. Va detto chiaramente al primo avvio.

## Approcci considerati

Dove vive il tutor:

- **Plugin dentro Godot (scelto)**: vede i controlli veri dell'editor, quindi
  evidenzia con precisione e può verificare i passi. Solo Godot.
- **App Windows sovrapposta allo schermo**: nessuna installazione in Godot e
  riusabile altrove, ma deve indovinare le posizioni guardando lo schermo e
  non sa se un passo è stato completato. Scartata per fragilità.

Come il tutorial generato diventa evidenziazioni:

- **A. Passi strutturati con catalogo (scelto)**: l'AI compila una lista di
  passi scegliendo bersagli e verifiche da un catalogo noto al plugin.
  Affidabile; limitata a ciò che è in catalogo, che cresce nel tempo.
- **B. L'AI scrive lo script del tour**: massima libertà, ma codice generato
  eseguito nell'editor sbaglia i riferimenti all'interfaccia e può rompere il
  tour o toccare il progetto. Scartata: contraddice gli anti-obiettivi.
- **C. Costruire sopra Godot Tours di GDQuest**: meno lavoro iniziale, ma è
  pensato per tour fissi e lega a versioni e licenza altrui. Scartata; resta
  una buona fonte di tecniche per l'evidenziazione.

Scelta fatta da chi userà il plugin, su raccomandazione: plugin + approccio A.

## Come funziona

### Parti

1. **Guscio del plugin** (`addons/godot_ai_tutor/`, GDScript). Aggiunge un
   pannello laterale "Tutor" con: campo per la richiesta, scaletta del
   tutorial, passo corrente, pulsanti *Verifica*, *Suggerimento*, *Mostra
   soluzione*, *Salta passo*, interruttore *Cos'è questo?*, impostazioni.
2. **Maschera**. Un livello sopra tutto l'editor che scurisce lo schermo
   lasciando un ritaglio attorno al bersaglio, con un fumetto di spiegazione.
   I click dentro il ritaglio arrivano all'editor; fuori no (con un modo
   sempre visibile per uscire).
3. **Catalogo dei bersagli**. Ogni voce ha un identificatore stabile, una
   descrizione breve in italiano e una funzione che trova il controllo
   corrispondente nell'editor. Alcune voci sono parametriche: "proprietà X
   nell'Inspector", "nodo di nome Y nell'albero della scena", "file Z nel
   FileSystem". Se la funzione non trova il controllo, il passo ripiega su
   testo senza evidenziazione.
4. **Catalogo delle verifiche**. Controlli deterministici sullo stato del
   progetto: esiste un nodo di un certo tipo (con nome o genitore opzionali),
   uno script è collegato a un nodo, un'azione di input è definita, una
   proprietà ha un certo valore, un file esiste, la scena è salvata, il gioco
   è stato avviato. Più una verifica affidata all'AI per i passi di codice.
5. **Fotografia del progetto**. Raccoglie lo stato corrente: albero della
   scena aperta, elenco dei file, contenuto degli script, mappa degli input,
   nodo selezionato. Versione estesa (tutti i file di testo del progetto, con
   un tetto di dimensione) per la richiesta di soluzione.
6. **Client AI**. Chiamate a Claude dall'interno dell'editor. Le risposte
   sono strutturate e validate contro i cataloghi: un bersaglio o una verifica
   inesistenti provocano un nuovo tentativo, poi il ripiego su testo.
7. **Motore del tutorial**. Gestisce la sequenza: richiesta → scaletta →
   per ogni passo: fotografia → dettaglio del passo → evidenziazione → attesa
   della verifica → passo successivo. Salva l'avanzamento per riprendere dopo
   aver chiuso Godot.

### Flusso di un tutorial

1. La persona scrive l'obiettivo. L'AI restituisce una scaletta (titoli dei
   passi e cosa si impara in ciascuno), mostrata nel pannello.
2. Arrivati a un passo, l'AI lo dettaglia usando la fotografia del progetto:
   testo di spiegazione, bersaglio dal catalogo, verifica dal catalogo.
3. La maschera evidenzia il bersaglio. La persona agisce.
4. La verifica gira da sola dopo le azioni rilevanti e su richiesta con
   *Verifica*. Se passa, si va avanti; se no, il fumetto dice cosa manca.
5. *Salta passo* esiste sempre, per non restare bloccati da una verifica
   sbagliata; il passo resta segnato come saltato.

### Cos'è un passo (scelta del progettista)

- Un passo è un **obiettivo con un esito verificabile sul progetto** (es.
  "aggiungi un nodo CharacterBody2D"), non un singolo click.
- Dentro un passo ci sono più **evidenziazioni in sequenza** (apri la
  finestra, cerca il tipo, conferma). Si passa da una all'altra quando il
  plugin rileva l'evento d'interfaccia corrispondente: controllo cliccato,
  finestra aperta, area di lavoro cambiata. Questi eventi guidano solo la
  maschera; il passo si chiude solo con la verifica sul progetto.
- L'AI è tenuta a generare passi con una verifica del catalogo. La pura
  navigazione (cambiare area di lavoro, aprire una finestra) è sempre
  un'evidenziazione dentro un passo, mai un passo a sé.
- Unica eccezione: i passi di sola osservazione ("guarda cosa compare
  nell'Output"), che si chiudono con un *Ho visto* manuale e sono segnati
  come tali.

### "L'ho fatto diversamente" (deciso da chi userà il plugin)

- Ogni passo ha un pulsante *L'ho fatto diversamente*, con un campo di testo
  facoltativo in cui la persona descrive cosa ha fatto e perché.
- L'AI riceve l'obiettivo del passo, la fotografia del progetto e la
  descrizione, e giudica se l'obiettivo è raggiunto.
- Se sì: il passo è chiuso, segnato come "fatto diversamente", e l'AI può
  riscrivere, aggiungere o togliere i passi successivi della scaletta per
  seguire la strada scelta. La scaletta è quindi rivedibile, non fissa; le
  modifiche sono mostrate nel pannello.
- Se no: l'AI spiega cosa manca rispetto all'obiettivo, senza chiudere il
  passo.
- La stessa revisione della scaletta scatta dopo un *Salta passo*, se il
  passo saltato era un prerequisito dei successivi.

### Richieste fuori dal catalogo (scelta del progettista, da confermare)

- Il tutor genera comunque il tutorial per qualsiasi richiesta.
- I passi senza bersaglio in catalogo hanno la spiegazione a parole, senza
  evidenziazione, e restano verificati se una verifica del catalogo si
  applica; altrimenti si chiudono con *L'ho fatto diversamente* o *Ho visto*.
- Quando un passo è solo testuale, il pannello lo dice su quel passo. Il
  conteggio in anticipo non è possibile: i passi sono dettagliati uno alla
  volta, quindi non si sa prima quali avranno un bersaglio.
- La prima tappa è "finita" quando l'esempio del personaggio 2D funziona
  dall'inizio alla fine con tutte le evidenziazioni; le altre richieste
  devono funzionare senza errori, non essere curate.

### Passo di codice

- Il passo mostra: cosa deve fare il codice, in quale script, quali funzioni
  o concetti servono, con un rimando alla documentazione integrata di Godot.
  Nessun codice risolutivo.
- *Verifica*: l'AI legge lo script e risponde se raggiunge lo scopo. Se no,
  indica cosa non va senza dare la soluzione.
- *Suggerimento*: tre livelli progressivi — un indizio concettuale, poi la
  struttura da seguire, poi un frammento parziale.
- *Mostra soluzione*: chiede conferma, poi l'AI riceve la fotografia estesa
  e risponde con l'elenco dei file da toccare e, per ciascuno, cosa mettere e
  perché. Il testo è da ricopiare a mano: nessun pulsante di inserimento.
  Dopo averla scritta, la verifica gira come sempre.

### Esplorazione

- Con *Cos'è questo?* attivo, il click su un elemento dell'editor non esegue
  l'azione ma apre un fumetto.
- Se l'elemento è nel catalogo, compare subito la descrizione già scritta,
  senza chiamare l'AI.
- Se non lo è, il plugin raccoglie ciò che sa (tipo del controllo, tooltip,
  pannello in cui si trova) e chiede all'AI una spiegazione.
- In entrambi i casi un pulsante *Approfondisci* chiede all'AI una
  spiegazione più ampia con un esempio d'uso.

## Scelte del progettista (non decise da chi userà il plugin)

Da confermare o correggere in lettura:

- Godot 4, ultima stabile; plugin in GDScript.
- Claude come AI; modello selezionabile nelle impostazioni.
- Spiegazioni in italiano; nomi dell'interfaccia di Godot in inglese, perché
  documentazione e risorse online usano quelli.
- Un'impostazione "livello" (parto da zero / so già programmare) che l'AI usa
  per calibrare le spiegazioni.
- La scaletta è generata subito, i passi sono dettagliati uno alla volta.
- *Salta passo* sempre disponibile.
- Nessun pulsante per inserire automaticamente la soluzione.
- Prima tappa: far funzionare dall'inizio alla fine l'esempio "personaggio 2D
  che muovo con le frecce". Il catalogo iniziale copre ciò che serve a quello:
  pannello Scene e creazione nodi, albero della scena, Inspector, cambio di
  area di lavoro (2D / Script), salvataggio scena, FileSystem, collegamento
  di uno script, editor degli script, Input Map nelle impostazioni di
  progetto, pulsanti di avvio, pannello Output.

## Lasciato a chi costruisce

- Come individuare i singoli controlli dell'editor per ogni voce del catalogo.
- Come evidenziare elementi dentro finestre di dialogo e popup, che in Godot
  possono essere finestre separate. È il rischio tecnico maggiore: va provato
  per primo con un esperimento rapido.
- Formato esatto dei passi e delle risposte strutturate dell'AI.
- Quali eventi dell'editor fanno ripartire la verifica automatica.
- Tetto di dimensione e filtro dei file nella fotografia estesa.
- Dove salvare l'avanzamento del tutorial.
- Strategia di test: logica pura (validazione, motore) con test automatici;
  un controllo eseguibile nell'editor che elenca quali voci del catalogo
  vengono trovate nella versione di Godot in uso; risposte dell'AI simulate
  per provare il motore senza consumare credito.
