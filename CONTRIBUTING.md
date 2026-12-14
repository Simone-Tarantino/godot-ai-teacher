# Contributing

Thanks for helping. Open an issue before a large change, so we can agree on it
first. Reports from real use are especially welcome: the plugin was used on macOS
during development, but the on-screen checks in
[`docs/manual-test.md`](docs/manual-test.md) (in Italian) have not been completed.
Windows and the providers other than Anthropic are untried.

## Run the tests

You need Godot 4.5 or newer (tested with 4.5 to 4.8). The tests use GUT, already in `addons/gut/`; they make no
network calls and need no API key. From the project folder (`godot` is your
Godot executable):

```sh
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit
```

Run the import again after adding a script with a `class_name`. GUT exits with 0
even when it ran no tests or a test script does not compile, so check that the output says
`All tests passed!`, that the number of scripts matches the files in
`tests/unit/`, and that there is no `SCRIPT ERROR`.

Also check that the editor loads the plugin without errors:

```sh
godot --headless --path . -e --quit
```

The editor may rewrite `project.godot`; leave those changes out of your commit.

## Style

- Follow the code around yours: typed GDScript, tabs, short functions, a `##`
  comment at the top of each file saying what it is for.
- The plugin never does the learner's work: it does not edit scenes or scripts
  and does not reveal a solution nobody asked for.
- Everything that comes from the model is untrusted: escape it before showing it.
- Never print or log API keys or request bodies.
- No lambdas or `Callable`s in `static var`: they crash Godot on exit.
- Add a test for every change in behavior.

## Texts and languages

Texts in the code are in Italian and work as translation keys. Keep the constant
in Italian and translate it where it is shown:

```gdscript
label.text = TutorLang.t(TITLE)
tooltip.text = TutorLang.t("Passo %d di %d") % [index, total]
error_label.text = TutorLang.message("Richiesta rifiutata: %s", [reason])
```

Use `message` for a composed text that stays on screen: the plugin can then
rewrite it when the language changes. Every view has a `retranslate()` that
redraws its texts. In the instructions for the model, plugin labels and sample
texts go between `⟦` and `⟧`.

You don't speak Italian? Write the new text as best you can and say so in the
pull request. For an English wording fix, edit the values in
`addons/godot_ai_teacher/core/tutor_lang_en.gd`.

### Add a language

1. Copy `addons/godot_ai_teacher/core/tutor_lang_en.gd` to `tutor_lang_<code>.gd`,
   change its `class_name` and translate the values of `TABLE` and `PLURALS`.
   Leave the keys as they are, and keep `%s` and `%d` in the same order.
2. In `addons/godot_ai_teacher/core/tutor_lang.gd` add the language to `LANGUAGES`
   (its own name, and how to name it to the model, in Italian), `TABLES` and
   `PLURALS`.
3. Run the import, then the tests. `tests/unit/test_tutor_lang.gd` reads the
   source code and fails for every missing text, wrong placeholder or leftover
   translation.

The new language then appears in *Settings*. Update the test that lists the
available languages.

## License

By contributing you agree that your work is released under the
[MIT License](LICENSE).
