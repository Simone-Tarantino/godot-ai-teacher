# Godot AI Teacher

**English** · [Italiano](README.it.md)

Learn Godot by doing. Type what you want to make, and this Godot plugin turns it
into a step-by-step tutorial inside the editor.

![The plugin highlights the next control to click, and moves on when the step is done](docs/images/demo.gif)

- **Shows you where to click.** Each step highlights the right control in the editor.
- **Checks your real project.** A step closes when you have actually done it.
- **Never does the work for you.** It explains, gives hints and reviews your code. You
  write it.
- **Answers questions.** Ask about Godot or your project, with screenshots if you like.
- **Speaks English and Italian.**

| Code steps explain the goal, not the code | Ask the teacher anything |
|---|---|
| ![A code step with the reason and the actions to do](docs/images/code-step.png) | ![An answer with links that highlight parts of the editor](docs/images/ask-the-teacher.png) |

*Images recorded in the real plugin with sample texts; yours are written by the AI model.*

> **Experimental.** Used only on macOS with Anthropic so far. Windows and the other
> providers are untested. [Known limits](docs/guide.md#known-limits)

## Install

You need **Godot 4.5 or newer** (tested up to 4.8), with the editor in English,
and an **API key** from Anthropic, OpenAI, DeepSeek, Google Gemini or Z.ai. The provider bills you for what you use.

1. Download the zip from [Releases](https://github.com/Simone-Tarantino/godot-ai-teacher/releases)
   and extract it into your project folder.
2. Enable *Godot AI Teacher* in *Project → Project Settings → Plugins*.
3. In the *Teacher* dock, on the right, open *Settings* and paste your API key.
4. Type what you want to make, such as `a 2D character I can move`, and press
   *Create tutorial*.

Stuck on a step? Use *Hint*, *I did it differently* or *Skip step*. `Esc` hides a highlight.

## What is sent to the provider

To help you, the plugin sends **parts of your project** to the AI provider you choose:
the scene tree, file names, scripts and, when you ask for a solution, other text files
too. Screenshots are sent only if you attach them. When you create a tutorial it also sends
the concepts you learned in earlier ones, **from your other projects too**; you can erase them
in *Settings*. It asks for your permission first.

Your API key is stored **in plain text** in Godot's editor settings, never in your
project. Don't share that file.

[See exactly what is sent, and when](docs/guide.md#what-is-sent-to-the-provider)

## Learn more

- [Full guide](docs/guide.md): every feature, the models, the cache, the limits.
- [Contributing](CONTRIBUTING.md): tests, style, adding a language.
- [Report a problem](https://github.com/Simone-Tarantino/godot-ai-teacher/issues)

To remove the plugin, disable it in *Plugins* **before** deleting its folder.

## License

[MIT](LICENSE). The bundled test library, GUT, has
[its own license](addons/gut/LICENSE.md).
