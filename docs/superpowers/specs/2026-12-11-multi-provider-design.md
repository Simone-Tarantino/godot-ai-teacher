# Godot AI Tutor — altri fornitori di modelli

**Perché:** l'utente vuole poter usare il tutor anche con chiavi API di OpenAI, DeepSeek, Gemini e z.ai, non solo Anthropic.

## Approcci considerati

- **A (scelto dall'utente):** un solo adattatore "compatibile OpenAI" (`/chat/completions`) con quattro preimpostazioni; Anthropic resta sul suo client nativo. Poco codice, un quinto fornitore è una riga di tabella.
- **B:** adattatore nativo per ogni fornitore. Quattro formati da mantenere senza vantaggi per il tutor.

## Decisioni dell'utente

- Fornitori: Anthropic (com'è), OpenAI, DeepSeek, Gemini, z.ai.
- **Cache condivisa tra fornitori e modelli:** la chiave di cache non contiene né fornitore né modello. Una risposta salvata viene riusata qualunque sia il modello attivo; una rigenerazione sovrascrive la voce con la risposta del modello usato in quel momento.

## Progetto (scelte mie, salvo dove indicato)

1. **Tabella fornitori** `ai/tutor_providers.gd` (`TutorProviders`): per ogni id (`anthropic`, `openai`, `deepseek`, `gemini`, `zai`) etichetta, nome dell'azienda (per il consenso), tipo (`anthropic` | `openai_compat`), URL HTTPS, segnaposto della chiave, modelli suggeriti, modalità JSON (`json_schema` dove il fornitore la accetta, altrimenti `json_object`), nome del parametro per il limite di token e suo valore. Valori **verificati sulla documentazione ufficiale** di ciascun fornitore; ciò che non si riesce a verificare va segnato nel README.
2. **Adattatore** `ai/openai_compat.gd`: `build_request` e `parse_response` statici, stesso contratto di ritorno di `ClaudeClient` (`{ok, data, error}`). In modalità `json_object` lo schema va aggiunto al prompt di sistema inviato (non a quello usato per la chiave di cache); le risposte con recinti ```json vanno ripulite. `finish_reason` `length` → risposta troppo lunga; `content_filter` o `refusal` valorizzato → rifiuto. Autenticazione `Authorization: Bearer`. La chiave non va mai stampata né scritta nei log.
3. **`ClaudeClient.ask`** sceglie l'adattatore dal fornitore attivo. La validazione e l'eventuale nuovo tentativo già presenti in `TutorAI` coprono le risposte non conformi: non duplicarli; se per i fornitori senza schema garantito non c'è un nuovo tentativo, aggiungerne uno solo.
4. **Chiave di cache:** `[versione, system, user, schema]` calcolata sugli ingressi canonici (prima dell'adattamento per fornitore). `key_for`, `remember`, `forget`, `recall` e la chiave "explain-override" restano coerenti.
5. **Impostazioni** (`TutorSettings`): fornitore attivo; chiave, modello e consenso **per fornitore**. Per Anthropic restano i nomi attuali (`api_key`, `model`, `consent`) così chi ha già configurato non perde nulla.
6. **Finestra Impostazioni:** menu *Fornitore*; cambiandolo, i campi chiave / modello / consenso mostrano i valori di quel fornitore (le modifiche agli altri restano in memoria fino a *Salva*). Modello: campo libero più menu dei suggeriti che lo riempie. La casella di consenso nomina l'azienda del fornitore scelto.
7. **Consenso:** richiesto separatamente per ogni fornitore; la finestra di consenso nomina l'azienda. `TutorFlow` continua a ricevere `{api_key, consent}` del fornitore attivo.
8. **Testi:** i messaggi d'errore e le etichette che dicono "Claude" in senso generico diventano neutri ("il modello") o nominano il fornitore attivo.
9. **Test:** nuovi test GUT per tabella, adattatore (richiesta e risposte finte: ok, 401, 429, 5xx, length, rifiuto, JSON con recinti, JSON non valido), cache condivisa tra modelli/fornitori, sovrascrittura in rigenerazione, impostazioni per fornitore nella finestra. Nessuna chiamata di rete nei test.
10. **Documentazione:** README e `docs/manual-test.md` aggiornati (nuove caselle per ogni fornitore, da provare a mano con chiavi reali).

## Non obiettivi

- Streaming, strumenti, immagini; URL personalizzati liberi; scelta automatica del fornitore.
