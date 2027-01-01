---
name: vademecum
description: Describe what a software system is, at business level, as a vademecum spec, or work from one. Use when asked to document or describe an existing project from its code (who uses it, what exists, who may do what, what follows, which rules hold), to start a new project spec first (no code and no spec yet; the spec is written with the person and the system built from it one scenario at a time), to answer such questions about a system that has a vademecum spec, to build or change software from a spec without guessing, to write a new feature into a spec before it is built, to say what waits (open questions, scenarios in progress, drafts), or to draw its scenarios, states and map. Triggers - vademecum, business spec, specification of the system, extract documentation from the code, spec first, spec-driven development, start a new project from a spec, add a feature to the spec, what does this system do, who is allowed to, scenarios and journeys, gaps in the spec, open questions.
---
# vademecum

A vademecum spec is the single description of what a system is: who uses it, what exists in it, what can be done, who
is allowed, what follows and which rules always hold, with no implementation in it. It is written in a Ruby
vocabulary of 28 words. The tool `vademecum` loads a spec, checks that every name points at something introduced,
reports where the spec is silent, answers questions about it and draws it.

The guides and examples ship with this skill:

- `${CLAUDE_PLUGIN_ROOT}/docs/words.md`: the vocabulary. Binding. Read it before reading or writing any spec.
- `${CLAUDE_PLUGIN_ROOT}/docs/extracting.md`: how to derive a spec from an existing codebase.
- `${CLAUDE_PLUGIN_ROOT}/docs/starting.md`: how to start a new system spec first, with the person, one scenario at
  a time.
- `${CLAUDE_PLUGIN_ROOT}/docs/building.md`: how to build or change software from a spec.
- `${CLAUDE_PLUGIN_ROOT}/docs/visualizing.md`: which diagram answers which question, and how to draw it.
- `${CLAUDE_PLUGIN_ROOT}/docs/data.md`: the spec as one JSON document for other programs, key by key.
- `${CLAUDE_PLUGIN_ROOT}/examples/`: a full-size example (`campfire`) and a small one (`accounting`).

## Which guide

- **"Describe / document this project", and the project has no spec yet:** read `words.md`, then follow
  `extracting.md` step by step. Write the spec into `vademecum/` at the root of the project. Show the person the
  product sentence, the actors and the list of areas, and wait for their answer before you extract the areas. Have
  one area checked against the code as step 6 of the guide says: by an agent that did not write it where you can
  start one, otherwise by yourself, and say which in the report.
- **A new project with no code and no spec yet** ("start it spec first"): read `words.md`, then follow `starting.md`.
  The person is the only source of statements: write what they said; ask what the next step needs with the answer
  you recommend, where you have one (where you have none, say so), and write their answer, until then a `question`.
  What similar products do is for your recommendation, never a statement. Show them the product sentence and the
  actors first; then one scenario at a time, read back to them through the tool with its questions, and built only
  once they have confirmed it, as `building.md` says.
- **A question about a system that has a spec** (who may do it, what happens when, what is this thing): ask the
  tool, and answer with what it says and the file and line it gives. Do not answer from the code or from memory.
- **Building or changing software that has a spec:** follow `building.md`, and hand the work back with its report
  ("When you hand the work back").
- **A system with a spec, and a new feature or initiative to describe before it is built:** follow "A new feature,
  written now and built later" in `building.md`. Ask the tool about the names it touches first; the person and the
  spec are the only sources of statements. Each new scenario starts as a draft, and its name is what the later
  builder is handed.
- **"Show me / draw":** `vademecum draw`, see `visualizing.md`. Asked to tell or to show a scenario, the states of
  a thing or the map in a terminal session, print its sketch (`vademecum sketch scenario NAME`) and show it to the
  person unchanged, in a fenced code block: outside a fence the numbered rows become a list and the columns collapse.
  Asked to visualize, when the person wants to see it rather than read it, or when they are to confirm a spec: run
  `vademecum page` for the whole spec, or `vademecum page NAME` for one name, and give them the `file://` address it
  printed with one line on what is there, and tell them that opening it fetches the drawing library from a CDN
  (nothing of the spec is sent) and that offline the drawings show as text. If their browser cannot open the path (a
  snap or a Flatpak), they copy the page where it can. Paste no HTML or Mermaid, and start no browser unless they ask.
  Once they have a page open, write it again after a change of the spec and tell them to reload it.

## At the start of a session

In a project that has a spec, the plugin's hook prints `vademecum status` when the session starts; without the hook,
run it. Put what waits to the person, in this order:

1. the questions under "Assumed without the owner": the code already does what each says and nobody has decided it;
   ask them to confirm it or say what holds instead;
2. the other open questions: a few at a time, in the order `vademecum status` lists them, each with the answer you
   recommend and why, where you have one; where you have none, say so (a `recommended:` under one is that answer);
   the aim is that none stays open;
3. the scenarios in progress (`status: :in_progress`): is each one finished?
4. the drafts (`status: :draft`): do we go on with them?

Do not move a mark on your own: the person says so, or the change that builds the scenario takes it off. A draft
they want built becomes `:in_progress`. What to do when they say one in progress is finished, and how to drop a draft
they do not want, is in "A new feature, written now and built later" in `building.md`. What becomes of an answer is
in "When the spec has no answer" there.

## The tool

`vademecum` is on the path while this plugin is enabled; otherwise it is `${CLAUDE_PLUGIN_ROOT}/bin/vademecum`. It needs
no gems beyond what comes with Ruby and finds its own Ruby: the Ruby 4.0 that mise has installed, or else `ruby` on the
path, 3.4 or newer. Run it from the root of the project: without a directory it reads the spec in `vademecum/` there. To
ask another spec, give its directory (or one file) as the last argument, `DIR`. In `covered`, in `cases` and `page` with
one argument, and in `draw map` or `sketch map` with one argument after `map`, the last argument is `DIR` only when it
is written as a path (`./spec`, `examples/campfire`, `.`); otherwise it is a name.

```
vademecum check                     does it load and hold together; how many gaps; what waits, in numbers
vademecum status                    what waits: open questions, scenarios in progress, drafts
vademecum about NAME                everything about a name
vademecum who ACTION                who may do it and under which conditions
vademecum may ACTOR                 what this actor or role may do
vademecum scenario NAME             a scenario or journey as a story
vademecum gaps                      where the spec is silent
vademecum covered [SCENARIO…]       which scenarios and cases the tests here name, and which not (building.md)
vademecum cases [NAME]              the permission cases, one test under each name
vademecum stats                     statements per word and file
vademecum draw                      every diagram of the spec as one Markdown document
vademecum draw scenario|states|map [NAME]
vademecum sketch [scenario|states|map [NAME]]   the same drawings as plain text, for a terminal
vademecum page [NAME]               the spec, or one name, as one HTML page for a browser; prints where it is
vademecum data                      the whole spec as one JSON document, for other programs (data.md)
vademecum --version                 which version of vademecum this is
```

Exit codes: 0 answered (also "not stated"), 1 the spec does not load (the message names the file and line), 2 the
spec does not know the name, 64 wrong usage, 69 vademecum cannot run here (the message says why: no Ruby 3.4 or
newer, a `ruby` on the path that does not start, no Prism, its own files not found, memory that has run out). On 69,
show the person the message and let them decide (`mise install ruby@4.0` once, or a Ruby 3.4 or newer on the path; for
memory, to free some); it is neither a mistake in the spec nor a fault to work around in the spec, and nothing has been
answered. 73 means that no
directory took the page (the message names each with its reason); the spec was read and is not at fault. 74 means that
the answer could not be written to the output (a full disk, say; the message says why): what came out is not whole.

## Three rules that hold everywhere

1. **Never guess.** "Not stated" means nobody has decided. A name the tool does not know is not in the spec. In
   both cases say so, ask the person with the answer you recommend and why, where you have one (where you have none,
   say so), and wait for the answer: a recommendation is not an answer, so build nothing on it, and do not fill the
   hole yourself. What follows when they
   do not know yet, or nobody can be asked, is in `building.md`, "When the spec has no answer".
2. **Never invent a sentence.** When writing a spec, what you cannot back with something you read (in a new project,
   something the person said) becomes a `question`, and what the spec leaves open stays a visible gap.
3. **The spec is at business level.** No tables, classes, endpoints, screens or data types in it.

## A problem with vademecum itself

A wrong answer, an error that misleads, a word the vocabulary lacks (beyond those `extracting.md` lists under "What
the vocabulary cannot say yet"), the launcher failing, or the person complaining about the tool: when vademecum
itself seems at fault, not the spec and not the project, say so, and offer, once for each problem, to report it on
`tvq/vademecum`.

1. Reproduce it away from the project. Make a scratch directory outside it: `mktemp -d` prints its path; if that
   path is inside the project, as when the project's environment sets `TMPDIR` there, use
   `mktemp -d /tmp/vademecum.XXXXXX` instead. Write a minimal spec with invented names into `vademecum/main.rb`
   there, and run the command in that directory. The issue shows that command and what it printed there, never what
   the project printed. Write the home directory as `~` where an answer holds it: the message when there is no spec,
   the `Written:` line of `page` and the messages of exit code 69 name absolute paths.
2. Look for it first: `gh issue list -R github.com/tvq/vademecum --state all --search 'WORDS'`, with the host
   written, so that a `GH_HOST` set in the project does not send it to another server. If it is there, give the
   person its link instead of opening another.
3. Write the issue from scratch. The title, like `WORDS`, is plain words in single quotes: no backticks, no `$`, no
   quotes in it. The body goes into a file in the scratch directory, `issue.md`, and holds the output of
   `vademecum --version` (when the launcher itself fails, with exit code 69, and cannot answer it, the `version` in
   `${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json`); the command; what was expected and what was printed; and the
   minimal spec. Nothing from the person's project goes in: no names, sentences, paths or numbers of it.
4. Show the person that title and the whole of that file, as they will be sent, and open the issue only once they
   say yes to them. From anywhere, with `FILE` the full path of that file (the scratch directory, then `/issue.md`):

   ```
   gh issue create -R github.com/tvq/vademecum --title 'TITLE' --body-file 'FILE'
   ```

   Without `gh`, or without a login (`gh auth status -h github.com` says so), give them
   `https://github.com/tvq/vademecum/issues` to look there first, and
   `https://github.com/tvq/vademecum/issues/new?template=problem.md` with the title and the file to paste.
