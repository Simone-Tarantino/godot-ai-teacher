# Godot AI Teacher

[English](README.md) · **Italiano**

Impara Godot facendo. Scrivi cosa vuoi realizzare e questo plugin per Godot lo
trasforma in un tutorial passo passo, dentro l'editor.

![Il plugin evidenzia il prossimo controllo da premere e va avanti quando il passo è fatto](docs/images/demo.gif)

- **Ti mostra dove premere.** Ogni passo evidenzia il controllo giusto nell'editor.
- **Controlla il tuo progetto vero.** Un passo si chiude quando l'hai fatto davvero.
- **Non fa mai il lavoro al posto tuo.** Spiega, dà suggerimenti e rilegge il tuo
  codice. A scriverlo sei tu.
- **Risponde alle domande.** Su Godot o sul tuo progetto, anche con screenshot.
- **Parla italiano e inglese.**

| I passi di codice spiegano l'obiettivo, non il codice | Chiedi quello che vuoi al tutor |
|---|---|
| ![Un passo di codice con il perché e le azioni da fare](docs/images/code-step.png) | ![Una risposta con link che evidenziano parti dell'editor](docs/images/ask-the-teacher.png) |

*Immagini riprese nel plugin vero, in inglese e con testi di esempio: i tuoi li scrive il
modello AI.*

> **Sperimentale.** Finora usato solo su macOS con Anthropic. Windows e gli altri
> fornitori non sono stati provati. [Limiti noti](docs/guide.it.md#limiti-noti)

## Installazione

Servono **Godot 4.5 o più recente** (provato fino alla 4.8), con l'editor in
inglese, e una **API key** di Anthropic, OpenAI, DeepSeek, Google Gemini o Z.ai. Il fornitore ti fa pagare ciò che usi.

1. Scarica lo zip dalle [Release](https://github.com/Simone-Tarantino/godot-ai-teacher/releases)
   ed estrailo nella cartella del tuo progetto.
2. Abilita *Godot AI Teacher* in *Project → Project Settings → Plugins*.
3. Nel pannello *Tutor*, a destra, apri *Impostazioni* e incolla la tua API key. Se il
   sistema non è in italiano il pannello si chiama *Teacher*: la lingua si cambia lì.
4. Scrivi cosa vuoi realizzare, per esempio `un personaggio 2D che posso muovere`, e premi
   *Crea tutorial*.

Bloccato su un passo? Usa *Suggerimento*, *L'ho fatto diversamente* o *Salta passo*. `Esc`
nasconde un'evidenziazione.

## Cosa viene inviato al fornitore

Per aiutarti, il plugin invia **parti del tuo progetto** al fornitore AI che scegli:
l'albero della scena, i nomi dei file, gli script e, quando chiedi una soluzione, anche
altri file di testo. Gli screenshot partono solo se li alleghi. Quando crei un tutorial invia
anche i concetti imparati in quelli precedenti, **anche di altri tuoi progetti**; puoi
cancellarli in *Impostazioni*. Prima ti chiede il consenso.

La API key è salvata **in chiaro** nelle impostazioni dell'editor di Godot, mai nel
progetto. Non condividere quel file.

[Vedi di preciso cosa viene inviato, e quando](docs/guide.it.md#cosa-viene-inviato-al-fornitore)

## Per saperne di più

- [Guida completa](docs/guide.it.md): tutte le funzioni, i modelli, la cache, i limiti.
- [Contribuire](CONTRIBUTING.md) (in inglese): test, stile, aggiungere una lingua.
- [Segnala un problema](https://github.com/Simone-Tarantino/godot-ai-teacher/issues)

Per togliere il plugin, disattivalo in *Plugins* **prima** di cancellarne la cartella.

## Licenza

[MIT](LICENSE). La libreria dei test inclusa, GUT, ha
[la sua licenza](addons/gut/LICENSE.md).
