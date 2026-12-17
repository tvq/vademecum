---
name: vademecum
description: Describe what a software system is, at business level, as a vademecum spec, or work from one. Use when asked to document or describe an existing project from its code (who uses it, what exists, who may do what, what follows, which rules hold), to start a new project spec first (no code and no spec yet; the spec is written with the person and the system built from it one scenario at a time), to answer such questions about a system that has a vademecum spec, to build or change software from a spec without guessing, to write a new feature into a spec before it is built, or to draw its scenarios, states and map. Triggers - vademecum, business spec, specification of the system, extract documentation from the code, spec first, spec-driven development, start a new project from a spec, add a feature to the spec, what does this system do, who is allowed to, scenarios and journeys, gaps in the spec.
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
- `${CLAUDE_PLUGIN_ROOT}/examples/`: a full-size example (`campfire`) and a small one (`accounting`).

## Which guide

- **"Describe / document this project", and the project has no spec yet:** read `words.md`, then follow
  `extracting.md` step by step. Write the spec into `vademecum/` at the root of the project. Show the person the
  product sentence, the actors and the list of areas, and wait for their answer before you extract the areas. Have
  one area checked against the code as step 6 of the guide says: by an agent that did not write it where you can
  start one, otherwise by yourself, and say which in the report.
- **A new project with no code and no spec yet** ("start it spec first"): read `words.md`, then follow `starting.md`.
  The person is the only source: write what they said, make a `question` of what the next step needs and they have
  not said, and take nothing from what similar products do. Show them the product sentence and the actors first;
  then one scenario at a time, read back to them through the tool with its questions, and built only once they have
  confirmed it, as `building.md` says.
- **A question about a system that has a spec** (who may do it, what happens when, what is this thing): ask the
  tool, and answer with what it says and the file and line it gives. Do not answer from the code or from memory.
- **Building or changing software that has a spec:** follow `building.md`.
- **A system with a spec, and a new feature or initiative to describe before it is built:** follow "A new feature,
  written now and built later" in `building.md`. Ask the tool about the names it touches first; the person and the
  spec are the only sources. The scenario names you write are what the later builder is handed.
- **"Show me / draw":** `vademecum draw`, see `visualizing.md`.

## The tool

`vademecum` is on the path while this plugin is enabled; otherwise it is `${CLAUDE_PLUGIN_ROOT}/bin/vademecum`. It needs
no gems and finds its own Ruby: the Ruby 4.0 that mise has installed, or else `ruby` on the path, 3.4 or newer. Run it
from the root of the project: without a directory it reads the spec in `vademecum/` there. To ask another spec, give
its directory (or one file) as the last argument, `DIR`. In `covered`, and in `draw map` with one argument after
`map`, the last argument is `DIR` only when it is written as a path (`./spec`, `examples/campfire`, `.`); otherwise it
is a name.

```
vademecum check                     does it load and hold together; how many gaps
vademecum about NAME                everything about a name
vademecum who ACTION                who may do it and under which conditions
vademecum may ACTOR                 what this actor or role may do
vademecum scenario NAME             a scenario or journey as a story
vademecum gaps                      where the spec is silent
vademecum covered SCENARIO…         name the scenarios you have covered: their share, what is missing
vademecum stats                     statements per word and file
vademecum draw                      every diagram of the spec as one Markdown document
vademecum draw scenario|states|map [NAME]
```

Exit codes: 0 answered (also "not stated"), 1 the spec does not load (the message names the file and line), 2 the
spec does not know the name, 64 wrong usage, 69 vademecum cannot run here (the message says why: no Ruby 3.4 or
newer, a `ruby` on the path that does not start, no Prism, its own files not found). On 69, show the person the
message and let them decide (`mise install ruby@4.0` once, or a Ruby 3.4 or newer on the path); it is neither a
mistake in the spec nor a fault to work around in the spec, and the spec has not been read.

## Three rules that hold everywhere

1. **Never guess.** "Not stated" means nobody has decided. A name the tool does not know is not in the spec. In
   both cases say so, ask the person and wait for the answer; do not fill the hole yourself. What follows when they
   do not know yet, or nobody can be asked, is in `building.md`, "When the spec has no answer".
2. **Never invent a sentence.** When writing a spec, what you cannot back with something you read (in a new project,
   something the person said) becomes a `question`, and what the spec leaves open stays a visible gap.
3. **The spec is at business level.** No tables, classes, endpoints, screens or data types in it.
