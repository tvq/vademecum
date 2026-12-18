# Drawing a spec

A spec is text, and some questions are answered faster by a picture: in what order things happen, how a thing moves
through its states, what lives where. This page says which picture answers which question, what `vademecum draw` gives
today, and what we advise against.

## The one rule

**A diagram is derived from the spec, never drawn by hand.** A hand-drawn diagram is a second description of the
system, and it starts to disagree with the first one the day after it is made. `vademecum draw` writes diagrams as
text ([Mermaid](https://mermaid.js.org)), which GitHub and GitLab render inside Markdown. There is no build step,
the diagram sits in the repository next to the spec, and drawing it again after a change is one command.

## Which picture for which question

The commands are run from the root of the project, where the tool reads the spec in `vademecum/`. For a spec in
another directory, give it as the last argument: `vademecum draw states NAME DIR`. In `draw map` with one argument
after `map`, that argument is the directory only when it is written as a path (`vademecum draw map ./spec`);
otherwise it is an area or a place. After `draw`, the words `scenario`, `states` and `map` always name the kind of
drawing.

| Question | Picture | Command |
|---|---|---|
| In what order does somebody get what they came for, and what does the system do each time? | Sequence diagram of one scenario | `vademecum draw scenario NAME` |
| Which scenarios make up a longer way through the product? | A strip: the scenarios of a journey side by side, each with its steps | `vademecum draw scenario JOURNEY` |
| How does a thing live: what does it start as, what moves it, where can it get stuck? | State diagram | `vademecum draw states NAME` |
| What exists, where does it live, whose is it, what does it have? | Map: places as boxes around their things, areas as boxes around their places | `vademecum draw map [AREA or PLACE]` |
| Who may do what? | Not a diagram: a table, one row per action, one column per role | in `vademecum draw` |
| Everything at once, for a reader who opens the project | One Markdown document with all of the above | `vademecum draw > vademecum/DIAGRAMS.md` |

The examples have their documents drawn: [`examples/campfire/DIAGRAMS.md`](../examples/campfire/DIAGRAMS.md) and
[`examples/accounting/DIAGRAMS.md`](../examples/accounting/DIAGRAMS.md).

### Scenarios: a sequence diagram

A scenario is a conversation between people and the system, so it is drawn as one. The hero stands next to the
system, other actors to the left, outside services to the right. Each step is an arrow labelled with the action,
its definition and the note of the step. A step that happens outside the system is a note over the person who
takes it. Calls to outside services (`via:`) are arrows from the system. What follows a step is one note under the
arrow.

An action can have many effects, and a picture with twenty notes is not a picture any more. So a note lists at
most five effects, those written by the scenario's own area first, and says how many it left out. The full list is
one command away: `vademecum scenario NAME`.

We chose a sequence diagram over a flowchart because a flowchart loses who is acting, and over Mermaid's own
`journey` chart because that chart needs a satisfaction score for every step, which a spec does not have and
should not invent.

### Journeys: a strip of scenarios

A journey is drawn left to right, one box per scenario with its goal as the title and its steps inside, top to
bottom. Steps taken outside the system have round corners. Effects are left out: a journey is about the order of
goals. This is the backbone of a user story map, and it is a good first page for somebody planning work.

### States: the life of a thing

One box per state, an arrow per action or event that moves the thing, labelled with its name; events are marked.
The diagram starts at the initial state (the one that a `starts_as` without a condition names, or else the first
one listed), at every `starts_as` with a condition and at every state that an action creates the thing in
(`creates:` with `if:`). A move that names no `from:` starts where its condition says the thing is: `if: :draft`
when the action is about this thing, `if: { invoice: :draft }` in an effect on another one. With no such condition
it may start anywhere, so it is drawn once, from a box called "any state", instead of once from every state.

This picture checks the spec as much as it explains it. A state with the note "nothing leads here" is a gap. A
state with no arrow out is either final or forgotten. An "any state" arrow into a state such as `failed` is worth a
second look: can a finished import really fail? So is a second start that nobody meant. It comes from a `starts_as`
with a condition or from `if:` on the action that creates the thing; where the thing never starts in the first
state listed, a `starts_as` without a condition says where it does start.

### The map

Places are boxes around the things that live in them (`in:`), areas are boxes around their places and around their
things that live nowhere. A dotted arrow says whose a thing is (`of:`); a solid arrow says what an entity has
(`one`, `many`), with the name of the link. Actors have round corners and list their roles.

A map of a whole product is an overview, good for the first five minutes. For working on one chapter, draw the
area: `vademecum draw map rooms`. A map with few arrows says something too: the spec names things without saying
how they are tied together.

### Permissions: a table

Who may do what is a grid, and a grid is a table. `vademecum draw` prints one row per action and one column per
actor or role: `yes` when the action is allowed without a condition of its own, `if` when only under a condition,
empty when not at all. The conditions, the `never` lines and the gate of the place are in `vademecum who ACTION`.
Drawing permissions as arrows from roles to actions gives a picture nobody can read.

## In a terminal: the sketch

A Mermaid block is a picture on GitHub and code in a terminal. `vademecum sketch` prints the same drawings as plain
text: the same kinds, asked for the same way (`vademecum sketch scenario NAME`, `sketch states NAME`, `sketch map
[AREA or PLACE]`, and `sketch` alone for all of them, the table of who may do what included), and the same facts,
worked out by the same code. A sketch shows what the drawing of the same kind shows and nothing more, with two
exceptions, both in a scenario: the mark of a scenario the system does not do yet, in its first line, and what a
step does to the state of a thing, after the name of its action (`issue (invoice: draft → issued)`). The conditions
of the steps stay out, and the last line says where they are.

A line has at most 100 characters. A terminal gives a wide character, such as a Chinese or Japanese one, two
columns, so a sketch in such a language comes out wider. A scenario with one or two actors has a column for each,
the hero first, and each step is written under whoever takes it; from three actors on, each row starts with its
actor instead. Calls to outside services (`→`) and what follows (`•`) stand in the column of the system. In a life,
`──▶` before a state marks where the thing starts:

```
$ vademecum sketch scenario get_paid examples/accounting
get_paid: as owner I want to get paid for the work done
   owner     accountant
1. draft_invoice: to prepare an invoice
2. issue (invoice: draft → issued): to issue an invoice
3. send: to send an invoice to the customer
4.           book: to book an invoice
5. mark_paid (invoice: issued → paid): to mark an invoice as paid — when the bank did not report the
   payment itself
The conditions of each step and what stands along the way: vademecum scenario get_paid
$ vademecum sketch states invoice examples/accounting
invoice: ──▶ draft ──issue──▶ issued ──mark_paid──▶ paid
                              issued ──payment_reported (event)──▶ paid
```

Draw what is kept and read where Mermaid is rendered: the drawn document, a pull request, an issue. Sketch what is
read once, where it is asked for: in a terminal, or in a session with an agent asked to show a scenario, the life
of a thing or the map.

## Turning the text into images

GitHub, GitLab and most Markdown viewers render the Mermaid blocks as they are. For a slide or a PDF, render a
diagram with [mermaid-cli](https://github.com/mermaid-js/mermaid-cli):

```
bin/vademecum draw scenario ask_bot examples/campfire > ask_bot.mmd
mmdc -i ask_bot.mmd -o ask_bot.svg
```

Every diagram of both examples has been rendered this way (Mermaid 12.4) to check that the text is valid. The
tests of this repository check the shape of the text and that a sentence cannot break a diagram; they do not run
Mermaid.

## What we advise against

- **One diagram of everything.** Above roughly fifteen boxes people stop reading. Draw per scenario, per thing,
  per area.
- **Diagrams edited by hand**, or kept in a drawing tool. They cannot be checked against the spec.
- **Class diagrams with attributes and types.** That is the level of implementation; the spec is deliberately
  above it.
- **BPMN and swimlanes** unless the audience already reads them. A sequence diagram says the same with less to
  learn.
- **Colour as the only carrier of meaning.** The diagrams use shape and labels, so they survive printing and
  colour blindness.

## Limits of the drawings today

- A scenario shows conditions on effects as text; it does not branch. A scenario with real alternatives is better
  written as two scenarios.
- State diagrams cover the life of an entity (`states :a, :b`), not its named features
  (`states :involvement, "…", …`), and they do not show deletion.
- The map shows links the spec states. It does not guess a link from a sentence.
- Mermaid lays out large maps poorly. For a product with dozens of things, draw the areas one by one. If that is
  not enough, the next step would be an export of the whole spec as data, for Graphviz, D2 or an interactive
  viewer; `vademecum` does not have it yet.

## Ideas not built

- Open questions and gaps drawn into the scenario they touch, so a reviewer sees them where they matter.
- Coverage on the journey strip: scenarios with an end-to-end test in one style, the rest in another.
- A difference between two versions of a spec as a picture: what a change adds to a scenario or a life.
