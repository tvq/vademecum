# vademecum

**You say what your system does. Your agent asks, and writes down what you decide. Agents build from what is
written.**

vademecum is spec-driven development in which your agent asks and you decide. It gives you 28 words for saying what
a system does, not how it is built, and a tool that checks that the spec holds together, answers questions from it
and draws it. Its guides tell your coding agent to ask you where the spec is silent, not to guess. It has no AI of
its own: it is where you keep the knowledge of your system, next to the code, for whichever agents build it.

## The interview

For a new system it starts as an interview: you talk, your agent asks. Indented under an answer is part of what the
agent wrote down:

```text
You:    Let's start this project spec first. I lead a choir, and I want to know who will come
        to the next rehearsal.
Agent:  What is the system, in one sentence? Who uses it? Is it for one choir, or for several?
You:    Rehearsals of my choir, one choir: I plan them, the singers say whether they will come.
            product :rehearsals, "rehearsals of one choir: the conductor plans them, the
                                  singers say whether they will come"
            actor :conductor, "the conductor, who leads the choir"
            actor :singer,    "a singer in the choir"
Agent:  That is the system and its two actors, as I wrote them. Right?
You:    Right.
Agent:  Which singers are asked about a rehearsal: all of them, or some voices only?
You:    All of them. I set when and where we meet, and it goes on the calendar. Every singer is
        asked and says yes or no; then I see who will come and who has not answered. Sometimes
        a rehearsal is called off.
            effect "every singer is asked whether they will come"
Agent:  Who calls a rehearsal off, and what are the singers told? I would say: you alone, and
        those who said they will come are told, because you plan the rehearsals.
You:    I have not decided that. Leave it open.
            question "Who calls a rehearsal off, and what are the singers told?",
                     about: :called_off,
                     recommended: "the conductor; those who said they will come are told",
                     because: "the conductor plans the rehearsals"
            scenario :know_who_comes, :conductor,
                     "to know who will come to the next rehearsal", status: :draft
Agent:  The story, as the tool tells it back: as conductor you want to know who will come to
        the next rehearsal. 1. You plan a rehearsal; every singer is asked whether they will
        come. 2. A singer says whether they will come. 3. You see who will come and who has not
        answered. Is that it?
You:    Yes. Build it.
            status: :in_progress
```

The questions are half of the result: you learn what you have not decided before anybody builds on a guess.

The conversation is invented and shortened. It follows what the guide, [`docs/starting.md`](docs/starting.md), tells
the agent to do, and has not yet been tried with a real person ([Status](#status)). If you have code already, the
guide for that has your agent read it first, write a first pass and bring you what the code does not say as
questions ([Start](#start)).

## What your agent wrote down

```ruby
# From conversations with the conductor. Confirmed: know_who_comes.
product :rehearsals,
  "rehearsals of one choir: the conductor plans them, the singers say whether they will come"
actor :conductor, "the conductor, who leads the choir"
actor :singer,    "a singer in the choir"
define :rehearsal, "a rehearsal: when and where the choir meets" do
  states planned: "on the calendar", called_off: "called off"
end
define :answer, "a singer's yes or no to one rehearsal", in: :rehearsal, of: :singer
action :plan_rehearsal, "to plan a rehearsal", creates: :rehearsal, by: :conductor do
  effect "every singer is asked whether they will come"
end
action :reply, "to say whether one will come", creates: :answer, by: :singer
action :see_answers, "to see who will come and who has not answered",
       reads: :rehearsal, by: :conductor

scenario :know_who_comes, :conductor, "to know who will come to the next rehearsal",
         status: :in_progress do
  step :conductor, :plan_rehearsal
  step :singer,    :reply
  step :conductor, :see_answers
end
question "Who calls a rehearsal off, and what are the singers told?", about: :called_off,
         recommended: "the conductor; those who said they will come are told",
         because: "the conductor plans the rehearsals"
```

You did not write these lines; your agent did. They are plain Ruby in the 28 words of [`docs/words.md`](docs/words.md),
and each statement can be read aloud: `reply` is to say whether one will come; it creates an answer; a singer may do
it, and nobody else. What the spec leaves out on purpose (how an answer is stored, shown or sent) is for whoever
builds it to choose, or for your project's own documents.

Saved as `vademecum/main.rb`, the block loads, and every answer of the tool on this page comes from it:

```
$ vademecum check
The spec loads and is consistent: files 1, statements 15, names 9, names in entities 2.
Gaps: 1; a question about the same name stands next to 1 of them. Details: vademecum gaps DIR.
Open questions: 1 (with a recommendation 1). Scenarios in progress: 1. Drafts: 0. What waits: vademecum status DIR.
```

The same choir is the worked example of [`docs/starting.md`](docs/starting.md#a-worked-example).

Reminders, a deadline, voices: choir apps often have them. The conductor said none of it, so none of it is there,
and an agent that asks about one is told so. That is the point of the whole thing:

```
$ vademecum about reminder
:reminder is not a name in the spec.
The spec does not know it. Do not guess and do not add it yourself: ask the owner of the spec.
$ echo $?
2
```

What the conductor named and left open is half there: a rehearsal can be called off, and nothing leads there yet.

```
$ vademecum sketch states rehearsal
rehearsal: ──▶ planned
               called_off — nothing leads here
```

`vademecum gaps` lists that gap, with the open question next to it. The choir uses 9 of the 28 words; places, roles,
conditions, limits and rules are in `docs/words.md`.

## Then agents build from it

To build the scenario, hand over its name: "build `know_who_comes`". The builder may be the agent you talked to, or
another one. [`docs/building.md`](docs/building.md) has it ask the tool before it writes code, and the tool answers
with the story, marked as agreed:

```
$ vademecum scenario know_who_comes
:know_who_comes — scenario (main.rb:17)
  to know who will come to the next rehearsal
  status: :in_progress — agreed, the owner said to build it; the system does not do it yet. Once the system does it, take status: off at main.rb:17.
  areas: the whole product
Story: as :conductor (the conductor, who leads the choir) I want to know who will come to the next rehearsal.
Steps:
1. :conductor :plan_rehearsal: to plan a rehearsal; creates :rehearsal
     when: no conditions
     then: every singer is asked whether they will come
2. :singer :reply: to say whether one will come; creates :answer
     when: no conditions
3. :conductor :see_answers: to see who will come and who has not answered; reads :rehearsal
     when: no conditions
Events along the way (0):
Rules and limits along the way (0):
Questions along the way (1):
    Who calls a rehearsal off, and what are the singers told?   (main.rb:23)
      recommended: the conductor; those who said they will come are told
      because: the conductor plans the rehearsals
```

`vademecum status` lists what waits for you: the open questions, first those on which something was built without
your answer (`assumed:`), each with the answer recommended where one was written down; the scenarios in progress; the
drafts. In Claude Code, vademecum's plugin gives that answer to your agent when a session starts in a project that has
`vademecum/`, and tells it to ask you about what waits, each question with the answer it recommends where it has
one.

The spec grows the way it began, by talking: the next thing you say goes into it first. In
[`docs/building.md`](docs/building.md#a-new-feature-written-now-and-built-later) the conductor answers the open
question, and an action, `call_off`, now leads to `called_off`.

You choose the agents that plan, write and test the system, one or many. vademecum runs none of them; in every build
tried so far, one agent worked alone. To try it: [Start](#start).

## Why: one level up

Coding agents guess where nothing is written down. Documentation written once goes stale. A plan written for each
change piles up, and nobody keeps the whole. With vademecum you keep one spec of the whole system instead, and the
guides tell your agent to start every change there.

Once you wrote every query yourself. Then you wrote `has_many :users`, and the library wrote the query. vademecum is
for the same step one level up: you say what there is, who may do what and what follows, and agents write what is
underneath.

How far that has been tried: under an earlier version of the guide, two agents each built the same part of the
Campfire example, a team chat product, alone, from the same spec, and agreed on all 76 permission checks; they
differed only where the spec lists an open question. What follows an action is written as a sentence, and builders
agree on it only as far as the sentence is unambiguous. An agent is not a library. It does not do the same thing
every time, and nothing here checks the code against the spec: only your project's tests do. vademecum lists the
permission cases they should carry (`vademecum cases`) and reads which names the tests carry (`vademecum covered`);
it writes no test and runs none.

Three opinions run through vademecum:

- **No statement comes from what such products usually do.** Each comes from what you said or, for a spec
  described from code, from the code. What your agent knows of such products goes into the answer it recommends when
  it asks you, said as its recommendation; it becomes a statement only when you say yes. A tidy, complete spec that
  nobody stated is a wrong result; a short one with open questions is a right one.
- **One spec for the whole system, not a plan per change.** A new feature is stated in the names the spec already
  has; a new name only for what is new.
- **The spec first, for every change.** The code follows the spec, never the other way round.

*Vade mecum* is Latin for "go with me": a handbook kept at hand and consulted instead of guessing.

## Start

In Claude Code, install the plugin. It needs Ruby 3.4 or newer ([Install](#install)). The plugin puts `vademecum` on
the path, gives Claude the guides as a skill and adds a hook that runs when a session starts.

```
claude plugin marketplace add tvq/vademecum
claude plugin install vademecum@vademecum
```

When Claude runs these two commands inside a session, the plugin is installed but not loaded in that session: type
`/reload-plugins`, or start a new session, before you go on. Until then Claude has neither the guides nor
`vademecum` on its path.

Then say what you want, in your own words. The sentences below are examples and have not been tried as written.

| You have | Say to Claude | The guide it follows |
|---|---|---|
| Nothing yet | "let's start this project spec first with vademecum" | [`docs/starting.md`](docs/starting.md) |
| Code, and no spec | "describe this project as a vademecum spec" | [`docs/extracting.md`](docs/extracting.md) |
| A spec, and a new feature | "let's write this feature into the vademecum spec first" | [`docs/building.md`](docs/building.md#a-new-feature-written-now-and-built-later) |

Described from code, the spec is a first pass: the guide has the agent read the code and run none of it, have one
area checked against the code again and hand you a report with the open questions. It becomes the description of
your system once its owner has read it and the report, and answered the questions.

With another coding agent, clone this repository and tell it: "Read `<path to vademecum>/docs/extracting.md` and
follow it", or the guide for your case. For one Claude Code session from a clone:
`claude --plugin-dir <path to vademecum>`.

The plugin carries a version, the one `vademecum --version` prints, and an installed copy moves on only when that
version changes, not with every commit. To update it: `claude plugin update vademecum@vademecum`, then start a new
session.

Claude Code updates it on its own once you turn auto-update on for the `vademecum` marketplace (in `/plugin`, on
the Marketplaces tab, or with `"autoUpdate": true` on its entry under `extraKnownMarketplaces` in your settings): it
is off for a marketplace you add yourself, nothing in the plugin can turn it on, and a new version, fetched in the
background, loads in the next session or after `/reload-plugins`. Where `DISABLE_UPDATES`, `DISABLE_AUTOUPDATER` or
`CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` is set to 1, as a Claude Code installed from a package may do, this stays
off and the toggle in `/plugin` is not shown, unless `FORCE_AUTOUPDATE_PLUGINS=1` is set as well (so its
documentation says).

## See it drawn

`vademecum draw scenario know_who_comes` draws the scenario above:

<!-- vademecum draw scenario know_who_comes -->
```mermaid
---
config: {fontFamily: "trebuchet ms, verdana, arial, sans-serif", sequence: {actorMargin: 10, width: 100}}
---
sequenceDiagram
  actor p_singer as singer
  actor p_conductor as conductor
  participant p_rehearsals as rehearsals
  p_conductor->>p_rehearsals: plan_rehearsal: to plan a<br/>rehearsal
  Note right of p_rehearsals: • every singer is asked<br/>whether they will come
  p_singer->>p_rehearsals: reply: to say whether one will<br/>come
  p_conductor->>p_rehearsals: see_answers: to see who will<br/>come and who has not answered
```

You confirm the spec on its page in a browser. The agent runs `vademecum page`, or `vademecum page know_who_comes` for
one name, and gives you the address it prints. The page holds every drawing and the main answers; it is written into
your cache directory (or a temporary one), never into the project. Its pictures are drawn by Mermaid, a script the
page fetches from a CDN at a pinned version, checked by its hash, when you open it; the request carries nothing of the
spec. Without network the page shows each drawing as text.

For those who read the spec on GitHub, `vademecum draw` writes every drawing as one Markdown document that GitHub
renders ([Campfire's](examples/campfire/DIAGRAMS.md), a whole team chat product); wide drawings are shrunk there.
`vademecum sketch` prints the same drawings as plain text for a terminal.

## Status

- vademecum is not a service and runs no agents. It talks to no tracker and writes no tasks or tests; splitting the
  work into tasks is yours. It does not check the code against the spec, and runs no test: `vademecum covered` reads
  the names of scenarios and permission cases on the project's test files and says which names of the spec no test
  file it read carries ([`docs/building.md`](docs/building.md#tests-that-carry-the-names)). It is new and untried
  in use.
- `vademecum cases` lists the permission cases a system must pass, one test under each name, from who may do what.
  It is new and untried in use. What follows an action, rules and limits give no cases; a condition written as
  a sentence is listed apart, for a person to read.
- An early version: the vocabulary may still change. A spec that loads may still be wrong: the tool checks that
  names connect, not that sentences are true.
- No conversation with a real person has been tried. Spec first was tried once, on an invented system with
  a simulated person; the agent that then built from that spec, with nobody to answer, made 21 business decisions
  on its own, 14 where the spec had an open question. The guides now say to ask, with the answer the agent
  recommends, and wait, and to build nothing on a recommendation; what is built without an answer, where a project
  allows it, is written down as `assumed:`. Both options and the report of what the agent asked and decided are new
  and untried in use, and are the agent's own account.
- Describing an existing codebase was tried twice, and the guide was changed after each; the changed guide is
  untried.
- A feature was written into a spec once, by the agent that then built it; handing a scenario by name to another
  builder has not been tried. The draft and in-progress marks, `vademecum status`, the session-start hook and the
  sketches are new and untried in use.
- `vademecum page` is new and untried in use. It has been opened only in headless Chromium, with both examples:
  every drawing was drawn (29 on the Campfire page, 1 on a scenario of accounting). It has not been looked at in
  Firefox or Safari, nor on a phone.

The full record, with every known weakness and what is not built yet: [`docs/status.md`](docs/status.md).

## Install

The tool runs on Ruby 3.4 or newer and needs no gems beyond what comes with Ruby. Its launcher, `bin/vademecum`, is
POSIX `sh`: it takes the Ruby 4.0 that [mise](https://mise.jdx.dev) has installed, or else `ruby` on the path. It
installs nothing, tells mise not to install anything, and leaves out the Ruby settings of the project around it
(`RUBYOPT`, `RUBYLIB`, `GEM_HOME`, `GEM_PATH` and Bundler's). Without a new enough Ruby, `mise install ruby@4.0` adds
one next to the Rubies you have and changes no default. When the tool cannot run, it exits with code 69 and the
message says why; that is a setup step, or memory that has run out, not a mistake in the spec.

Without the plugin, the tool is `bin/vademecum` in a clone: `git clone https://github.com/tvq/vademecum`.

This repository's CI runs the tests, and a check that the examples load, on Ubuntu with Ruby 3.4, 4.0 and 4.1; that is
the only system it records the tool running on. Windows is untried and would need an environment with `sh`, such as
WSL.

A spec file is code: it runs when the tool loads it, and only its top level is checked beforehand. Load only a spec
you trust, as you would run only code you trust. With the plugin, the spec of the project is loaded when a session
starts.

## Commands

In a project the tool reads the spec in `vademecum/` (and `covered`, the names on the project's tests); a spec
elsewhere goes last, as `DIR`. It answers with `check`,
`status`, `about`, `who`, `may`, `scenario`, `gaps`, `covered`, `cases` and `stats`, and draws with `draw` and
`sketch`; `page` writes the spec, or one name, as a page for a browser, the one file the tool writes; `data` prints
the whole spec as one JSON document, for other programs ([`docs/data.md`](docs/data.md));
`vademecum --version` prints its version. What each one answers:
[`docs/words.md`](docs/words.md#what-the-tool-answers), or `vademecum` with no arguments. Exit codes: 0 answered
(also "not stated"), 1 the spec does not load, 2 the spec does not know the name, 64 wrong usage, 69 vademecum
cannot run here, 73 the page could not be written, 74 the answer could not be written to the output (a full disk).

From a clone, try them on the [examples](examples/README.md): `bin/vademecum status examples/campfire` shows the
22 open questions in the spec of a whole team chat product, 10 files and 322 statements, derived from its code and
never confirmed by its owner.

## Documentation

- [`docs/words.md`](docs/words.md): the vocabulary, 28 words with their options and rules. Binding.
- [`docs/extracting.md`](docs/extracting.md): from an existing codebase to a spec.
- [`docs/starting.md`](docs/starting.md): a new system, spec first, written with the person.
- [`docs/building.md`](docs/building.md): building from a spec, and writing a new feature into it first.
- [`docs/visualizing.md`](docs/visualizing.md): which diagram answers which question.
- [`docs/data.md`](docs/data.md): the spec as one JSON document for other programs, key by key.
- [`docs/status.md`](docs/status.md): what has been tried, the known weaknesses, what is not built.
- [`AGENTS.md`](AGENTS.md): for agents sent to this repository.

## Tests

```
for test in test/*_test.rb; do ruby "$test" || break; done
```

## Licence

MIT. See [`LICENSE`](LICENSE).
