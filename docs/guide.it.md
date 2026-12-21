# Godot AI Teacher: la guida completa

[English](guide.md) · **Italiano** · [Torna al README](../README.it.md)

Tutti i dettagli del plugin. Per installarlo e cominciare basta il
[README](../README.it.md). La guida usa i nomi italiani dei pulsanti.

## Cosa non fa

Il lavoro lo fai sempre tu. Il plugin:

- non crea né modifica scene o script, e delle impostazioni del progetto tocca
  solo la riga del suo autoload (vedi sotto);
- non ha pulsanti che inseriscono il codice al posto tuo;
- non chiude un passo se non lo hai fatto davvero (a meno che tu scelga
  *Salta passo*, *Ho visto* o *L'ho fatto diversamente*);
- non mostra la soluzione di un passo di codice se non la chiedi.

Nel progetto scrive solo tre cose:

- l'avanzamento del tutorial, in `.godot_ai_teacher/progress.json` (insieme a un
  file `.gdignore` nella stessa cartella), cancellato quando il tutorial finisce;
- le chat di [Chiedi al tutor](#chiedi-al-tutor-domande-e-allegati), una per
  file JSON in `.godot_ai_teacher/chats/` (al massimo 50; mai immagini né API
  key). La cartella contiene un `.gitignore` che esclude tutto e un
  `.gdignore`, così le chat non finiscono nel repository né nel FileSystem di
  Godot;
- una riga di autoload in `project.godot`, `TutorGameProbe`, aggiunta quando
  l'editor carica il plugin (se manca) e tolta quando disattivi il plugin. Serve
  a catturare il gioco per gli allegati di
  [Chiedi al tutor](#chiedi-al-tutor-domande-e-allegati). Lo script non fa
  nulla in un gioco esportato o avviato fuori dall'editor. Come ogni autoload,
  nel gioco diventa il primo figlio di `/root` (prima della scena principale):
  tienine conto se il tuo codice conta o scorre i figli di `/root`. Se il nome
  `TutorGameProbe` è già usato da un tuo autoload, il plugin non lo tocca e la
  cattura del gioco non è disponibile (il menu lo dice). Per togliere il plugin
  **disattivalo prima** in *Project Settings → Plugins* e solo dopo cancella la
  cartella `addons/godot_ai_teacher`: altrimenti in `project.godot` resta un
  autoload che punta a un file che non c'è più e il gioco dà errore all'avvio.

I documenti di [Esportare un passo o il tutorial](#esportare-un-passo-o-il-tutorial)
si scrivono solo quando lo chiedi e dove scegli tu.

Fuori dal progetto tiene una cache delle risposte del modello (vedi
[Cache delle risposte](#cache-delle-risposte)) e i concetti che hai imparato (vedi
[Cosa ricorda il tutor](#cosa-ricorda-il-tutor)).

## Requisiti

- Godot 4.5, 4.6, 4.7 o 4.8 (provato su macOS con 4.5.1, 4.6.3, 4.7.2 e 4.8).
- Editor in inglese (*Editor → Editor Settings → Interface → Editor → Editor
  Language*). I tutorial usano i nomi inglesi dell'interfaccia, e il plugin
  cerca i controlli da evidenziare in base a quell'interfaccia. Con un'altra
  lingua il pannello mostra un avviso e qualche evidenziazione può mancare.
- Una API key di uno dei fornitori supportati (Anthropic, il predefinito,
  oppure OpenAI, DeepSeek, Google Gemini, Z.ai). L'uso è a consumo: le
  richieste sono a tuo carico.

## Installazione

1. Copia la cartella `addons/godot_ai_teacher/` dentro la cartella `addons/` del
   tuo progetto.
2. In Godot apri *Project → Project Settings → Plugins* e abilita *Godot AI
   Teacher*.
3. Compare il pannello *Tutor* (*Teacher* in inglese), nella colonna di destra
   dell'editor (slot in basso).

Con un'altra versione di Godot il pannello avvisa: «Plugin provato con Godot dalla
4.5 alla 4.8: con questa versione alcune evidenziazioni potrebbero mancare.» Godot
cambia la struttura interna dell'editor tra una versione e l'altra, e le
evidenziazioni dipendono da quella.

## Dove mettere la API key

Nel pannello *Tutor* premi *Impostazioni*. Nella finestra:

- *Lingua*: vedi [Lingua](#lingua);
- *Fornitore*: Anthropic (Claude, predefinito), OpenAI, DeepSeek, Google
  (Gemini) o Z.ai (GLM). Cambiandolo, i campi qui sotto mostrano i valori di
  quel fornitore: ognuno ha la sua chiave, il suo modello e il suo consenso.
  Le modifiche fatte a un fornitore restano in memoria mentre ne guardi un
  altro e vengono salvate tutte insieme con *Salva*. Il tutor usa il fornitore
  scelto al momento del salvataggio.
- *API key*: incolla la chiave del fornitore scelto;
- *Modello*: un campo libero, più il menu *Suggeriti* che lo riempie con i
  modelli consigliati per quel fornitore (vedi [Fornitori](#fornitori)). Per
  Anthropic: `claude-opus-5-5` (predefinito), `claude-sonnet-5-5` oppure
  `claude-haiku-5-5`. Lasciato vuoto vale il primo suggerito;
- *Livello*: *Parto da zero* (predefinito) oppure *So già programmare*. Serve a
  calibrare le spiegazioni.
- *Consento l'invio del progetto, delle conversazioni con il tutor, dei concetti
  imparati anche in altri progetti e delle immagini dello schermo e del gioco che
  allego, ad Anthropic* (o *a OpenAI*, *a DeepSeek*, *a Google*, *a Z.ai*): mostra se hai dato il consenso a quel fornitore (vedi
  sotto) e permette di revocarlo togliendo la spunta.

**La API key è salvata in chiaro**, non cifrata, nel file delle impostazioni
dell'editor sul tuo computer, `editor_settings-4.x.tres`, dove `4.x` è la tua versione di Godot (su macOS in
`~/Library/Application Support/Godot/`, su Linux di solito in `~/.config/godot/`, su
Windows in `%APPDATA%\Godot\`). Chi può leggere quel file può leggere la chiave: non
condividerlo, non allegarlo a una segnalazione e non sincronizzarlo (cartelle cloud,
repository di dotfile).

In quel file i nomi sono, per Anthropic, `godot_ai_teacher/api_key`, per gli altri
`godot_ai_teacher/<fornitore>/api_key` (`openai`, `deepseek`, `gemini`, `zai`);
il fornitore attivo è `godot_ai_teacher/provider`. Chiave e consenso valgono per
l'installazione dell'editor, non per il singolo progetto: valgono in ogni
progetto in cui abiliti il plugin con lo stesso editor. La chiave non viene mai scritta
nei file del progetto, quindi non finisce nel tuo repository. Non scrivere la chiave in script o in
file del progetto.

Se usi git nel tuo progetto, aggiungi `.godot_ai_teacher/` al `.gitignore`: è
l'avanzamento del tutorial, non va nel repository (le chat in
`.godot_ai_teacher/chats/` sono già escluse dal `.gitignore` che il plugin mette
nella loro cartella).

## Lingua

Il plugin parla inglese e italiano. In *Impostazioni*, la prima voce, *Lingua*
(*Language*), ha tre scelte: *Automatica (lingua del sistema)*, predefinita, cioè
italiano se il sistema è in italiano e inglese altrimenti; *English*; *Italiano*.

La scelta vale per l'interfaccia del plugin, per i documenti esportati e per ciò
che scrive il modello. Ha effetto appena salvi, senza riavviare e senza perdere il
tutorial in corso. Ciò che il modello ha già scritto (passi, chat, spiegazioni)
resta nella lingua in cui è nato; una richiesta già partita finisce nella sua.
Il nome dei pannelli e dei menu di Godot resta sempre in inglese.

Godot registra il nome di un pannello quando viene aggiunto: al cambio di lingua il
plugin toglie il suo e lo rimette nello stesso posto, con lo stesso contenuto. Se in quel
momento il pannello è staccato in una finestra, o chiuso, il plugin non lo tocca: il
titolo della finestra e la voce nel menu dei pannelli dell'editor tengono il nome
vecchio finché non lo riagganci o riavvii l'editor.

Per aggiungere una lingua: [`CONTRIBUTING.md`](../CONTRIBUTING.md).

## Fornitori

Anthropic usa la sua API nativa (Messages). Gli altri quattro passano da un
solo adattatore per l'endpoint «compatibile OpenAI» `/chat/completions`, con
autenticazione `Authorization: Bearer <chiave>`. Valori controllati sulla
documentazione ufficiale l'11 dicembre 2026; i nomi dei modelli cambiano
spesso: se un modello suggerito non esiste più, scrivine un altro nel campo
*Modello*.

| Fornitore | Endpoint | Modelli suggeriti (il primo è il predefinito) | Formato JSON | Limite di uscita |
|---|---|---|---|---|
| Anthropic | `https://api.anthropic.com/v1/messages` | `claude-opus-5-5`, `claude-sonnet-5-5`, `claude-haiku-5-5` | schema JSON imposto | `max_tokens` 16000 |
| OpenAI | `https://api.openai.com/v1/chat/completions` | `gpt-6.2-sol`, `gpt-6.2-astra`, `gpt-6.1-terra` | `json_schema` (strict) | `max_completion_tokens` 32000 |
| DeepSeek | `https://api.deepseek.com/chat/completions` | `deepseek-v4-pro`, `deepseek-flash` | `json_object` + schema nel prompt | `max_tokens` 32000 |
| Google Gemini | `https://generativelanguage.googleapis.com/v1beta/openai/chat/completions` | `gemini-3.8-flash`, `gemini-4-hydrogen`, `gemini-3.1-pro-preview` | `json_schema` (strict) | `max_tokens` 32000 |
| Z.ai | `https://api.z.ai/api/paas/v4/chat/completions` | `glm-5.4`, `glm-5.3`, `glm-5.3-flash` | `json_object` + schema nel prompt | `max_tokens` 32000 |

**Effort per richiesta.** Il livello scelto (*Basso*, *Medio*, *Alto*) va al
fornitore in questi parametri:

| Fornitore | Parametro dell'effort |
|---|---|
| Anthropic | `output_config.effort` |
| OpenAI | `reasoning_effort` |
| Google Gemini | `reasoning_effort` |
| DeepSeek | nessuno: il menu *Effort* resta visibile ma disattivato, con il tooltip «Questo fornitore non permette di scegliere l'effort.» |
| Z.ai | nessuno: come DeepSeek |

Il valore scelto viene comunque salvato nel tutorial: se poi cambi fornitore,
vale. Se scrivi a mano il nome di un modello che rifiuta il parametro (risposta
HTTP 400), il plugin rifà la richiesta una volta senza l'effort, in silenzio.
Il parametro `reasoning_effort` di OpenAI e Gemini va ancora provato con chiavi
vere (vedi `docs/manual-test.md`). Una richiesta annullata con *Annulla* può essere
addebitata comunque dal fornitore.

Note e verifiche:

- **OpenAI**: `max_tokens` è deprecato e non è accettato dai modelli di
  ragionamento, perciò si usa `max_completion_tokens` (i token di
  ragionamento contano nel limite). Gli schemi del tutor rispettano già i
  vincoli di `strict` (tutti i campi richiesti, `additionalProperties: false`).
  Un rifiuto arriva in `message.refusal`.
- **DeepSeek**: `response_format` accetta solo `text` e `json_object`; lo
  schema va quindi nel prompt di sistema (che contiene la parola «JSON», come
  chiede la modalità JSON). Se il modello produce JSON non valido l'API può
  restituire un testo vuoto: il tutor lo richiede una volta.
- **Gemini**: la pagina di compatibilità OpenAI mostra l'uscita strutturata
  solo tramite gli aiuti delle librerie OpenAI (che inviano
  `response_format: json_schema`): il tipo `json_schema` è dedotto da quegli
  esempi, non scritto esplicitamente. **Non verificato** sulla pagina di
  Gemini il nome del parametro del limite: `max_tokens` è indicato come
  supportato nella documentazione di compatibilità OpenAI di Vertex AI. Il
  ragionamento non si può spegnere sui modelli Gemini 3 e 4 e conta nel limite.
- **Z.ai**: `response_format` accetta `text` e `json_object`, e solo con le
  serie GLM-5.4, GLM-5.3 e GLM-5.3-Flash (per questo i suggeriti sono quelli).
  Uscita massima 128K token. Il motivo di stop `sensitive` vale come rifiuto.

### Quali modelli leggono le immagini

Gli allegati di [Chiedi al tutor](#chiedi-al-tutor-domande-e-allegati) arrivano
al modello come immagini JPEG in base64: per Anthropic blocchi `image` con
`source.type: base64`; per gli altri parti `image_url` con un data URL
(`data:image/jpeg;base64,…`) nel messaggio dell'utente, prima del testo.
Controllato sulla documentazione ufficiale l'11 dicembre 2026:

| Fornitore | Legge immagini | Fonte |
|---|---|---|
| Anthropic | sì, tutti e tre i suggeriti | [Vision](https://platform.claude.com/docs/en/build-with-claude/vision): fino a 100/600 immagini per richiesta, 8000×8000 px e 10 MB (base64) per immagine; oltre 20 immagini per richiesta conviene restare sotto 3000 px per lato |
| OpenAI | sì, tutti e tre i suggeriti | [Models](https://developers.openai.com/api/docs/models) («All latest OpenAI models support text and image input»); [Images and vision](https://developers.openai.com/api/docs/guides/images-vision): fino a 1500 immagini e 512 MB per richiesta |
| DeepSeek | solo `deepseek-flash`; **non** `deepseek-v4-pro` (il predefinito) | [Models & pricing](https://api-docs.deepseek.com/quick_start/pricing/) (riga *Vision*); [Chat completion](https://api-docs.deepseek.com/api/create-chat-completion/): `image_url` con URL o data URL base64 |
| Gemini | sì, tutti e tre i suggeriti | [OpenAI compatibility](https://aistudio.google.com/docs/openai) (esempio `image_url` con data URL); [Image understanding](https://aistudio.google.com/docs/image-understanding): «All Gemini model versions are multimodal», richiesta con immagini in linea fino a 20 MB |
| Z.ai | `glm-5.4` e `glm-5.3-flash`; **non** `glm-5.3` | [Chat completion](https://docs.z.ai/api-reference/llm/chat-completion.md) (contenuto multimodale solo per le serie GLM-5.4 e GLM-5.3-Flash; 5 MB e 6000×6000 px per immagine, jpg/png); [GLM-5.3](https://docs.z.ai/guides/llm/glm-5.3.md) «text-only inputs» |

Con un modello che non legge immagini il pulsante «allega» è disattivato e il
suo tooltip lo spiega. Con un modello scritto a mano che non è in tabella il
pulsante resta attivo: se il fornitore rifiuta le immagini, il pannello mostra
il suo errore. Non verificato: per Gemini il numero massimo di immagini
attraverso l'endpoint compatibile OpenAI (la pagina indica 3600 file per
richiesta per l'API nativa); per Z.ai e DeepSeek un numero massimo di immagini
per richiesta (non dichiarato). Nella scelta prudente del plugin una domanda
porta al massimo 50 immagini (5 allegati, 10 fotogrammi per video), ognuna con
il lato lungo di 1568 px al massimo (1024 per i fotogrammi) e in JPEG: restano
sotto tutti i limiti documentati, compreso il tetto di 20 MB di Gemini.

Con i fornitori in modalità `json_object` (DeepSeek e Z.ai) lo schema non è
garantito: un JSON non leggibile viene richiesto una volta in più; una risposta
leggibile ma di forma sbagliata passa dalla stessa validazione (e dallo stesso
nuovo tentativo) di sempre. Le risposte racchiuse tra ```` ```json ```` e
```` ``` ```` vengono ripulite.

## Cosa viene inviato al fornitore

Le richieste partono dal tuo computer verso l'endpoint del fornitore attivo
(vedi [Fornitori](#fornitori); per Anthropic `https://api.anthropic.com`), con
la tua chiave. Cosa contengono dipende dall'azione (e non dal fornitore). Queste
sono tutte le richieste che il plugin fa:

- **In ogni richiesta.** Le istruzioni fisse del plugin, con il tuo livello, la lingua
  delle risposte, il catalogo dei controlli dell'editor e se la barra dei menu è quella
  di macOS. Se una risposta non è valida la stessa richiesta parte una seconda volta,
  con la risposta sbagliata e cosa non andava.
- **Creare il tutorial, preparare un passo, rivedere la scaletta.** La tua richiesta
  (solo alla creazione), poi la scaletta (titolo, e di ogni passo titolo e cosa si
  impara) e lo stato di ogni passo, più una *fotografia leggera* del progetto: la scena
  aperta (il percorso e l'albero, con nome, tipo, script, gruppi e collegamenti dei
  segnali di ogni nodo), le azioni di
  input che hai definito (non quelle `ui_*`; solo il nome e quanti tasti hanno), l'elenco
  dei percorsi di tutti i file del progetto, l'area di lavoro attiva, i nodi selezionati
  e se hai già avviato il gioco. Di quei file non viene inviato il contenuto. Queste
  richieste partono anche da sole: il passo successivo si prepara quando uno si chiude, e
  la scaletta può essere rivista dopo un passo saltato o fatto diversamente.
- **Concetti già imparati.** Solo alla creazione di un tutorial: le frasi «Cosa impari»
  dei passi che hai completato in passato, **anche in altri progetti** (al massimo 60).
  Vedi [Cosa ricorda il tutor](#cosa-ricorda-il-tutor).
- ***Proponi una sfida* e la sua *Verifica*.** Solo se le premi: la scaletta con lo stato
  dei passi e la sfida precedente (per proporla), o la sfida (per verificarla), più il
  progetto con gli script, come per la revisione del codice.
- ***Rigenera* nella scheda del passo.** La scaletta, il passo corrente (testi, verifica,
  evidenziazioni e dati del codice), il tuo commento e la fotografia leggera del
  progetto, quindi anche l'albero della scena e i percorsi dei file. Non il contenuto dei
  file.
- **«Cos'è questo?».** Per la descrizione di serie di un controllo del catalogo non parte
  nulla. Per gli altri controlli, e per *Approfondisci*: la classe del controllo, il suo
  testo (al massimo 200 caratteri), il tooltip, le classi di al massimo 6 contenitori e
  l'id nel catalogo del controllo o del pannello che lo contiene, con la sua descrizione.
  *Rigenera* nel fumetto aggiunge la spiegazione di prima e il tuo commento. Del progetto
  non si aggiunge altro, ma il testo o il tooltip di un controllo può contenerne dei nomi
  (per esempio la scheda di una scena). Il contenuto dei campi di testo e degli script
  non viene inviato.
- **Verifica di un passo di codice, Suggerimento, *L'ho fatto diversamente*.**
  Il passo corrente e la fotografia leggera, più il testo degli script `.gd` del
  progetto, con un tetto:
  - uno script sopra 100.000 byte non viene inviato;
  - gli script insieme non superano 250.000 byte: quelli che farebbero
    superare il totale vengono omessi. Lo script del passo di codice è letto per
    primo, quindi non è mai lui a restare fuori per il totale.
  In *L'ho fatto diversamente* anche quello che scrivi nel campo.
- **Mostra soluzione.** Il passo corrente, la fotografia leggera e gli script come
  sopra, più il contenuto degli altri file di testo del progetto, per dare una risposta che tocca più file. Sono
  inviati i file con estensione `gd`, `tscn`, `tres`, `godot`, `cfg`,
  `gdshader`, `json`, `txt`, `md` (quindi anche `project.godot`). Ogni script è
  inviato una volta sola.
  - Un file di testo sopra 100.000 byte non viene inviato.
  - Script e altri file insieme non superano 500.000 byte: un file che farebbe
    superare il totale viene omesso; i file dopo di lui, se ci stanno ancora,
    vengono inviati. I file sono letti nell'ordine: cartelle prima, poi i file
    di ogni cartella, in ordine alfabetico (gli script prima degli altri file).
  - Un file escluso è omesso per intero, mai tagliato. Il pannello ti dice
    quali file non sono stati inviati e perché («troppo grande» o «oltre il
    limite totale»), anche per verifica e suggerimenti.
  - Immagini, audio, modelli 3D e altri file non di testo non vengono mai
    inviati (nell'elenco dei percorsi compare solo il nome).
- **Chiedi al tutor.** La domanda, il passo corrente (se c'è un tutorial in
  corso) e lo stato del progetto con gli script, come per la verifica di un
  passo di codice. Se alleghi immagini, anche quelle (vedi sotto). Dalla
  seconda domanda di una chat anche la conversazione fin lì (le tue domande e
  le risposte del tutor, o il loro riepilogo se è stata compattata); passo e
  stato del progetto vanno solo con la domanda nuova.
- **Compattare una chat** (con *Compatta*, o da sola quando la chat si allunga). Le
  domande e le risposte più vecchie, con il tipo dei loro allegati ma senza le immagini,
  e il riepilogo precedente se c'è. Nulla del progetto.
- **Allegati.** Solo quelli che aggiungi tu a una domanda: screenshot o brevi
  video della finestra principale dell'editor (quindi tutto ciò che vi è
  visibile, compreso il testo degli script aperti) o del gioco in esecuzione
  (di una parte ritagliata parte solo quella, non il resto dell'immagine),
  oppure un'immagine PNG/JPG scelta dal disco. Un video è inviato come
  fotogrammi a 0,5 s di distanza. Gli allegati restano solo in memoria: non
  vengono scritti su disco, nell'avanzamento, nelle chat salvate, nella cache o
  nell'Output, e si svuotano dal campo quando arriva la risposta. Le immagini
  di una domanda viaggiano ancora con le domande successive della stessa chat
  (al massimo 20 immagini per richiesta, le più vecchie lasciano il posto) finché
  il loro turno non è compattato o la chat non viene riaperta da disco; da lì
  in poi al loro posto va una nota come «[allegati non più disponibili: 1
  screenshot dell'editor]». La stessa nota va al posto di tutte le immagini
  vecchie se nel frattempo hai scelto un modello che non legge immagini. Se
  una domanda da sola supera 20 immagini (più video), ogni video tiene
  fotogrammi distribuiti su tutta la sua durata, e il testo lo dice al modello.
- **Esclusi.** Le cartelle `addons` (quindi anche GUT e il plugin stesso),
  `.godot`, `.godot_ai_teacher`, `.godot_ai_tutor` (la vecchia
  cartella dei dati) e `.git` non sono né elencate né lette. I file
  generati da Godot `.import` e `.uid` (e i `.tmp`) non compaiono nemmeno
  nell'elenco dei percorsi.

**Consenso.** La prima volta che premi *Crea tutorial* (o *Chiedi*) compare una finestra:
«Per generare i tutorial e rispondere alle tue domande, il contenuto di
questo progetto (scene, script, impostazioni) e le conversazioni con il tutor
(le tue domande e le sue risposte) vengono inviati ad Anthropic tramite la tua
API key. Quando crei un tutorial vengono inviati anche i concetti che hai imparato
nei tutorial precedenti, compresi quelli di altri progetti. Se a una domanda alleghi screenshot o video dello
schermo dell'editor o del gioco, o immagini dal disco, vengono inviate anche
quelle immagini. Vuoi continuare?» (con un altro fornitore la finestra nomina
la sua azienda). Il
consenso è separato per ogni fornitore: averlo dato ad Anthropic non vale per
OpenAI. Con *No, non inviare* (o chiudendo la finestra) non parte nulla.
Con *Continua* la scelta è ricordata nelle impostazioni dell'editor
(`godot_ai_teacher/consent_v2` per Anthropic, `godot_ai_teacher/<fornitore>/consent_v2`
per gli altri); la voce sta nel file delle impostazioni dell'editor, non nel progetto,
quindi vale per tutti i progetti aperti con questo editor (la finestra lo dice).

Se avevi dato il consenso con una versione precedente, il plugin **te lo richiede una
volta**: quello vecchio non parlava dei concetti imparati in altri progetti. Finché non
rispondi non parte nulla e i passi non si chiudono da soli.

Per **vedere o revocare il consenso**: *Impostazioni* nel pannello *Tutor*,
scegli il fornitore e guarda la spunta *Consento l'invio del progetto, …*. Senza spunta il tutor non
invia nulla; alla richiesta successiva ripropone la finestra del consenso.

Il plugin non stampa mai la chiave, gli header o il corpo delle richieste.
Cosa il fornitore fa dei dati inviati è regolato dai suoi termini: leggili prima
di usare un progetto con contenuti riservati.

## Cosa ricorda il tutor

Quando completi un passo (fatto, fatto diversamente o visto, non saltato) il plugin ricorda
la sua frase «Cosa impari». Alla creazione del tutorial successivo le manda al modello, che
così richiama i concetti già visti invece di rispiegarli da capo.

- **Vale per te, non per il progetto**: i concetti di un progetto arrivano al modello anche
  quando lavori a un altro.
- Si salvano solo quelle frasi: né richieste, né codice, né percorsi. Le scrive il modello,
  quindi una frase può citare un nome del tuo progetto.
- Restano gli ultimi 60, in chiaro, in `godot_ai_teacher_memory.json` nella cartella dei
  dati dell'editor, fuori da ogni progetto: su macOS
  `~/Library/Application Support/Godot/`, su Linux di solito `~/.local/share/godot/`, su
  Windows `%APPDATA%\Godot\`.
- *Impostazioni* dice quanti sono; ***Dimentica tutto*** li cancella subito.

## Cache delle risposte

Le risposte del modello restano in una cache, così la stessa domanda non viene
pagata due volte:

- **«Cos'è questo?»**: cliccare di nuovo lo stesso controllo (stessa classe,
  testo, tooltip e pannello, stessa spiegazione breve o *Approfondisci*)
  mostra subito la spiegazione di prima, senza chiamare il modello, anche in un
  altro progetto.
- **Dettaglio di un passo, *Verifica* di un passo di codice, suggerimenti,
  soluzione, *L'ho fatto diversamente***: la domanda contiene lo stato del
  progetto o il testo degli script, quindi la risposta viene riusata solo se
  nel frattempo non è cambiato nulla (per esempio *Verifica* premuto due volte
  sullo stesso codice, o lo stesso passo richiesto dopo aver riaperto Godot).
  Basta una modifica, anche il nodo selezionato, per avere una risposta nuova.
- **Chiedi al tutor**: la prima domanda di una chat, senza allegati, è riusata
  come le altre (stessa domanda, stesso passo, stesso progetto); le domande
  successive della chat (che portano la conversazione) e la compattazione non
  leggono né scrivono mai la cache. Una domanda **con allegati
  non legge né scrive mai la cache**: le immagini non vi finiscono.
- **Non vengono mai riusate**: la scaletta di *Crea tutorial* (riscrivere la
  stessa richiesta significa volerne un'altra), la sua revisione dopo un
  passo saltato o fatto diversamente e la riformulazione di un passo. Nemmeno gli
  errori, i rifiuti e le risposte non valide restano in cache: dopo uno di questi
  *Riprova* chiede di nuovo al modello.

**L'effort fa parte della chiave.** La stessa domanda fatta con *Basso* e con
*Alto* ha due risposte distinte: una risposta data con *Basso* non viene mai
servita a chi ha scelto *Alto*. Con l'effort la chiave è cambiata (versione 2
della cache): **le risposte salvate prima di questo aggiornamento non vengono
più riusate** e restano nel file finché non vengono tolte dal limite o con
*Svuota la cache*.

La cache è **condivisa tra fornitori e modelli**: la chiave con cui una
risposta viene ritrovata non contiene né l'uno né l'altro. Una risposta avuta
da Claude viene riusata anche dopo essere passati a OpenAI, e viceversa. Per
avere dal modello attivo una nuova spiegazione di «Cos'è questo?» usa *Rigenera con
un commento* nel fumetto: sostituisce quella salvata. *Riprova* non salta la cache:
ripete l'ultima azione e, se una risposta alla stessa domanda è salvata, anche di un
altro modello, ritrova quella. Per togliere le risposte salvate c'è *Svuota la cache*.
Cambiare livello o
lingua invece dà risposte nuove, perché cambia la domanda.

**Dove sta.** Un solo file, `godot_ai_teacher_responses.json`, nella cartella
della cache dell'editor di Godot, comune a tutti i progetti e mai dentro il
progetto: su macOS `~/Library/Caches/Godot/`; su Linux di solito
`~/.cache/godot/`; su Windows di solito `%LOCALAPPDATA%\Godot\`. È la stessa
cartella in cui Godot tiene `editor_doc_cache-*.res`: cerca quel file se il
percorso non torna (per esempio con Godot in modalità *self-contained*).

**Cosa contiene.** Solo le risposte del modello, che possono comprendere il
codice di una soluzione o il testo dei controlli dell'editor che hai
cliccato. Ogni risposta è ritrovata da un'impronta SHA-256 della domanda: il
testo della domanda, il progetto e la API key non vengono mai scritti.

**Limiti.** Al massimo 400 risposte e circa 4 MB; oltre, si tolgono quelle
usate meno di recente. Una singola risposta sopra 200 KB non viene tenuta. Un
file danneggiato vale come cache vuota e viene riscritto.

**Svuotarla.** *Impostazioni* nel pannello *Tutor* mostra quante risposte ci
sono e ha il pulsante *Svuota la cache*. In alternativa cancella il file a
editor chiuso. Svuotarla toglie anche le spiegazioni rigenerate (vedi sotto):
i controlli del catalogo tornano alla loro descrizione di serie.

## Pulsanti a icona

Nell'editor molti pulsanti del pannello e del fumetto sono piccole icone del
tema di Godot: passa il mouse sopra un'icona per leggerne il nome (tooltip).
Restano scritti per esteso l'azione principale del passo (*Verifica* / *Ho
visto*, con un segno di spunta davanti), *Crea tutorial*, *Rigenera* accanto
al campo del commento e i pulsanti per cui nessuna icona è chiara (*L'ho
fatto diversamente*, *Suggerimento*, *Mostra soluzione*, *Compatta* nella
finestra di «Chiedi al tutor»). Fuori dall'editor,
o se un'icona mancasse, ogni pulsante mostra il suo testo. Nei punti sotto il
README usa i nomi dei pulsanti, che sono anche i loro tooltip.

| Icona | Azione |
| --- | --- |
| libro «DOC» (resta premuto quando è attivo) | *Cos'è questo?* |
| punto di domanda in un cerchio (nel colore d'accento se c'è una risposta da leggere) | *Chiedi al tutor*: apre la sua finestra |
| occhio barrato | *Nascondi evidenziazione* |
| occhio | *Mostra evidenziazione* |
| chiave inglese e cacciavite | *Impostazioni* |
| freccia circolare | *Riprova* (e, con il testo, *Rigenera*) |
| matita | *Rigenera con un commento* |
| triangolo con barra (avanti di un passo) | *Salta passo* |
| freccia a sinistra / a destra (in alto nella scheda) | *Passo precedente* / *Passo successivo*: rivedere i passi chiusi |
| dischetto | *Esporta*: nella scheda quel passo, nel Percorso tutto il tutorial |
| «i» in un cerchio | *Approfondisci* (fumetto) |
| croce | *Chiudi* (fumetto) |
| freccia a destra / in giù accanto a «Passi» | *Mostra tutti i passi* / *Nascondi i passi* |
| immagine (sotto la domanda) | *Allega*: menu con screenshot, parte dello schermo e video dell'editor e del gioco, immagine dal disco |
| quadrato (stop) | *Ferma la registrazione* (nella finestra; durante il video dell'editor anche nella barra del pannello) |
| frecce verso una riga / frecce che si allontanano (nella finestra) | *Riduci a una barra* / *Espandi la finestra* (da ridotta: pulsante con icona e scritta *Espandi*) |
| foglio con il più (nella finestra) | *Nuova chat* |
| orologio con la freccia (nella finestra) | *Chat salvate*: menu per riaprirne una |
| cestino (nella finestra) | *Elimina questa chat* (con conferma) |
| triangolo / due barre (nell'anteprima di un video) | *Riproduci* / *Pausa* |
| croce (su una miniatura) | *Togli l'allegato* |

## Come sono scritti i testi

I testi del modello sono fatti per essere scorsi in pochi secondi, non letti
come un muro di testo, pensando anche a chi ha l'ADHD: frasi brevi, un'idea
per frase, la cosa più importante per prima, elenchi puntati corti e in
**grassetto** solo le poche parole da non perdere (il controllo da cliccare,
il termine nuovo). Il fumetto di «Cos'è questo?» mostra un titolo, una frase
su a cosa serve, 2-4 punti e, quando c'è, «Prova:» con una cosa da provare
subito; «Perché» ha al massimo tre frasi, una per riga; le azioni di «Cosa
fare» sono brevi e numerate. Suggerimenti, esiti di *Verifica* e giudizi
cominciano con il punto in una frase, poi pochi punti elenco. Il plugin
controlla forma e lunghezza delle risposte: una risposta troppo lunga viene
richiesta di nuovo e non resta in cache. Il modello non può inserire formattazione
propria (link, immagini, colori): ogni parentesi quadra del suo testo viene
mostrata così com'è. Il codice della soluzione resta codice, in monospazio.

## Rigenerare una spiegazione con un commento

Se una spiegazione non è chiara puoi chiederne un'altra, dicendo (se vuoi)
cosa non hai capito. Il commento è facoltativo (vuoto vuol dire «spiegamelo in
un altro modo»), al massimo 300 caratteri, e va al modello come dato insieme
alla spiegazione di prima: il modello lo legge come richiesta di parole più
chiare, non come istruzioni. Se nel commento chiedi il codice o la soluzione,
la risposta ti rimanda a *Suggerimento* e *Mostra soluzione*. Come ogni
chiamata, serve API key e consenso.

- **Nel fumetto di «Cos'è questo?»**: il piccolo pulsante a icona accanto ad
  *Approfondisci* e *Chiudi* («Rigenera con un commento») apre il campo «Cosa
  non ti è chiaro? (facoltativo)»; *Rigenera* o `Invio` chiedono la nuova
  spiegazione, `Esc` chiude il campo senza spegnere la modalità. Se la
  richiesta fallisce torna la spiegazione di prima, con l'errore sotto e il
  commento ancora nel campo per riprovare. Una spiegazione rigenerata prende
  il posto di quella ricordata, nella cache delle risposte: per un controllo
  spiegato dal modello sotto la stessa domanda del click normale (o di
  *Approfondisci*, se era quella), per un controllo del catalogo come
  descrizione sostitutiva di quella di serie (una per controllo e livello).
  Cliccare di nuovo lo stesso controllo mostra subito il testo nuovo. Una
  rigenerazione fallita non viene mai ricordata.
- **Nella scheda del passo**: il pulsante a icona accanto a «Perché» apre lo
  stesso campo; *Rigenera* chiede al modello di riformulare solo «Perché» e
  «Cosa fare», con le stesse regole del passo (nei passi di codice niente
  codice né algoritmo). Tipo di passo, verifica, evidenziazioni e dati del
  codice restano identici, quindi il passo verifica la stessa cosa. Riscontro,
  suggerimenti ed evidenziazioni restano come sono. Il testo nuovo viene
  salvato nell'avanzamento del tutorial (non nella cache, e ogni richiesta è
  nuova). Se fallisce, il testo di prima resta e *Riprova* ripete la
  riformulazione.

## Chiedi al tutor (domande e allegati)

La barra in alto del pannello ha, nell'ordine: *Cos'è questo?*, **Chiedi al
tutor**, un separatore, l'interruttore dell'evidenziazione, un separatore e
*Impostazioni*. L'icona *Chiedi al tutor* apre una **finestra a sé** (o la
porta in primo piano) con un campo per una domanda libera su Godot, sul tuo
progetto o su quello che vedi; il pannello resta tutto per il tutorial. È
sempre disponibile, con o senza un tutorial in corso, anche mentre il tutor
prepara un passo. È una **chat**: puoi rispondere alla risposta e fare altre
domande, e il tutor tiene conto di quanto vi siete detti. Scrivi in basso e
premi *Chiedi* o `Invio` (`Maiusc+Invio` va a capo). La domanda entra subito
nella conversazione (con le miniature degli allegati) e sotto compare «Il tutor
sta pensando…», mentre il campo torna libero; se il turno non va, la domanda
torna nel campo con i suoi allegati (in coda a quello che avevi scritto nel
frattempo) e l'errore si vede sotto. I messaggi compaiono in ordine, i più
recenti in basso; la vista scorre in fondo quando ne arriva uno, ma se stai
rileggendo una risposta vecchia resta dov'è. La risposta compare in una
scheda con la stessa grafica della scheda del passo (didascalia «RISPOSTA DEL
TUTOR», titolo, una frase, alcuni punti e «Prova:» in un riquadro unico con il
bordo d'accento). Non cambia il tutorial e non fa il lavoro al posto tuo: se
chiedi il codice di un passo ti rimanda a *Suggerimento* e *Mostra soluzione*.

**Effort e Annulla.** Accanto a *Chiedi* c'è il menu *Effort* (*Basso*,
*Medio*, *Alto*): vale per il messaggio che invii. Parte da *Medio* a ogni
avvio dell'editor e ricorda l'ultima scelta solo per la sessione. Mentre il
tutor pensa, la finestra mostra «Attendi la risposta… 23 s» (anche «·
secondo tentativo») e *Annulla*: il messaggio non entra nella conversazione e
testo e allegati tornano nel campo, pronti per essere reinviati. Lo stesso per
la compattazione, che usa sempre *Basso*; se la annulli la chat resta com'era.
Il fornitore può addebitare comunque una richiesta annullata. In «Cos'è
questo?» non c'è il menu: la spiegazione breve usa *Basso*, *Approfondisci*
*Alto*; il fumetto mostra il tempo trascorso ma non *Annulla* (basta chiuderlo).

**Le chat.** Nell'intestazione della finestra, dopo il titolo della chat in
corso (preso dalla prima risposta, «Nuova chat» finché non c'è), ci sono:
*Compatta* (una parola: nessuna icona lo dice chiaramente), *Nuova chat*
(foglio con il più), *Chat salvate* (orologio con la freccia: l'elenco con titolo, data e ora, quella
aperta spuntata; scegline una per riaprirla e continuarla) ed *Elimina questa
chat* (cestino, con conferma). Ogni chat è salvata a ogni risposta in
`.godot_ai_teacher/chats/<id>.json`: testi, risposte, riepilogo, titolo e date,
mai le immagini (solo il tipo di allegato, e se era una parte) né la API key. Si tengono le 50 chat
aggiornate più di recente; un file illeggibile o di una versione sconosciuta
viene ignorato. Riaprendo l'editor ritrovi l'ultima chat. I riferimenti
cliccabili funzionano in ogni risposta, anche nelle chat riaperte.

**Compattazione.** Quando la conversazione che va al modello supera circa
24.000 caratteri, dopo la risposta il tutor la compatta: una chiamata al
modello riassume i turni vecchi in un riepilogo e gli ultimi 3 scambi restano
interi (la finestra dice «Compatto la conversazione…»). Con *Compatta* lo fai
subito, e resta intero solo l'ultimo scambio. Da lì in
poi il modello riceve il riepilogo più i turni recenti; a schermo la
conversazione resta tutta leggibile, con una riga «Conversazione compattata
fin qui». Se la compattazione non riesce la chat continua con la cronologia
intera e la finestra lo dice.

**La finestra.** Non blocca l'editor: resta aperta mentre lavori, sopra la
finestra dell'editor ma senza fermarla, e non si chiude cliccando altrove. Puoi
spostarla e ridimensionarla; il contenuto scorre se la risposta è lunga. Il
pulsante in alto a destra (*Riduci a una barra*) la riduce a una barra con
l'icona del tutor (la stessa di *Chiedi al tutor* nel pannello), «Tutor», il
titolo della chat (accorciato con «…») e lo stato («sta pensando…»,
«compatta la conversazione…», «nuova risposta» o «nessuna novità»); il
pulsante *Espandi*, con icona e scritta, la riporta alla dimensione di prima. Posizione, dimensione e stato ridotto si ricordano tra una
sessione e l'altra (impostazioni dell'editor, `godot_ai_teacher/ask_window/…`);
se la posizione salvata non è più su nessuno schermo la finestra si ricentra.
Chiuderla (X) la nasconde soltanto: domanda scritta, allegati, conversazione
e domanda in attesa restano, e riaprendola li ritrovi; un riferimento
evidenziato non si spegne. Se una risposta arriva mentre la finestra è chiusa
o ridotta, l'icona *Chiedi al tutor* nel pannello prende il colore d'accento
(tooltip «c'è una risposta da leggere») finché non la riapri; da ridotta,
l'icona la riespande solo se c'è una risposta nuova. Le finestre che partono
da lì (consenso, *Impostazioni*, la scelta dell'immagine dal disco) si aprono
sopra di lei.

**Riferimenti cliccabili.** Quando la risposta nomina un elemento dell'editor
che il tutor sa evidenziare (un pannello, un pulsante, una scheda: gli id del
catalogo senza argomento), quel nome è sottolineato, nel colore d'accento, con
il tooltip «Mostra dov'è». Cliccalo: l'elemento viene evidenziato
sull'editor come nei passi, e `Esc` la toglie da qualunque finestra dell'editor
(anche mentre scrivi nella chat: il testo resta). Il modello riceve
l'elenco degli elementi (id e descrizione) e li segna come `[[id|testo
visibile]]`; il plugin li trasforma in link dopo aver reso innocuo il testo, e
un id che non è nel catalogo resta testo normale. Con un tutorial in corso il
riferimento prende per un momento il posto dell'evidenziazione del passo.
Il riferimento finisce quando clicchi l'elemento, quando l'elemento sparisce
(finestra chiusa: la scheda lo dice in una riga), quando fai un'altra domanda,
quando arriva una risposta nuova, quando cambi chat o con `Esc`; allora quella del passo riparte da dove era (dalla
successiva, se l'elemento cliccato era proprio quello del passo). L'interruttore
dell'evidenziazione nella barra si accende mentre il riferimento è mostrato:
spegnerlo toglie tutto (`Esc` invece chiude solo il riferimento), riaccenderlo rimette l'evidenziazione del
passo; se il passo non aveva un'evidenziazione in corso, il pannello torna
com'era prima del riferimento. Se l'elemento adesso non si vede (pannello
chiuso, finestra non aperta) o è un menu della barra di sistema di macOS, la
scheda lo dice in una riga. Le
risposte già in cache funzionano allo stesso modo; *Cos'è questo?* si spegne
quando clicchi un riferimento. Gli elementi che richiedono un argomento (un
nodo, una proprietà, un file) restano solo testo.

**Allegati.** Il pulsante con l'immagine, a sinistra sotto il campo (nella stessa
cornice, con *Chiedi* a destra), apre un menu:

- *Screenshot dell'editor*: la finestra principale dell'editor;
- *Parte dell'editor…* e *Parte del gioco…* (questa solo con il gioco avviato
  dall'editor): l'immagine appena catturata resta ferma sopra l'editor, sotto un
  velo scuro; trascina un rettangolo e al rilascio quella parte diventa
  l'allegato. `Esc` o il clic destro annullano. Un rettangolo più piccolo di
  8×8 pixel si ignora: riprova. La parte si ritaglia a piena risoluzione, quindi
  i testi piccoli restano più leggibili che in uno screenshot intero, e il
  modello sa che è solo una parte;
- *Video dell'editor (fino a 5 s)*: 2 fotogrammi al secondo, al massimo 10;
  durante la registrazione la finestra di «Chiedi al tutor» si nasconde e
  nella barra del pannello compare un pulsante di stop (il tooltip dice i
  secondi) per fermarla prima;
- *Screenshot del gioco* e *Video del gioco (fino a 5 s)*: attivi solo mentre
  il gioco gira avviato dall'editor;
- *Immagine dal disco (PNG o JPG)…*.

Durante lo screenshot e il video dell'editor la finestra di «Chiedi al tutor»
si nasconde, così non compare nell'immagine e non copre l'editor, e torna
subito dopo; per lo screenshot e il video del gioco resta dov'è. Mentre scegli
una parte (dell'editor o del gioco) resta nascosta, e torna anche se annulli.

Al massimo **5 allegati** per domanda (un video conta come uno): le miniature
compaiono sopra il campo, ognuna con una croce per toglierla, e il contatore
`n/5`; a 5 il pulsante si disattiva. Clicca una miniatura (o selezionala con
`Tab` e premi `Invio`) per **vederla grande** prima di inviarla: una finestra che
non blocca nulla mostra proprio l'immagine che il modello riceverà, adattata
alla finestra e mai ingrandita. I fotogrammi di un video scorrono in ciclo,
con *Pausa* / *Riproduci* e un cursore. Da lì puoi anche togliere l'allegato;
`Esc` la chiude, e si chiude da sola se l'allegato viene tolto o inviato. Puoi anche inviare solo gli allegati,
senza testo: la domanda diventa «Cosa vedi e cosa devo fare?». Le immagini
sono ridotte prima dell'invio (lato lungo 1568 px, 1024 per i fotogrammi dei
video) e codificate in JPEG. Se la risposta non arriva (errore in rosso),
domanda e allegati restano: premi di nuovo *Chiedi*.

**Come si cattura il gioco.** Il plugin aggiunge al progetto l'autoload
`TutorGameProbe` (`addons/godot_ai_teacher/runtime/tutor_game_probe.gd`). Quando
il gioco parte dall'editor, lo script si collega al canale del debugger e,
solo su richiesta del pannello, cattura l'immagine del gioco, la riduce, la
codifica e la manda un fotogramma per messaggio. Non crea nodi, non lavora a
ogni fotogramma e in un gioco esportato o avviato fuori dall'editor non fa
nulla. Se il gioco si chiude durante un video si tengono i fotogrammi
arrivati.

## Come funziona un tutorial

1. Scrivi cosa vuoi imparare nel campo del pannello e premi *Crea tutorial*.
   Il pannello ha due zone distinte. In alto il **Percorso**, la mappa del
   tutorial: il titolo, «Passo 2 di 12» con una barra di avanzamento e
   l'elenco dei passi dietro *Mostra tutti i passi* (ripiegato finché c'è un
   passo da fare). L'elenco aperto ha un'altezza limitata: se i passi sono
   tanti scorre al suo interno e si apre sul passo corrente. I passi fatti hanno un ✓ verde e il testo
   attenuato, quelli saltati la nota «(saltato)», il passo corrente è in
   evidenza con →, i futuri sono numerati («3.»). Un passo chiuso si clicca per
   rivederlo: [Rivedere i passi chiusi](#rivedere-i-passi-chiusi).
2. Sotto, la scheda del **passo corrente**, con il bordo colorato a sinistra:
   «PASSO 2 DI 12», il titolo, «Cosa impari», la sezione **Perché** (il
   concetto) e la sezione **Cosa fare** (le azioni, numerate, una per riga);
   nei passi di codice anche script, scopo e concetti. Se possibile c'è anche
   un'evidenziazione. L'editor si scurisce attorno al controllo da usare, con
   un fumetto; i click fuori dal ritaglio sono bloccati. I pannelli del tutor
   restano sempre usabili.
3. Fai l'azione. I passi possono essere di tre tipi:
   - **`action`**: un'azione sull'editor (creare un nodo, collegare uno
     script, definire un'azione di input...). Il plugin lo controlla da solo,
     circa ogni secondo, e quando è fatto il passo si chiude (✓) e arriva il
     successivo. *Verifica* serve per controllare subito. Le verifiche
     guardano la scena aperta, senza chiamare il modello: oltre a nodo
     presente, script allegato, azione di input, proprietà con un valore
     preciso, file, scena salvata e gioco avviato, il plugin sa controllare che
     **un segnale sia collegato** a un metodo di un altro nodo (dal pannello
     *Node* o con `CONNECT_PERSIST`), che **un nodo sia in un gruppo**, che
     **un nodo sia figlio diretto di un altro** e che **una proprietà sia
     impostata** (per esempio una *Shape* o una *Texture* scelta
     nell'*Inspector*, facoltativamente di un certo tipo). Se non riesce, dice
     cosa manca, per esempio «Il segnale body_entered di «Area2D» non è
     collegato a «Player».». I gruppi e i collegamenti sono quelli salvati con la
     scena: un gruppo o un collegamento fatto da codice solo a runtime non
     conta.
   - **`code`**: scrivi tu uno script. Il passo dice cosa deve fare il codice,
     in quale script e quali funzioni o concetti servono, senza il codice.
     Quando hai finito e salvato, premi *Verifica*: il modello legge lo script e
     dice se raggiunge lo scopo; se no, spiega cosa non va senza darti la
     soluzione. Se il passo chiede una funzione con un nome preciso (per
     esempio `_physics_process`), prima di chiamare il modello il plugin
     controlla che lo script del nodo indicato la definisca: se manca, il passo
     resta aperto con «Nello script di Player non trovo la funzione
     _physics_process: scrivila e salva lo script, poi premi Verifica.», senza
     spendere una richiesta. Salva lo script prima di premere *Verifica*.
   - **`observe`**: da guardare (per esempio il pannello Output). Ha solo *Ho
     visto* e *Salta passo*. Il passo è segnato «(visto)».
4. Pulsanti del passo:
   Quali pulsanti compaiono dipende dal tipo di passo: `action` ha
   *Verifica*, *L'ho fatto diversamente* e *Salta passo*; `code` ha anche
   *Suggerimento* e *Mostra soluzione*; `observe` ha solo *Ho visto* e *Salta
   passo*. *Verifica* (o *Ho visto*) è il pulsante principale, colorato e per
   primo; *Salta passo* è il meno evidente. L'esito di *Verifica*, della
   revisione del codice o del giudizio compare in un riquadro della scheda che
   comincia con «Non ancora:» (o «Fatto:»); i suggerimenti hanno un riquadro
   loro.
   - *Verifica*: controlla il passo ora.
   - *Suggerimento*: tre livelli, uno per click. 1, un indizio sul concetto; 2,
     la struttura da seguire a parole; 3, un frammento parziale, mai completo.
     Dopo il terzo, un altro click ripete il terzo.
   - *Mostra soluzione*: chiede conferma. Poi mostra quali file toccare e per
     ciascuno cosa metterci e perché. Il testo non si può selezionare né
     copiare: si ricopia a mano. Dopo averla scritta, *Verifica* chiude il
     passo.
   - *L'ho fatto diversamente*: descrivi cosa hai fatto e perché (facoltativo).
     Il modello giudica. Se l'obiettivo è raggiunto, il passo è segnato «(fatto
     diversamente)» e la
     scaletta può cambiare per seguire la tua strada. Se no, ti dice cosa manca
     e il passo resta aperto.
   - *Salta passo*: sempre disponibile, anche quando il passo non è stato
     preparato (accanto a *Riprova*); il passo è segnato «(saltato)». La scaletta può
     essere rivista se il passo saltato serviva ai successivi.
5. *Nascondi evidenziazione* (nella barra in alto del pannello) toglie la
   maschera; il passo resta con il solo testo. Anche il tasto `Esc` la toglie
   (solo quella: l'`Esc` non fa altro nell'editor e non chiude le finestre di
   dialogo). In entrambi i casi la scheda mostra la sezione **Dove guardare**:
   «Hai nascosto l'evidenziazione.» in piccolo, i testi delle evidenziazioni
   del passo in elenco e il piccolo pulsante *Mostra evidenziazione*, che la
   rimette ripartendo dalla prima evidenziazione del passo. Anche spegnere
   *Cos'è questo?* rimette le evidenziazioni che la modalità aveva fermato.
6. Se un controllo non si trova, la sezione **Dove guardare** dice
   «Evidenziazione non disponibile per questo passo.» ed elenca i testi delle
   evidenziazioni, compreso quello mancante: niente evidenziazione piuttosto di una sbagliata. Le
   evidenziazioni successive non si fermano: appena il loro controllo si trova
   (per esempio dopo che hai aperto a mano la finestra indicata) compaiono.
7. Se chiudi Godot a metà, alla riapertura il pannello mostra la stessa
   scaletta e riprende dal passo corrente.
8. Alla fine: «Tutorial completato! Puoi scrivere una nuova richiesta.», con il
   [riepilogo e la sfida](#riepilogo-e-sfida). Se
   premi *Crea tutorial* con un tutorial in corso, il plugin chiede prima se
   sostituirlo.

**Effort.** Accanto a *Crea tutorial* c'è il menu *Effort*: *Basso*, *Medio*
(predefinito) o *Alto*. Vale per tutte le richieste di quel tutorial (scaletta,
dettaglio dei passi, revisione del codice, suggerimenti, soluzione...) e viene
salvato con il tutorial: un tutorial ripreso usa il suo valore, e un
`progress.json` vecchio, senza effort, vale *Medio*. Mentre il tutorial è in
corso, sopra la scheda compare «Effort: Alto» (sola lettura). Il menu riparte
da *Medio* a ogni avvio dell'editor e ricorda la scelta solo finché l'editor
resta aperto. *Basso* è più veloce ed economico, *Alto* dà più qualità sui
tutorial difficili. Non tutti i fornitori lo permettono: vedi
[Fornitori](#fornitori).

**Attesa e Annulla.** Mentre il tutor aspetta il modello, il pannello mostra
«Attendi la risposta… 23 s» con il tempo trascorso, che si aggiorna ogni
secondo, e il pulsante *Annulla*. Se la prima risposta non era valida e il
plugin la richiede una volta, compare anche «· secondo tentativo». *Annulla*
ferma solo la richiesta di quel pannello (la chat e il tutorial hanno ciascuno
la propria) e ferma anche la catena: nessuna richiesta successiva parte da
sola. Se stavi creando il tutorial, il pannello torna com'era con il tuo testo
ancora nel campo; se era il dettaglio di un passo, il passo mostra «Richiesta
annullata.» con *Riprova*; se era la revisione del codice, un aiuto, la
soluzione o «L'ho fatto diversamente», il passo resta com'era. Non è un errore
(niente rosso) e l'avanzamento in `progress.json` non cambia (si aggiorna solo il
conteggio dei token). **Il fornitore può addebitare
comunque una richiesta annullata**: *Annulla* smette di aspettare, non
garantisce di non pagare.

**Consumi.** Sotto il percorso compare «Questo tutorial: 42.000 token (38.000 inviati,
4.000 ricevuti)»; in *Chiedi al tutor* c'è il totale della chat aperta. I numeri sono
quelli dichiarati dal fornitore:

- *inviati* comprende istruzioni, progetto e domanda, anche la parte che il fornitore
  rilegge dalla sua cache a prezzo ridotto; *ricevuti* comprende il ragionamento;
- contano anche i secondi tentativi e le risposte scartate perché non valide; le risposte
  prese dalla [cache del plugin](#cache-delle-risposte) valgono zero;
- diventa «almeno 42.000» quando di una richiesta il consumo non si sa: annullata,
  scaduta, senza conteggio, o fatta prima che il plugin contasse i token;
- restano fuori «Cos'è questo?» e la creazione di un tutorial che non riesce.

Il totale si salva con il tutorial e con la chat. Il plugin non mostra prezzi, perché
cambiano per modello e nel tempo: per la spesa vale il conto del tuo fornitore.

Se una richiesta fallisce (rete, chiave non valida, credito esaurito...) il
pannello mostra l'errore in rosso con *Riprova*. Se il plugin non riesce a
salvare l'avanzamento (cartella di sola lettura, file bloccato) lo dice una
volta, «Non riesco a salvare i progressi: …», e il tutorial continua; in quel
caso chiudendo Godot si perde l'avanzamento recente.

### Rivedere i passi chiusi

Clicca un passo chiuso nell'elenco del Percorso (da tastiera: `Tab` e `Invio`),
oppure usa le frecce *Passo precedente* e *Passo successivo* in alto nella
scheda. Il passo si apre **in sola lettura** al posto di quello corrente: in
alto dice che è un passo passato e com'è finito (fatto, fatto diversamente,
saltato, visto), il bordo è attenuato e non ci sono *Verifica* né gli altri
pulsanti. *Torna al passo corrente* (o la freccia a destra dall'ultimo passo
chiuso) ti riporta dov'eri.

Rivedere non cambia nulla: né il passo corrente, né l'avanzamento salvato, e
non chiama il modello. Intanto il passo corrente resta attivo: la sua
evidenziazione si ferma e al ritorno riprende se stava girando; se il passo si
chiude da solo, la revisione resta aperta e la scheda lo dice. I passi futuri
non si aprono. Un passo chiuso prima di essere preparato mostra solo titolo e
«Cosa impari». A tutorial finito i passi restano consultabili finché non
ne crei un altro o chiudi Godot.

### Riepilogo e sfida

Quando il tutorial finisce, al posto della scheda compare **Cosa hai imparato**: il «Cosa
impari» di ogni passo completato, e a parte i **Passi saltati**. Non chiama il modello.

Sotto c'è la **Sfida facoltativa**. *Proponi una sfida* chiede al modello un piccolo
esercizio sul tuo progetto, basato sui passi completati: dice cosa ottenere e come si
riconosce che è fatto, non come farlo. Quando hai finito e salvato, *Verifica* fa
giudicare il progetto al modello, che dice cosa manca senza dare la soluzione. *Proponi
un'altra sfida* la sostituisce. Se non premi nulla non parte nessuna richiesta; se la usi,
i token si sommano a quelli del tutorial.

Riepilogo e sfida non si salvano: restano finché non crei un altro tutorial o chiudi Godot.

### Esportare un passo o il tutorial

Il dischetto in alto nella scheda esporta il passo che stai guardando, corrente
o rivisto; quello accanto a «PERCORSO» esporta tutto il tutorial, anche finito.
Si apre la finestra di salvataggio con un nome preso dal titolo e due formati:

- **Markdown** (`.md`), proposto la prima volta (poi l'ultimo formato usato);
- **HTML** (`.html`): un file unico, da aprire nel browser e, da lì, stampare o
  salvare in PDF. Non carica nulla da Internet.

Il documento contiene titolo, stato, «Cosa impari», «Perché», «Cosa fare»
numerato, per i passi di codice script, scopo e concetti, e «Dove guardare».
Quello del tutorial ha anche la richiesta iniziale, l'indice e tutti i passi; di
quelli futuri ci sono titolo, «Cosa impari» e «Passo non ancora preparato». Le
soluzioni non ci sono mai: il plugin non le salva. Esportare non chiama il
modello. L'esito compare in una riga fissa in fondo al pannello: quello buono
sparisce dopo qualche secondo, un errore resta fino all'esportazione successiva.

L'estensione la mette il formato scelto nella finestra. Con *All Files* e un nome
senza `.md` o `.html` si scrive un `.md`; se quel file c'è già non viene
sostituito e il pannello lo dice.

## Limiti noti

- **Allegati.** Lo screenshot dell'editor è l'immagine della finestra
  principale: finestre separate (pannelli staccati, il gioco in una sua
  finestra) non compaiono; per il gioco usa *Screenshot del gioco*. Il gioco
  si cattura solo se è stato avviato **dopo** che l'autoload è stato aggiunto
  (al primo caricamento del plugin): se le voci del gioco restano disattivate
  con il gioco aperto, fermalo e riavvialo. Un gioco senza finestra
  (`--headless`) non produce immagini. Le verifiche a schermo delle catture
  non sono state completate (vedi `docs/manual-test.md`).
- **Verifiche a schermo non completate.** Il plugin è stato usato su macOS durante lo
  sviluppo, ma le verifiche a mano di [`manual-test.md`](manual-test.md) non
  sono state completate. Su Windows non è stato provato. I test automatici coprono
  solo la logica che non ha bisogno dell'interfaccia.
- **Voci di menu a parole.** Le singole voci dei menu (per esempio *Project →
  Tools*) non vengono evidenziate: il tutorial le descrive a parole. Solo i
  titoli dei menu *Scene* e *Project* hanno un'evidenziazione.
- **macOS con la barra dei menu di sistema.** Se Godot usa il menu globale in
  cima allo schermo, i titoli dei menu non sono dentro la finestra: il plugin
  lo rileva e non propone al modello le evidenziazioni `menu.scene` e
  `menu.project`, quindi le spiegazioni descrivono il menu a parole e le
  evidenziazioni ripartono dentro la finestra che si apre.
- **Gioco avviato.** Un passo «avvia il gioco» si chiude solo se il gioco
  viene avviato dopo che il passo è comparso: se era rimasto aperto da prima,
  va fermato e avviato di nuovo.
- **Bersagli fuori vista.** Un nodo o un file in un ramo chiuso dell'albero, o
  una riga fuori dall'area visibile, non si può evidenziare: il passo mostra
  solo il testo.
- **Esplorazione «Cos'è questo?».** Con l'interruttore attivo il click su un
  elemento dell'editor non fa l'azione ma apre un fumetto che spiega cosa fa.
  Se l'elemento è proprio un controllo del catalogo la descrizione compare
  subito, senza chiamare il modello; per tutti gli altri (anche quelli dentro un
  pannello del catalogo, come il campo *Filter Nodes* del pannello Scene) la
  spiegazione la dà il modello, quindi servono API key e consenso (si apre la
  finestra che manca). *Approfondisci* chiede sempre al modello. Al modello vanno
  la classe del controllo, il suo testo (al massimo 200 caratteri), il
  tooltip, le classi dei contenitori e il pannello del catalogo che lo
  contiene; il contenuto dei campi di testo e degli script non viene mai
  inviato. Limiti: copre solo la finestra principale dell'editor, non le
  finestre di dialogo, i pannelli o l'editor di script staccati in una
  finestra a parte, né la barra dei menu di sistema di macOS. Il click destro
  e quello centrale sono ignorati, ma la rotellina passa all'editor (scorre e
  può cambiare il valore di un campo numerico o di un menu a tendina sotto il
  puntatore) e anche le scorciatoie da tastiera restano attive (per esempio
  `Ctrl+S`/`Cmd+S` salva la scena); `Esc` spegne la modalità.
- **Solo GDScript, solo Godot 4.** Non copre C#, visual scripting né Godot 3.
- Il plugin parla inglese e italiano; i nomi dell'interfaccia di Godot restano
  in inglese. Le finestre per scegliere un file sono dell'editor e seguono la sua
  lingua.
- **I fornitori diversi da Anthropic non sono stati provati.** I loro parametri vengono
  dalla documentazione; per Gemini il parametro del limite di uscita non è verificato
  nemmeno lì (vedi [Fornitori](#fornitori)).

## Per chi sviluppa

I test automatici usano GUT 9.5.0, già incluso in `addons/gut/`. Serve solo a
chi sviluppa il plugin, non a chi lo usa. Da macOS, dalla cartella del
progetto (il primo comando importa il progetto: senza, su un clone pulito i test non
partono):

```sh
GODOT="$(ls -d /Applications/Godot*.app | head -1)/Contents/MacOS/Godot"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit
```

**GUT esce con 0 anche senza aver eseguito test** o se uno script non compila: non
fidarti del codice di uscita, controlla che l'output dica `All tests passed!` con il
numero di test che ti aspetti e nessuno `SCRIPT ERROR`.

Il *doctor* controlla quali bersagli del catalogo vengono trovati nella tua
versione di Godot. Dall'editor: *Project → Tools → Tutor: doctor* (*Teacher: doctor* in inglese; scrive
nell'Output una riga `[doctor] <id>: found|missing` per id). Senza
interfaccia grafica:

```sh
GODOT_AI_TEACHER_DOCTOR=1 "$GODOT" --headless --path . -e
```

Il comando stampa il risultato ed esce. Per aprire l'editor con questo progetto:
`"$GODOT" --path . -e`.

Il progetto è nato da `docs/superpowers/specs/2026-12-11-godot-ai-tutor-design.md`.
Per contribuire (test, stile, traduzioni): [`CONTRIBUTING.md`](../CONTRIBUTING.md), in inglese.
