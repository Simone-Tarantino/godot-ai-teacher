# Godot AI Teacher: nuovo nome e lingua inglese

## Perché
Il plugin sta per diventare un repository pubblico su GitHub. Il nome diventa
«Godot AI Teacher» e chi non sa l'italiano deve poterlo usare tutto.

## Nome
- Nome visibile: `Godot AI Teacher`. Cartella: `addons/godot_ai_teacher/`
  (con `git mv`, `.uid` compresi). Repository: `godot-ai-teacher`.
- Cambiano anche: prefisso EditorSettings `godot_ai_teacher/`, cartella dati
  `.godot_ai_teacher/`, file di cache, variabile `GODOT_AI_TEACHER_DOCTOR`,
  percorso dell'autoload, `project.godot`, `.gitignore`.
- `.gitignore` continua a escludere anche `.godot_ai_tutor/`, e aggiunge
  `.superpowers/`.
- Restano: classi `Tutor*`, autoload `TutorGameProbe`, id dei target. Sono nomi
  interni.
- Nessuna migrazione nel codice dai vecchi percorsi: non c'è mai stata una
  versione pubblica.
- I documenti storici in `docs/superpowers/` non si riscrivono.

## Lingua
- Impostazione `godot_ai_teacher/language`: `auto` (predefinita), `en`, `it`, nella
  finestra Impostazioni. `auto` = italiano se il sistema è in italiano,
  altrimenti inglese. La scelta vale subito, senza riavviare l'editor e senza
  perdere il tutorial in corso.
- I testi italiani nel codice restano la chiave; una tabella dà l'inglese.
  Un testo senza traduzione ricade sull'italiano, e un test fallisce se ne
  manca uno. I segnaposto (`%s`, `%d`) devono coincidere, e un test lo verifica.
- Tutto ciò che la persona legge è tradotto: etichette, tooltip, finestre,
  consenso, errori, verifiche dei passi, avvisi, documenti esportati, date.
- In inglese il pannello si chiama «Teacher» e il pulsante «Ask the teacher»;
  in italiano restano «Tutor» e «Chiedi al tutor».
- Il modello risponde nella lingua scelta (tutorial, spiegazioni, chat,
  riepiloghi). Le istruzioni al modello possono restare in italiano, ma ogni
  indicazione sulla lingua di risposta, ogni etichetta citata del plugin e ogni
  esempio di testo da mostrare segue la lingua scelta.
- La cache non deve mai servire una risposta nella lingua sbagliata.
- Un tutorial o una chat già salvati restano nella lingua in cui sono nati.

## Documenti e licenza
- `README.md` in inglese, completo; `README.it.md` in italiano; link reciproci.
- `LICENSE` MIT, `Copyright (c) 2026 Simone Tarantino`, anche dentro
  `addons/godot_ai_teacher/`. `CONTRIBUTING.md` breve in inglese (test, stile, come
  aggiungere una lingua). `author` in `plugin.cfg`.
- Lo stato è sperimentale: cosa non è stato provato va detto nel README.
