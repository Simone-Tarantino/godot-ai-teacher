# Godot AI Teacher: the full guide

**English** · [Italiano](guide.it.md) · [Back to the README](../README.md)

Every detail about the plugin. To install it and start, the
[README](../README.md) is enough.

## What it doesn't do

You always do the work. The plugin:

- doesn't create or change scenes or scripts, and the only project setting it
  touches is its own autoload line (see below);
- has no buttons that insert code for you;
- doesn't close a step you haven't really done (unless you choose *Skip step*,
  *I've seen it* or *I did it differently*);
- doesn't show the solution of a code step unless you ask for it.

It writes only three things in your project:

- the tutorial's progress, in `.godot_ai_teacher/progress.json` (with a
  `.gdignore` file in the same folder), deleted when the tutorial ends;
- the chats of [Ask the teacher](#ask-the-teacher-questions-and-attachments), one
  JSON file each in `.godot_ai_teacher/chats/` (50 at most; never images or API
  keys). The folder contains a `.gitignore` that excludes everything and a
  `.gdignore`, so chats end up neither in your repository nor in Godot's
  FileSystem dock;
- an autoload line in `project.godot`, `TutorGameProbe`, added when the editor
  loads the plugin (if missing) and removed when you disable the plugin. It
  captures the game for the attachments of
  [Ask the teacher](#ask-the-teacher-questions-and-attachments). The script does
  nothing in an exported game or one run outside the editor. Like any autoload,
  it becomes the first child of `/root` in the game (before the main scene): keep
  that in mind if your code counts or iterates over the children of `/root`. If
  one of your autoloads is already called `TutorGameProbe`, the plugin leaves it
  alone and game capture is unavailable (the menu says so). To remove the plugin,
  **disable it first** in *Project Settings → Plugins*, and only then delete the
  `addons/godot_ai_teacher` folder: otherwise `project.godot` keeps an autoload
  that points to a missing file, and the game reports an error when it starts.

The documents from [Exporting a step or the tutorial](#exporting-a-step-or-the-tutorial)
are written only when you ask, where you choose.

Outside the project it keeps a cache of the model's answers (see
[Answer cache](#answer-cache)) and the concepts you learned (see
[What the teacher remembers](#what-the-teacher-remembers)).

## Requirements

- Godot 4.5, 4.6, 4.7 or 4.8 (tested on macOS with 4.5.1, 4.6.3, 4.7.2 and 4.8).
- The editor in English (*Editor → Editor Settings → Interface → Editor → Editor
  Language*). Tutorials use the English interface names, and the plugin looks for
  the controls to highlight in that interface. With another language the dock
  shows a warning and some highlights may be missing.
- An API key from one of the supported providers (Anthropic, the default, or
  OpenAI, DeepSeek, Google Gemini, Z.ai). Usage is billed by the provider: you
  pay for the requests.

## Installation

1. Copy the `addons/godot_ai_teacher/` folder into your project's `addons/`
   folder.
2. In Godot open *Project → Project Settings → Plugins* and enable *Godot AI
   Teacher*.
3. The *Teacher* dock appears in the right column of the editor (bottom slot). If
   your system is in Italian it is called *Tutor*: see [Language](#language).

With any other Godot version the dock warns you: "This plugin was tested with
Godot 4.5 to 4.8: in this version some highlights may be missing." Godot changes
the editor's internal structure between versions, and the highlights depend on it.

## Where to put the API key

In the *Teacher* dock press *Settings*. In the window:

- *Language*: see [Language](#language);
- *Provider*: Anthropic (Claude, the default), OpenAI, DeepSeek, Google (Gemini)
  or Z.ai (GLM). When you change it, the fields below show that provider's
  values: each one has its own key, model and permission. Changes to one provider
  stay in memory while you look at another, and *Save* stores them all together.
  The teacher uses the provider selected when you save;
- *API key*: paste the key of the selected provider;
- *Model*: a free text field, plus the *Suggested* menu, which fills it with the
  models recommended for that provider (see [Providers](#providers)). For
  Anthropic: `claude-opus-5-5` (default), `claude-sonnet-5-5` or
  `claude-haiku-5-5`. Left empty, it means the first suggested one;
- *Level*: *New to programming* (default) or *I can already program*. It tunes
  the explanations;
- *Allow sending to Anthropic: …* (or *to OpenAI*, *to DeepSeek*, *to Google*,
  *to Z.ai*): shows whether you gave that provider permission (see below); uncheck
  it to withdraw it.

**The API key is stored in plain text**, not encrypted, in the editor's settings file
on your computer, `editor_settings-4.x.tres`, where `4.x` is your Godot version (on macOS in
`~/Library/Application Support/Godot/`, on Linux usually in `~/.config/godot/`, on
Windows in `%APPDATA%\Godot\`). Anyone who can read that file can read the key: don't
share it, don't attach it to bug reports, and don't sync it (cloud folders, dotfiles
repositories).

The names in that file are, for Anthropic,
`godot_ai_teacher/api_key`, for the others `godot_ai_teacher/<provider>/api_key`
(`openai`, `deepseek`, `gemini`, `zai`); the active provider is
`godot_ai_teacher/provider`. Key and permission belong to the editor installation,
not to a single project: they apply to every project where you enable the plugin
with the same editor. The key is never written to project files, so it doesn't end
up in your repository. Don't write it in scripts or project files yourself.

If you use git in your project, add `.godot_ai_teacher/` to `.gitignore`: it is the
tutorial's progress and doesn't belong in the repository (the chats in
`.godot_ai_teacher/chats/` are already excluded by the `.gitignore` the plugin puts
in their folder).

## Language

The plugin speaks English and Italian. In *Settings*, the first item, *Language*,
has three choices: *Automatic (system language)*, the default, which means Italian
if your system is in Italian and English otherwise; *English*; *Italiano*.

The choice applies to the plugin's interface, to exported documents and to what the
model writes. It takes effect as soon as you save, without restarting and without
losing the current tutorial. What the model has already written (steps, chats,
explanations) stays in its original language, and a request already in progress
finishes in the language it started in. The names of Godot's docks and menus always
stay in English.

Godot registers a dock's name when the dock is added, so when the language changes the
plugin removes its dock and adds it back in the same place, with the same contents. If
the dock is floating or closed at that moment the plugin leaves it alone: the window's
title and the entry in the editor's dock menu keep the old name until you dock it again
or restart the editor.

To add a language, see [`CONTRIBUTING.md`](../CONTRIBUTING.md).

## Providers

Anthropic uses its native API (Messages). The other four go through a single
adapter for the "OpenAI-compatible" `/chat/completions` endpoint, with
`Authorization: Bearer <key>` authentication. Values checked against the official
documentation on 11 December 2026; model names change often: if a suggested model
no longer exists, type another one in the *Model* field.

| Provider | Endpoint | Suggested models (the first is the default) | JSON format | Output limit |
|---|---|---|---|---|
| Anthropic | `https://api.anthropic.com/v1/messages` | `claude-opus-5-5`, `claude-sonnet-5-5`, `claude-haiku-5-5` | enforced JSON schema | `max_tokens` 16000 |
| OpenAI | `https://api.openai.com/v1/chat/completions` | `gpt-6.2-sol`, `gpt-6.2-astra`, `gpt-6.1-terra` | `json_schema` (strict) | `max_completion_tokens` 32000 |
| DeepSeek | `https://api.deepseek.com/chat/completions` | `deepseek-v4-pro`, `deepseek-flash` | `json_object` + schema in the prompt | `max_tokens` 32000 |
| Google Gemini | `https://generativelanguage.googleapis.com/v1beta/openai/chat/completions` | `gemini-3.8-flash`, `gemini-4-hydrogen`, `gemini-3.1-pro-preview` | `json_schema` (strict) | `max_tokens` 32000 |
| Z.ai | `https://api.z.ai/api/paas/v4/chat/completions` | `glm-5.4`, `glm-5.3`, `glm-5.3-flash` | `json_object` + schema in the prompt | `max_tokens` 32000 |

**Effort per request.** The level you choose (*Low*, *Medium*, *High*) goes to the
provider in these parameters:

| Provider | Effort parameter |
|---|---|
| Anthropic | `output_config.effort` |
| OpenAI | `reasoning_effort` |
| Google Gemini | `reasoning_effort` |
| DeepSeek | none: the *Effort* menu stays visible but disabled, with the tooltip "This provider doesn't let you choose the effort." |
| Z.ai | none: like DeepSeek |

The chosen level is saved in the tutorial anyway, so it applies if you change provider
later. If you type a model that rejects the parameter (an HTTP 400 answer), the plugin
silently sends the request once more without the effort. The `reasoning_effort` parameter
of OpenAI and Gemini hasn't been tried with real keys yet (see `docs/manual-test.md`).
The provider may still charge for a request you stopped with *Cancel*.

Notes and checks:

- **OpenAI**: `max_tokens` is deprecated and reasoning models don't accept it, so
  the plugin uses `max_completion_tokens` (reasoning tokens count toward the
  limit). The plugin's schemas already meet the `strict` constraints (all fields
  required, `additionalProperties: false`). A refusal arrives in
  `message.refusal`.
- **DeepSeek**: `response_format` accepts only `text` and `json_object`, so the
  schema goes in the system prompt (which contains the word "JSON", as JSON mode
  requires). If the model produces invalid JSON the API may return an empty text:
  the plugin asks once more.
- **Gemini**: the OpenAI compatibility page shows structured output only through
  the helpers of the OpenAI libraries (which send `response_format: json_schema`):
  the `json_schema` type is inferred from those examples, not stated explicitly.
  The name of the limit parameter is **not verified** on Gemini's page:
  `max_tokens` is listed as supported in Vertex AI's OpenAI compatibility
  documentation. Reasoning can't be turned off on Gemini 3 and 4 models and counts
  toward the limit.
- **Z.ai**: `response_format` accepts `text` and `json_object`, and only with the
  GLM-5.4, GLM-5.3 and GLM-5.3-Flash series (which is why those are suggested).
  Maximum output 128K tokens. The `sensitive` stop reason counts as a refusal.

### Which models read images

The attachments of [Ask the teacher](#ask-the-teacher-questions-and-attachments)
reach the model as base64 JPEG images: for Anthropic as `image` blocks with
`source.type: base64`; for the others as `image_url` parts with a data URL
(`data:image/jpeg;base64,…`) in the user message, before the text. Checked against
the official documentation on 11 December 2026:

| Provider | Reads images | Source |
|---|---|---|
| Anthropic | yes, all three suggested models | [Vision](https://platform.claude.com/docs/en/build-with-claude/vision): up to 100/600 images per request, 8000×8000 px and 10 MB (base64) per image; above 20 images per request it's best to stay under 3000 px per side |
| OpenAI | yes, all three suggested models | [Models](https://developers.openai.com/api/docs/models) ("All latest OpenAI models support text and image input"); [Images and vision](https://developers.openai.com/api/docs/guides/images-vision): up to 1500 images and 512 MB per request |
| DeepSeek | only `deepseek-flash`; **not** `deepseek-v4-pro` (the default) | [Models & pricing](https://api-docs.deepseek.com/quick_start/pricing/) (*Vision* row); [Chat completion](https://api-docs.deepseek.com/api/create-chat-completion/): `image_url` with a URL or a base64 data URL |
| Gemini | yes, all three suggested models | [OpenAI compatibility](https://aistudio.google.com/docs/openai) (`image_url` example with a data URL); [Image understanding](https://aistudio.google.com/docs/image-understanding): "All Gemini model versions are multimodal", requests with inline images up to 20 MB |
| Z.ai | `glm-5.4` and `glm-5.3-flash`; **not** `glm-5.3` | [Chat completion](https://docs.z.ai/api-reference/llm/chat-completion.md) (multimodal content only for the GLM-5.4 and GLM-5.3-Flash series; 5 MB and 6000×6000 px per image, jpg/png); [GLM-5.3](https://docs.z.ai/guides/llm/glm-5.3.md) "text-only inputs" |

With a model that can't read images the *Attach* button is disabled and its tooltip
says why. With a model typed by hand that isn't in the table the button stays
enabled: if the provider rejects the images, the dock shows its error. Not verified:
for Gemini, the maximum number of images through the OpenAI-compatible endpoint (the
page gives 3600 files per request for the native API); for Z.ai and DeepSeek, a
maximum number of images per request (not stated). To be safe, a question carries
at most 50 images (5 attachments, 10 frames per video), each with a long side of at
most 1568 px (1024 for frames), as JPEG: that is below every documented limit,
including Gemini's 20 MB cap.

With the providers in `json_object` mode (DeepSeek and Z.ai) the schema isn't
guaranteed: unreadable JSON is asked for once more; an answer that is readable but
has the wrong shape goes through the usual validation (and the usual retry).
Answers wrapped in ```` ```json ```` and ```` ``` ```` are cleaned up.

## What is sent to the provider

Requests go from your computer to the active provider's endpoint (see
[Providers](#providers); for Anthropic `https://api.anthropic.com`), with your key.
What they contain depends on the action, not on the provider. These are all the
requests the plugin makes:

- **In every request.** The plugin's fixed instructions, with your level, the language
  of the answers, the catalog of editor controls and whether the menu bar is the macOS
  one. If an answer isn't valid, the same request is sent once more, with the wrong
  answer and what was wrong with it.
- **Creating the tutorial, preparing a step, revising the outline.** Your request (only
  when creating), then the outline (title, and each step's title and what you learn) and
  the status of every step, plus a *light view* of the project: the open scene (its path
  and its tree, with name, type, script, groups and signal connections of each node), the input actions you defined
  (not the `ui_*` ones; only the name and how many keys they have), the list of paths of
  all project files, the active workspace, the selected nodes and whether you have run
  the game. The contents of those files are not sent. These requests also start by
  themselves: the next step is prepared when one closes, and the outline may be revised
  after a step is skipped or done differently.
- **Concepts you already learned.** Only when creating a tutorial: the "What you'll learn"
  sentences of the steps you completed in the past, **in other projects too** (at most 60).
  See [What the teacher remembers](#what-the-teacher-remembers).
- ***Suggest a challenge* and its *Check*.** Only if you press them: the outline with the
  status of the steps and the previous challenge (to suggest one), or the challenge (to check
  it), plus the project with its scripts, as for a code review.
- ***Regenerate* in the step card.** The outline, the current step (its texts, check,
  highlights and code data), your comment and the light view of the project, so the
  scene tree and the file paths too. Not the contents of the files.
- **"What's this?".** Nothing is sent for a catalog control's built-in description. For
  the other controls, and for *Tell me more*: the control's class, its text (at most 200
  characters), its tooltip, the classes of up to 6 containers, and the catalog id of the
  control or the dock that contains it, with its description. *Regenerate* in the bubble
  adds the earlier explanation and your comment. Nothing about the project is added, but
  a control's text or tooltip may contain names from it (for example a scene's tab). The
  contents of text fields and scripts are not sent.
- **Checking a code step, hints, *I did it differently*.** The current step and the
  light view, plus the text of the project's `.gd` scripts, within limits:
  - a script above 100,000 bytes is not sent;
  - scripts together don't exceed 250,000 bytes: those that would go over the total
    are left out. The code step's own script is read first, so it's never the one
    left out because of the total.
  With *I did it differently*, also what you type in the field.
- **Show solution.** The current step, the light view and the scripts as above, plus the contents of the project's other
  text files, so the answer can cover several files. Files with these extensions
  are sent: `gd`, `tscn`, `tres`, `godot`, `cfg`, `gdshader`, `json`, `txt`, `md`
  (so `project.godot` too). Each script is sent only once.
  - A text file above 100,000 bytes is not sent.
  - Scripts and other files together don't exceed 500,000 bytes: a file that would
    go over the total is left out; later files are sent if they still fit. Files
    are read in this order: folders first, then the files of each folder,
    alphabetically (scripts before other files).
  - A file is left out whole, never cut. The dock tells you which files weren't
    sent and why ("too large" or "over the total limit"), for checks and hints too.
  - Images, audio, 3D models and other non-text files are never sent (only their
    name appears in the list of paths).
- **Ask the teacher.** The question, the current step (if a tutorial is in progress)
  and the project with its scripts, as for checking a code step. If you attach
  images, those too (see below). From the second question of a chat, also the
  conversation so far (your questions and the teacher's answers, or their summary
  if the chat was compacted); the step and the project go only with the new
  question.
- **Compacting a chat** (with *Compact*, or by itself when the chat gets long). The
  older questions and answers, with the kind of their attachments but not the images, and
  the earlier summary if there is one. Nothing about the project.
- **Attachments.** Only those you add to a question: screenshots or short videos of
  the editor's main window (so everything visible in it, including the text of open
  scripts) or of the running game (for a cropped part only that part is sent, not
  the rest of the image), or a PNG/JPG image chosen from disk. A video is sent as
  frames 0.5 s apart. Attachments stay in memory only: they are never written to
  disk, to the progress, to saved chats, to the cache or to the Output panel, and
  they are cleared from the field when the answer arrives. A question's images
  still travel with the following questions of the same chat (at most 20 images per
  request, the oldest make room) until their turn is compacted or the chat is
  reopened from disk; from then on a note takes their place, such as "[attachments
  no longer available: 1 editor screenshot]". The same note replaces all older
  images if you have meanwhile chosen a model that can't read images. If a single
  question goes over 20 images (several videos), each video keeps frames spread
  over its whole length, and the text tells the model so.
- **Excluded.** The folders `addons` (so GUT and the plugin itself too), `.godot`,
  `.godot_ai_teacher`, `.godot_ai_tutor` (the plugin's former data folder) and `.git` are neither listed nor read. The `.import` and
  `.uid` files generated by Godot (and `.tmp` files) don't even appear in the list
  of paths.

**Permission.** The first time you press *Create tutorial* (or *Ask*) a window
appears: "To create tutorials and answer your questions, the contents of this
project (scenes, scripts, settings) and your conversations with the teacher (your
questions and its answers) are sent to Anthropic using your API key. When you create a
tutorial, the concepts you learned in earlier tutorials, including those from other
projects, are sent too. If you attach
screenshots or videos of the editor or the game, or images from disk, to a question,
those images are sent too. Do you want to continue?" (with another provider the
window names its company). Permission is separate for each provider: giving it to
Anthropic doesn't cover OpenAI. With *No, don't send* (or by closing the window)
nothing is sent. With *Continue* your choice is remembered in the editor settings
(`godot_ai_teacher/consent_v2` for Anthropic, `godot_ai_teacher/<provider>/consent_v2` for
the others); it is stored in the editor's settings file, not in the project, so it
applies to every project opened with this editor (the window says so).

If you gave permission with an earlier version, the plugin **asks you once more**: the old
one didn't mention concepts learned in other projects. Until you answer, nothing is sent and
steps don't close by themselves.

To **see or withdraw permission**: press *Settings* in the *Teacher* dock, choose the
provider and look at the *Allow sending to …* check box. When it's unchecked the
teacher sends nothing; at the next request it shows the permission window again.

The plugin never prints the key, the headers or the body of requests. What the
provider does with the data is governed by its terms: read them before using a
project with confidential content.

## What the teacher remembers

When you complete a step (done, done differently or seen, not skipped) the plugin remembers its
"What you'll learn" sentence. When you create the next tutorial it sends them to the model, which
can then recall concepts you have met instead of explaining them from scratch.

- **It belongs to you, not to the project**: concepts from one project reach the model while you
  work on another.
- Only those sentences are saved: no requests, code or paths. The model writes them, so a
  sentence may mention a name from your project.
- The last 60 are kept, in plain text, in `godot_ai_teacher_memory.json` in the editor's data
  folder, outside every project: on macOS `~/Library/Application Support/Godot/`, on Linux
  usually `~/.local/share/godot/`, on Windows `%APPDATA%\Godot\`.
- *Settings* shows how many there are; ***Forget everything*** deletes them at once.

## Answer cache

The model's answers are kept in a cache, so you don't pay twice for the same
question:

- **"What's this?"**: clicking the same control again (same class, text, tooltip and
  dock, same short explanation or *Tell me more*) shows the earlier explanation at
  once, without calling the model, even in another project.
- **Step details, *Check* on a code step, hints, solution, *I did it differently***:
  the question contains the state of the project or the text of the scripts, so the
  answer is reused only if nothing has changed (for example *Check* pressed twice on
  the same code, or the same step requested after reopening Godot). Any change, even
  a different selected node, gets a new answer.
- **Ask the teacher**: the first question of a chat, without attachments, is reused
  like the others (same question, same step, same project); the following questions
  (which carry the conversation) and compaction never read or write the cache. A
  question **with attachments never reads or writes the cache**: images don't end
  up in it.
- **Never reused**: the outline from *Create tutorial* (typing the same request again
  means you want another one), its revision after a step was skipped or done
  differently, and the rewording of a step. Errors, refusals and invalid answers
  aren't cached either, so *Retry* after one of them asks the model again.

**The effort is part of the key.** The same question asked with *Low* and with *High* has
two separate answers: an answer given with *Low* is never served to someone who chose
*High*. This changed the key (version 2 of the cache): **answers saved before this update
are no longer reused** and stay in the file until the limit or *Clear cache* removes them.

The cache is **shared between providers and models**: the key used to find an answer
contains neither. An answer from Claude is reused even after you switch to OpenAI,
and vice versa. To get a new "What's this?" explanation from the active model use
*Regenerate with a comment* in the bubble: it replaces the saved one. *Retry* doesn't
bypass the cache: it repeats the last action, and if an answer to the same question is
saved, even one from another model, it finds that one again. To get rid of saved answers
use *Clear cache*. Changing the level or the language does give new answers, because the
question changes.

**Where it is.** A single file, `godot_ai_teacher_responses.json`, in the Godot
editor's cache folder, shared by all projects and never inside a project: on macOS
`~/Library/Caches/Godot/`; on Linux usually `~/.cache/godot/`; on Windows usually
`%LOCALAPPDATA%\Godot\`. It is the folder where Godot keeps `editor_doc_cache-*.res`:
look for that file if the path doesn't match (for example with Godot in
*self-contained* mode).

**What it contains.** Only the model's answers, which may include the code of a
solution or the text of editor controls you clicked. Each answer is found by a
SHA-256 fingerprint of the question: the question's text, the project and the API
key are never written.

**Limits.** At most 400 answers and about 4 MB; beyond that, the least recently used
ones are removed. A single answer above 200 KB isn't kept. A damaged file counts as
an empty cache and is rewritten.

**Clearing it.** *Settings* in the *Teacher* dock shows how many answers there are and
has the *Clear cache* button. Or delete the file while the editor is closed. Clearing
also removes regenerated explanations (see below): catalog controls go back to their
built-in description.

## Icon buttons

In the editor many buttons of the dock and of the bubble are small icons from
Godot's theme: hover over an icon to read its name (tooltip). These stay written
out: the step's main action (*Check* / *I've seen it*, with a check mark in front),
*Create tutorial*, *Regenerate* next to the comment field, and the buttons no icon
would make clear (*I did it differently*, *Hint*, *Show solution*, and *Compact* in
the "Ask the teacher" window). Outside the editor, or if an icon is missing, every
button shows its text. Below, this guide uses the buttons' names, which are also
their tooltips.

| Icon | Action |
| --- | --- |
| "DOC" book (stays pressed while active) | *What's this?* |
| question mark in a circle (in the accent color when there's an answer to read) | *Ask the teacher*: opens its window |
| crossed-out eye | *Hide highlight* |
| eye | *Show highlight* |
| wrench and screwdriver | *Settings* |
| circular arrow | *Retry* (and, with text, *Regenerate*) |
| pencil | *Regenerate with a comment* |
| triangle with a bar (next frame) | *Skip step* |
| left / right arrow (at the top of the card) | *Previous step* / *Next step*: review closed steps |
| floppy disk | *Export*: in the card that step, in the Outline the whole tutorial |
| "i" in a circle | *Tell me more* (bubble) |
| cross | *Close* (bubble) |
| right / down arrow next to "Steps" | *Show all steps* / *Hide steps* |
| picture (below the question) | *Attach*: menu with screenshot, part of the screen and video of the editor and the game, image from disk |
| square (stop) | *Stop recording* (in the window; during an editor video also in the dock's toolbar) |
| arrows toward a line / arrows moving apart (in the window) | *Shrink to a bar* / *Expand the window* (when shrunk: a button with an icon and the word *Expand*) |
| sheet with a plus (in the window) | *New chat* |
| clock with an arrow (in the window) | *Saved chats*: menu to reopen one |
| trash can (in the window) | *Delete this chat* (asks for confirmation) |
| triangle / two bars (in a video preview) | *Play* / *Pause* |
| cross (on a thumbnail) | *Remove attachment* |

## How the texts are written

The model's texts are made to be scanned in a few seconds, not read as a wall of
text, with people with ADHD in mind too: short sentences, one idea per sentence, the
most important thing first, short bullet lists, and **bold** only for the few words
you shouldn't miss (the control to click, the new term). The "What's this?" bubble
shows a title, one sentence on what the control is for, 2-4 points and, when
available, "Try it:" with something to try right away; "Why" has at most three
sentences, one per line; the actions in "What to do" are short and numbered. Hints,
*Check* results and judgments start with the point in one sentence, followed by a few
bullets. The plugin checks the shape and length of answers: one that is too long is
asked for again and isn't cached. The model can't insert its own formatting (links,
images, colors): every square bracket in its text is shown as is. Solution code stays
code, in a monospaced font.

## Regenerating an explanation with a comment

If an explanation isn't clear you can ask for another one, saying (if you like) what
you didn't understand. The comment is optional (empty means "explain it another
way"), at most 300 characters, and goes to the model as data together with the
earlier explanation: the model reads it as a request for clearer words, not as
instructions. If your comment asks for the code or the solution, the answer points
you to *Hint* and *Show solution*. Like every call, it needs an API key and
permission.

- **In the "What's this?" bubble**: the small icon button next to *Tell me more* and
  *Close* ("Regenerate with a comment") opens the field "What isn't clear?
  (optional)"; *Regenerate* or `Enter` asks for the new explanation, `Esc` closes the
  field without leaving the mode. If the request fails the earlier explanation comes
  back, with the error below and your comment still in the field so you can retry. A
  regenerated explanation replaces the remembered one in the answer cache: for a
  control explained by the model, under the same question as the normal click (or as
  *Tell me more*, if it was that one); for a catalog control, as a replacement for its
  built-in description (one per control, level and language). Clicking the same
  control again shows the new text at once. A failed regeneration is never remembered.
- **In the step card**: the icon button next to "Why" opens the same field;
  *Regenerate* asks the model to reword only "Why" and "What to do", under the same
  rules as the step (no code or algorithm in code steps). The step's type, check,
  highlights and code data stay identical, so the step checks the same thing.
  Feedback, hints and highlights stay as they are. The new text is saved in the
  tutorial's progress (not in the cache, and every request is new). If it fails, the
  earlier text stays and *Retry* repeats the rewording.

## Ask the teacher (questions and attachments)

The toolbar at the top of the dock has, in order: *What's this?*, **Ask the teacher**,
a separator, the highlight toggle, a separator and *Settings*. The *Ask the teacher*
icon opens a **separate window** (or brings it to the front) with a field for a free
question about Godot, your project or what you see; the dock is left entirely to the
tutorial. It is always available, with or without a tutorial in progress, even while
the teacher prepares a step. It is a **chat**: you can reply to the answer and ask
more, and the teacher remembers what you've said so far. Type at the bottom and press
*Ask* or `Enter` (`Shift+Enter` for a new line). The question enters the conversation
at once (with thumbnails of its attachments) and "The teacher is thinking…" appears
below it, while the field is free again; if the turn fails, the question goes back to
the field with its attachments (what you typed meanwhile stays below it) and the error
is shown underneath. Messages appear in order, the latest at the bottom; the view
scrolls down when one arrives, but stays put if you are rereading an older answer. The
answer appears in a card that looks like the step card (caption "TEACHER'S ANSWER",
title, one sentence, a few points and "Try it:" in a single box with an accent
border). It doesn't change the tutorial or do the work for you: if you ask for a
step's code, it points you to *Hint* and *Show solution*.

**Effort and Cancel.** Next to *Ask* is the *Effort* menu (*Low*, *Medium*, *High*): it
applies to the message you send. It starts at *Medium* each time the editor starts and
remembers your last choice only for the session. While the teacher is thinking, the window
shows the elapsed time (and "· second attempt") and *Cancel*: the message doesn't enter the
conversation, and its text and attachments go back to the field, ready to be sent again.
The same goes for compaction, which always uses *Low*; if you cancel it the chat stays as it
was. The provider may still charge for a canceled request. "What's this?" has no menu: the
short explanation uses *Low*, *Tell me more* uses *High*; the bubble shows the elapsed time
but no *Cancel* (just close it).

**Chats.** In the window's header, after the title of the current chat (taken from the
first answer, "New chat" until there is one), you find: *Compact* (a word: no icon says
it clearly), *New chat* (sheet with a plus), *Saved chats* (clock with an arrow: the
list with title, date and time, the open one checked; choose one to reopen and continue
it) and *Delete this chat* (trash can, asks for confirmation). Each chat is saved after
every answer in `.godot_ai_teacher/chats/<id>.json`: texts, answers, summary, title and
dates, never images (only the kind of attachment, and whether it was a part) or the API
key. The 50 most recently updated chats are kept; a file that is unreadable or of an
unknown version is ignored. When you reopen the editor you find the last chat again.
Clickable references work in every answer, in reopened chats too.

**Compaction.** When the conversation sent to the model goes over about 24,000
characters, the teacher compacts it after the answer: a call to the model sums up the
older turns and the last 3 exchanges stay whole (the window says "Compacting the
conversation…"). *Compact* does it right away, and only the last exchange stays whole.
From then on the model receives the summary plus the recent turns; on screen the whole
conversation stays readable, with a "Conversation compacted up to here" line. If
compaction fails the chat goes on with the full history and the window says so.

**The window.** It doesn't block the editor: it stays open while you work, above the
editor window, and doesn't close when you click elsewhere. You can move and resize it;
the content scrolls if the answer is long. The button at the top right (*Shrink to a
bar*) reduces it to a bar with the teacher's icon (the same as *Ask the teacher* in the
dock), "Teacher", the chat's title (shortened with "…") and the status ("thinking…",
"compacting the conversation…", "new answer" or "nothing new"); the *Expand* button,
with icon and text, restores its previous size. Position, size and shrunk state are
remembered between sessions (editor settings, `godot_ai_teacher/ask_window/…`); if the
saved position is no longer on any screen, the window is centered again. Closing it (X)
only hides it: the typed question, attachments, conversation and pending question stay,
and you find them when you reopen it; a highlighted reference isn't turned off. If an
answer arrives while the window is closed or shrunk, the *Ask the teacher* icon in the
dock takes the accent color (tooltip "there's an answer to read") until you reopen it;
when the window is shrunk, the icon expands it only if there is a new answer. Windows
opened from it (permission, *Settings*, choosing an image from disk) appear above it.

**Clickable references.** When the answer names an editor element the teacher can
highlight (a dock, a button, a tab: the catalog ids without an argument), that name is
underlined, in the accent color, with the tooltip "Show where it is". Click it: the
element is highlighted in the editor as in steps, and `Esc` removes the highlight from
any editor window (even while you type in the chat: your text stays). The model receives
the list of elements (id and description) and marks them as `[[id|visible text]]`; the
plugin turns them into links after making the text harmless, and an id that isn't in the
catalog stays plain text. With a tutorial in progress the reference briefly takes the
place of the step's highlight. The reference ends when you click the element, when the
element disappears (window closed: the card says so in one line), when you ask another
question, when a new answer arrives, when you switch chats or with `Esc`; then the
step's highlight resumes where it was (from the next one, if the element you clicked was
the step's own). The highlight toggle in the toolbar turns on while the reference is
shown: turning it off removes everything (`Esc` only ends the reference), turning it on
again brings back the step's highlight; if the step had no highlight in progress, the
dock goes back to how it was before the reference. If the element isn't visible right
now (dock closed, window not open) or is a menu in the macOS system menu bar, the card
says so in one line. Cached answers work the same way; *What's this?* turns off when you
click a reference. Elements that need an argument (a node, a property, a file) stay
plain text.

**Attachments.** The picture button, at the bottom left of the field (in the same frame,
with *Ask* on the right), opens a menu:

- *Editor screenshot*: the editor's main window;
- *Part of the editor…* and *Part of the game…* (the latter only with the game run from
  the editor): the captured image stays frozen over the editor, under a dark veil; drag a
  rectangle and, when you release, that part becomes the attachment. `Esc` or right-click
  cancels. A rectangle smaller than 8×8 pixels is ignored: try again. The part is cropped
  at full resolution, so small text stays more readable than in a full screenshot, and
  the model knows it's only a part;
- *Editor video (up to 5 s)*: 2 frames per second, 10 at most; while recording, the "Ask
  the teacher" window hides and a stop button appears in the dock's toolbar (its tooltip
  shows the seconds) to end it early;
- *Game screenshot* and *Game video (up to 5 s)*: available only while the game is running
  from the editor;
- *Image from disk (PNG or JPG)…*.

During an editor screenshot or video the "Ask the teacher" window hides, so it isn't in
the image and doesn't cover the editor, and comes back right after; for a game screenshot
or video it stays where it is. While you choose a part (of the editor or the game) it stays
hidden, and it comes back even if you cancel.

At most **5 attachments** per question (a video counts as one): thumbnails appear above the
field, each with a cross to remove it, with the counter `n/5`; at 5 the button is disabled.
Click a thumbnail (or reach it with `Tab` and press `Enter`) to **see it enlarged** before
sending it: a window that blocks nothing shows exactly the image the model will receive,
fitted to the window and never enlarged beyond its size. A video's frames play in a loop,
with *Pause* / *Play* and a slider. You can also remove the attachment from there; `Esc`
closes the window, and it closes by itself if the attachment is removed or sent. You can
also send attachments alone, without text: the question becomes "What do you see, and what
should I do?". Images are reduced before sending (long side 1568 px, 1024 for video frames)
and encoded as JPEG. If the answer doesn't arrive (error in red), question and attachments
stay: press *Ask* again.

**How the game is captured.** The plugin adds the `TutorGameProbe` autoload to the project
(`addons/godot_ai_teacher/runtime/tutor_game_probe.gd`). When the game is run from the
editor, the script connects to the debugger channel and, only when the dock asks, captures
the game's image, reduces it, encodes it and sends it one frame per message. It creates no
nodes, does no per-frame work, and does nothing in an exported game or one run outside the
editor. If the game closes during a video, the frames that arrived are kept.

## How a tutorial works

1. Type what you want to learn in the dock's field and press *Create tutorial*. The dock
   has two distinct areas. At the top is the **Outline**, the map of the tutorial: the
   title, "Step 2 of 12" with a progress bar, and the list of steps behind *Show all steps*
   (collapsed while there is a step to do). The open list has a limited height: if there
   are many steps it scrolls and opens at the current step. Steps that are done have a
   green ✓ and dimmed text, skipped ones the note "(skipped)", the current step stands out
   with →, and future ones are numbered ("3."). Click a closed step to review it:
   [Reviewing closed steps](#reviewing-closed-steps).
2. Below is the card of the **current step**, with a colored left border: "STEP 2 OF 12",
   the title, "What you'll learn", the **Why** section (the concept) and the **What to do**
   section (the actions, numbered, one per line); in code steps also script, goal and
   concepts. When possible there is a highlight too. The editor darkens around the control
   to use, with a bubble; clicks outside the cutout are blocked. The teacher's own docks
   and windows always stay usable.
3. Do the action. There are three types of step:
   - **`action`**: an action in the editor (create a node, attach a script, define an input
     action...). The plugin checks it by itself, about every second, and when it's done the
     step closes (✓) and the next one arrives. *Check* checks right away. The checks look at
     the open scene, without calling the model. Besides node present, script attached, input
     action, property with an exact value, file, scene saved and game run, the plugin can check
     that **a signal is connected** to a method of another node (from the *Node* dock or with
     `CONNECT_PERSIST`), that **a node is in a group**, that **a node is a direct child of
     another**, and that **a property is set** (for example a *Shape* or *Texture* chosen in the
     *Inspector*, optionally of a given type). If a check fails it says what's missing, for
     example "The signal body_entered of “Area2D” is not connected to “Player”." Groups and
     connections are those saved with the scene: ones made only by code at runtime don't count.
   - **`code`**: you write a script. The step says what the code must do, in which script and
     which functions or concepts you need, without the code. When you've finished and saved,
     press *Check*: the model reads the script and says whether it reaches the goal; if not,
     it explains what's wrong without giving you the solution. If the step asks for a function
     with an exact name (for example `_physics_process`), the plugin first checks that the script
     of that node defines it: if it's missing, the step stays open with "In the script of Player I
     can't find the function _physics_process: write it and save the script, then press Check.",
     without spending a request. Save the script before pressing *Check*.
   - **`observe`**: something to look at (for example the Output panel). It only has *I've
     seen it* and *Skip step*. The step is marked "(seen)".
4. The step's buttons depend on its type: `action` has *Check*, *I did it differently* and
   *Skip step*; `code` also has *Hint* and *Show solution*; `observe` only has *I've seen it*
   and *Skip step*. *Check* (or *I've seen it*) is the main button, colored and first; *Skip
   step* is the least prominent. The result of *Check*, of the code review or of the judgment
   appears in a box in the card that starts with "Not yet:" (or "Done:"); hints have their own
   box.
   - *Check*: checks the step now.
   - *Hint*: three levels, one per click. 1, a clue about the concept; 2, the structure to
     follow, in words; 3, a partial snippet, never complete. After the third, another click
     repeats the third.
   - *Show solution*: asks for confirmation. Then it shows which files to touch and, for each
     one, what to put in it and why. The text can't be selected or copied: you type it in
     yourself. After writing it, *Check* closes the step.
   - *I did it differently*: describe what you did and why (optional). The model judges. If
     the goal is reached, the step is marked "(done differently)" and the outline may change
     to follow your path. If not, it tells you what's missing and the step stays open.
   - *Skip step*: always available, even when the step couldn't be prepared (next to
     *Retry*); the step is marked "(skipped)". The outline may be revised if later steps
     needed the skipped one.
5. *Hide highlight* (in the toolbar at the top of the dock) removes the overlay; the step
   continues with its text alone. The `Esc` key removes it too (only that: this `Esc` does
   nothing else in the editor and doesn't close dialogs). In both cases the card shows the
   **Where to look** section: "You hid the highlight." in small text, the step's highlight
   texts as a list, and the small *Show highlight* button, which brings it back starting from
   the step's first highlight. Turning off *What's this?* also brings back the highlights that
   mode had paused.
6. If a control can't be found, the **Where to look** section says "No highlight available for
   this step." and lists the highlight texts, including the missing one: better no highlight
   than a wrong one. Later highlights don't stop: as soon as their control is found (for
   example after you open the indicated window by hand) they appear.
7. If you close Godot halfway, when you reopen it the dock shows the same outline and resumes
   from the current step.
8. At the end: "Tutorial complete! You can type a new request.", with the
   [recap and the challenge](#recap-and-challenge). If you press *Create tutorial*
   while a tutorial is in progress, the plugin first asks whether to replace it.

**Effort.** Next to *Create tutorial* is the *Effort* menu: *Low*, *Medium* (default) or
*High*. It applies to all the requests of that tutorial (outline, step details, code review,
hints, solution...) and is saved with it: a resumed tutorial uses its own value, and an old
`progress.json` without an effort counts as *Medium*. While the tutorial is in progress,
"Effort: High" appears above the card (read-only). The menu starts at *Medium* each time the
editor starts and remembers your choice only while the editor stays open. *Low* is faster and
cheaper; *High* gives better quality on hard tutorials. Not every provider allows it: see
[Providers](#providers).

**Waiting and Cancel.** While the teacher waits for the model, the dock shows "Waiting for the
answer… 23 s" with the elapsed time, updated every second, and the *Cancel* button. If the first
answer wasn't valid and the plugin asks once more, "· second attempt" appears too. *Cancel* stops
only the request of that dock or window (the chat and the tutorial each have their own) and also
the chain: no further request starts by itself. If you were creating the tutorial, the dock goes
back to how it was, with your text still in the field; if it was a step's details, the step shows
"Request canceled." with *Retry*; if it was the code review, a hint, the solution or "I did it
differently", the step stays as it was. It isn't an error (nothing in red) and your progress in
`progress.json` doesn't change (only the token count is updated). **The provider may still charge for a canceled request**: *Cancel* stops
waiting, it doesn't guarantee you won't pay.

**Usage.** Below the outline you see "This tutorial: 42,000 tokens (38,000 sent, 4,000
received)"; *Ask the teacher* shows the total for the open chat. The numbers are the ones the
provider reports:

- *sent* includes instructions, project and question, even the part the provider reads back
  from its own cache at a lower price; *received* includes reasoning;
- second attempts and answers discarded as invalid count too; answers taken from the
  [plugin's cache](#answer-cache) count as zero;
- it becomes "at least 42,000" when a request's usage isn't known: canceled, timed out, not
  reported, or made before the plugin counted tokens;
- "What's this?" and a tutorial that couldn't be created are not included.

The total is saved with the tutorial and with the chat. The plugin shows no prices, because they
vary by model and over time: for what you spent, trust your provider's bill.

If a request fails (network, invalid key, no credit left...) the dock shows the error in red
with *Retry*. If the plugin can't save your progress (read-only folder, locked file) it says so
once, "Can't save your progress: …", and the tutorial goes on; in that case closing Godot loses
the recent progress.

### Reviewing closed steps

Click a closed step in the Outline's list (from the keyboard: `Tab` and `Enter`), or use the
*Previous step* and *Next step* arrows at the top of the card. The step opens **read-only** in
place of the current one: at the top it says it's a past step and how it ended (done, done
differently, skipped, seen), the border is dimmed and there is no *Check* or other step button.
*Back to the current step* (or the right arrow from the last closed step) takes you back to where
you were.

Reviewing changes nothing, neither the current step nor the saved progress, and doesn't call the
model. Meanwhile the current step stays active: its highlight pauses and, when you return, resumes
if it was running; if the step closes by itself, the review stays open and the card says so. Future
steps can't be opened. A step closed before it was prepared shows only its title and "What you'll
learn". When the tutorial is finished, its steps can still be viewed until you create another one
or close Godot.

### Recap and challenge

When the tutorial ends, the card is replaced by **What you learned**: the "What you'll learn" of
each completed step, with the **Skipped steps** listed separately. It doesn't call the model.

Below is the **Optional challenge**. *Suggest a challenge* asks the model for a small exercise on
your project, based on the steps you completed: it says what to achieve and how to tell it's done,
not how to do it. When you have finished and saved, *Check* has the model judge the project; it says
what is missing without giving the solution. *Suggest another challenge* replaces it. If you press
nothing, no request is made; if you use it, its tokens are added to the tutorial's.

The recap and the challenge aren't saved: they stay until you create another tutorial or close Godot.

### Exporting a step or the tutorial

The floppy disk at the top of the card exports the step you are looking at, current or reviewed; the
one next to "OUTLINE" exports the whole tutorial, finished or not. The save window opens with a name
taken from the title and two formats:

- **Markdown** (`.md`), proposed the first time (then the last format used);
- **HTML** (`.html`): a single file to open in the browser and, from there, print or save as PDF. It
  loads nothing from the Internet.

The document contains title, status, "What you'll learn", "Why", the numbered "What to do", script,
goal and concepts for code steps, and "Where to look". The whole tutorial also has the original
request, the contents and all the steps; future ones have their title, "What you'll learn" and "Step
not prepared yet". Solutions are never included: the plugin doesn't save them. Exporting doesn't call
the model. The result appears in a fixed line at the bottom of the dock: a success disappears after a
few seconds, an error stays until the next export.

The format chosen in the window sets the extension. With *All Files* and a name without `.md` or
`.html`, a `.md` is written; if that file already exists it isn't replaced, and the dock says so.

## Known limits

- **On-screen checks not completed.** The plugin was used on macOS during development, but the manual
  checks in [`manual-test.md`](manual-test.md) (in Italian) have not been completed. It hasn't
  been tried on Windows. Automated tests only cover the logic that doesn't need the interface.
- **Providers other than Anthropic are untried.** Their parameters come from the documentation; for Gemini
  the output limit parameter isn't verified there either (see [Providers](#providers)).
- **Attachments.** The editor screenshot is the image of the main window: separate windows (floating
  docks, the game in its own window) don't appear in it; for the game use *Game screenshot*. The game
  can be captured only if it was started **after** the autoload was added (when the plugin first
  loads): if the game items stay disabled while the game is open, stop it and run it again. A game
  without a window (`--headless`) produces no images. The on-screen checks of captures
  haven't been completed (see `docs/manual-test.md`).
- **Menu items in words.** Individual menu items (for example *Project → Tools*) aren't highlighted: the
  tutorial describes them in words. Only the titles of the *Scene* and *Project* menus have a highlight.
- **macOS with the system menu bar.** If Godot uses the global menu at the top of the screen, menu titles
  aren't inside the window: the plugin detects it and doesn't offer the model the `menu.scene` and
  `menu.project` highlights, so explanations describe the menu in words and highlights start again
  inside the window that opens.
- **Running game.** A "run the game" step closes only if the game is started after the step appears: if it
  was already open, stop it and run it again.
- **Targets out of view.** A node or file in a collapsed branch of the tree, or a row outside the visible
  area, can't be highlighted: the step shows only the text.
- **"What's this?".** With the toggle on, clicking an editor element doesn't perform its action but opens a
  bubble that explains what it does. If the element is itself a catalog control the description appears at
  once, without calling the model; for all others (including those inside a catalog dock, such as the
  *Filter Nodes* field in the Scene dock) the model gives the explanation, so an API key and permission are
  needed (the missing window opens). *Tell me more* always asks the model. The model receives the control's
  class, its text (at most 200 characters), its tooltip, the classes of its containers and the catalog dock
  that contains it; the contents of text fields and scripts are never sent. Limits: it covers only the
  editor's main window, not dialogs, docks or the script editor in floating windows, or the macOS system
  menu bar. Right and middle clicks are ignored, but the wheel reaches the editor (it scrolls, and can
  change the value of a number field or drop-down under the pointer) and keyboard shortcuts stay active too
  (for example `Ctrl+S`/`Cmd+S` saves the scene); `Esc` turns the mode off.
- **Languages.** The plugin speaks English and Italian; Godot's interface names stay in English. File
  selection windows belong to the editor and follow its language.
- **GDScript and Godot 4 only.** It doesn't cover C#, visual scripting or Godot 3.

## For developers

Automated tests use GUT 9.5.0, already included in `addons/gut/`. Only those who develop the plugin need it,
not those who use it. On macOS, from the project folder (the first command imports the project: without it
the tests don't run on a fresh clone):

```sh
GODOT="$(ls -d /Applications/Godot*.app | head -1)/Contents/MacOS/Godot"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -ginclude_subdirs -gexit
```

**GUT exits with 0 even when it ran no tests** or a script didn't compile: don't trust the exit code, check that
the output says `All tests passed!` with the number of tests you expect and no `SCRIPT ERROR`.

The *doctor* checks which catalog targets are found in your version of Godot. From the editor: *Project →
Tools → Teacher: doctor* (it writes one line `[doctor] <id>: found|missing` per id in the Output panel).
Without the interface:

```sh
GODOT_AI_TEACHER_DOCTOR=1 "$GODOT" --headless --path . -e
```

The command prints the result and exits. To open the editor with this project: `"$GODOT" --path . -e`.

To contribute (tests, style, translations) see [`CONTRIBUTING.md`](../CONTRIBUTING.md). The design documents in
`docs/superpowers/` are in Italian; the project started from
`docs/superpowers/specs/2026-12-11-godot-ai-tutor-design.md`.
