# From an existing codebase to a spec

This guide is for an AI coding agent (or a person) asked to describe a system that already exists: read the code,
write down what the system is, and hand the owner a spec they can check. Read [`words.md`](words.md) first; it is the
vocabulary and it is binding. Look at [`examples/campfire`](../examples/campfire) to see what the result looks like for
a real product (about 8 000 lines of Ruby in 64 models and 56 controllers, plus views and JavaScript): 10 files,
322 statements.

## How to start

The person who wants the spec clones this repository next to their project and gives an agent one instruction:

> Read `<path to vademecum>/docs/extracting.md` and follow it to describe this project. Write the spec into
> `vademecum/`. Show me `main.rb` and the list of areas before you go on.

The tool is `<path to vademecum>/bin/vademecum`. It needs no gems beyond what comes with Ruby and finds its own Ruby:
the Ruby 4.0 that mise has installed, or else `ruby` on the path, 3.4 or newer. If it exits with 69 it cannot run here,
and the message says why (no Ruby 3.4 or newer, a `ruby` on the path that does not start, no Prism, its own files not
found, memory that has run out); show the owner the message. It is neither a mistake in the spec nor a fault to work
around in the spec. In Claude Code the repository installs as a plugin, which puts `vademecum` on the path and makes
this guide available as a skill; see the [README](../README.md).

The spec lives in a directory of its own at the root of the project it describes. This guide calls it `vademecum/`.
Do not use `spec/`: in most projects that name is taken by tests. Run the tool from the root of the project: without
a directory it reads `vademecum/` there, so the commands below leave the directory out. In `covered`, in `cases`
with one argument, and in `draw map` with one argument after `map`, the last argument is a directory only when it
is written as a path (`./vademecum`); otherwise it is a name.

## What you deliver

1. A directory of spec files that loads: `vademecum check` prints no error.
2. A hand-over report for the owner (see [the last step](#7-hand-over)): what you covered, how much of it was
   checked again, what the code does not say, and which sentences are your proposals rather than facts.

The spec is not the documentation of the code. It says who uses the system, what exists in it, what can be done, who
is allowed, what follows and which rules always hold, in words the business owner would use. A reader who has never
seen the code must understand every line.

## Ground rules

1. **The code is the evidence.** Every sentence you write is backed by something you read: a model, a policy or
   permission check, a validation, a job, a test, a migration, a text shown to the user. If you cannot point at it,
   do not write it.
2. **Never invent, never smooth over.** Code says what happens, rarely why, and never what was meant but not built.
   Whatever the code does not answer becomes a `question`, not a sentence. A bug or an odd behaviour is written as it
   is, with a `question` asking whether it is intended.
3. **Business level only.** No table or class names, data types, endpoints, screens, buttons, queues or frameworks.
   Write "a link valid for 15 minutes", not "a signed token with a 15-minute TTL".
4. **One name for one thing.** Names are English symbols taken from the language the team already uses (model names,
   words in the interface). A name is unique in the whole product. Sentences are written in the language of the
   owner, whatever that is.
5. **Existing documents are leads, not evidence.** A README, a wiki page or an older description tells you where to
   look. Check each claim against the code. Where they disagree, the code wins and the disagreement becomes a
   `question`.
6. **Read only.** Do not run the project, its migrations or its scripts, and do not connect to its services. Do not
   copy secrets, or real names, addresses or other personal data from fixtures and seeds into the spec.
7. **Do not guess the tool either.** When `vademecum` rejects a line, read the message (file, line, what is wrong, the
   nearest name) and fix the line. Never make an error go away by deleting the fact.

## Where the code says what

| In the code | In the spec |
|---|---|
| Login, sessions, roles, admin flags, API keys | `actor`, `role`; an account that can be suspended has `states` |
| Mail, push, payment, storage and other outside services; API clients | `external`; actions and effects that use one say `via:` |
| What people belong to, and what scopes what they see: organisation, workspace, project, room; "current account" in every query | `place` with `accessed_by … through:`. When one installation serves one account, that account is the product itself, not a place; the places are what people belong to inside it |
| Models, tables | `define`, with `in:` (where it lives) and `of:` (whose it is) |
| Associations | `one`, `many`; a plain attribute the business talks about is `one :name, "sentence"` |
| Enum columns, status fields, state machines | Three different things; see [States, kinds and features](#states-kinds-and-features) |
| Boolean columns | `flag` |
| Controllers, service objects, commands, mutations | `action`: one per business verb, not one per endpoint |
| Policies, abilities, guards, `before_action`, scopes | `by:` or `allow` lines with `if:` and `unless:`; hard refusals are `never … because:` |
| Callbacks, observers, broadcasts, notifications, enqueued jobs | `effect` lines of the action that triggers them |
| Scheduled jobs, incoming webhooks, timeouts, expiry | `event` |
| Validations with numbers, rate limiters, page sizes, retention periods, token lifetimes | `limit` |
| Feature switches and settings somebody can change | `setting` with `by:` and `default:` |
| Invariants, calculations, legal requirements | `rule`; a calculation gets `formula` and `example`, with examples taken from the unit tests |
| End-to-end and system tests, onboarding guides, the order of screens | `scenario`, `journey` |
| TODO and FIXME notes, dead branches, behaviour that contradicts the documents | `question` |

## Procedure

Work in passes. After each file run `vademecum check` and fix what it reports before going on. One mistake
can produce several errors (a name introduced twice also breaks every line that points at it): fix the first one and
check again.

The tool reads your sentences back inside its own: an action as "`issue`: to issue an invoice", the goal of
a scenario as "as `:owner` I want to get paid for the work done". So write the definition of an action and the goal
of a scenario as an infinitive with "to", and a thing as a noun phrase. Read them back with `vademecum scenario` to
hear whether they work.

### 1. Survey

Read the entry points before the details: README, routes or the API surface, the main navigation, the list of models,
the permission layer, the job schedule, the list of outside services. Then write down:

- what the product is, in one sentence;
- who uses it and in which roles;
- what stands outside it;
- the areas: five to twelve chapters a newcomer would expect, named after what people do there (`rooms`,
  `invoicing`), not after directories of the code. The name of an area cannot also be the name of a thing: with
  a thing called `search`, the area is `searching`.

Write `main.rb`: `product`, every `actor` with its roles and states, every `external`. Put a comment at the top
saying which code this was derived from (repository and revision) and that the owner has not confirmed it yet.

**Stop here: show the owner the product sentence, the actors and the list of areas, and wait for the answer.** This
is the cheapest place to be corrected. Go on without an answer only when you were told that nobody will give one.
If another agent started you, hand these three back to it and stop, unless it told you to go on. The hand-over
report says what was shown and what came back.

### 2. One area at a time

For each area write one file that opens with `area :name, "sentence"`, in this order:

1. **Places and things.** What exists, where it lives (`in:`), whose it is (`of:`), what it has (`one`, `many`),
   its kinds, states and flags. Keep the block of a thing to what the thing is; what can be done with it goes into
   actions.
2. **Actions.** For every business verb: which one thing it creates, reads, changes or deletes, who may (`by:` for
   one possibility, `allow` lines for several) and what follows (`effect`, one claim per line). Read the permission
   code line by line: a condition about the thing (`if: :draft`) is not the same as a condition about who acts
   (`if: :creator`, `if: :own`), and both differ from the rule that one must belong to the place.
3. **Events.** What happens without anybody acting.
4. **Rules, limits and settings** that belong to this area, each with `about:`.
5. **Scenarios.** Why somebody comes here and in which steps they get it. Each step invokes an action, so every
   action should appear in at least one scenario. The goal of a scenario ("to give the whole team a place for one
   topic") is rarely in the code. Take it from tests, guides or texts in the interface when they state it.
   Otherwise write your best reading and list the scenario as a proposal in the hand-over report. Write no
   `status:`: the system does it, so a scenario the owner has not confirmed yet is not a draft.
6. **Questions.** What you looked for in the code and did not find, each with `about:` the name it concerns.

Things that concern the whole product go into files without `area`: journeys and scenarios that cross several areas
into `scenarios.rb`, open questions about the whole into `questions.rb`.

**Which area a thing belongs to.** A thing is introduced once, in the area where it is created and managed. Its
kinds, states and flags stand there too, even when another area is the one that uses them: membership of a room
carries the "unread" mark although notifications read it. The other area adds rules and effects about it.

**Effects across areas.** When an area adds a consequence to an action of another area (posting a message also
notifies people), it does not reopen the other file. It writes `effect :post, "…"` in its own file. That works only
when the other action exists, so extract areas in the order they depend on each other: who people are, where they
belong, what they do there, what follows elsewhere. If the action belongs to an area you have not written yet, do
not invent it to have something to hang the effect on. Keep a list of effects owed, add each one when its area is
written, and put what is left into the hand-over report.

**Every place that does the same thing.** The code may perform one business verb in more than one place: a second
interface, an API beside the pages, an import. They need not do it the same way, and the first one you find is not
the truth about the others. Search for all of them before you write the action, and note which you read (step 3).
A difference by who acts or by what the thing is becomes an `allow` line or a condition on an `effect`. Where the
places differ only by the interface through which the thing is done, write what every one of them does, and for
each difference add a `question` about the action that tells what happens on each side. The spec has no word for an
interface, so no statement can carry such a difference; the question carries it until the owner says what is meant
([`building.md`](building.md#what-the-spec-does-not-tell-you): a choice of interface must not change what follows).

#### States, kinds and features

A column with a fixed list of values is one of three things, and the choice decides what the tool can check:

- **The life of the thing** (draft, issued, paid): `states :draft, :issued, :paid`. Actions and events move the thing
  with `from:` and `to:`; the tool draws the life and reports a state nothing leads to. A thing has one life.
- **A kind** (an open, a closed or a direct room): `kinds`. A thing is of one kind, and conditions can name it
  (`if: :direct`). Use it when the value says what the thing is rather than where it is in its life. If a kind can
  be swapped in some cases (an open room can be made closed, a direct one never), keep `kinds`, say the swap in an
  `effect` of the action that does it, and write a `never` for what cannot change.
- **A feature beside the life** (how much somebody wants to be notified): `states :involvement, "sentence",
  everything: "…", nothing: "…"`. A value is set by an effect with `changes:` and `to:`, not by `from:` and `to:`
  in the header of an action.

The tool takes the first state listed for the one a thing starts in, and the first value listed for a feature,
unless `starts_as :value` without a condition names another. Write that line where the thing starts in another one:
states without a sentence stand before those that have one, so the initial state cannot always come first. The
first one listed is then like the others: in a life, something has to lead to it, or `vademecum gaps` reports it.
A state named by `starts_as :value, if: …`, or by `if:` on the action that creates the thing, is one more start and
does not take the initial one away. On the action that creates a thing, `if:` also says of what kind the new one
is: `creates: :room, by: :member, if: :direct` means the new room is direct.

### 3. Keep a trail

While the owner has not confirmed the spec, say where each fact comes from, so a reviewer can check it in a minute.
A Ruby comment is enough, and the tool ignores it:

```ruby
# app/policies/room_policy.rb, test/system/rooms_test.rb
action :create_room, "to open a room", creates: :room do
```

Name files, not line numbers: line numbers are stale after the next commit. For permissions, limits and anything
surprising the trail is required; for the rest it is welcome. The trail says where you looked, not that the sentence
is true: name every place you read for the statement, and expect whoever checks it to search the code again.

### 4. Close what the code can close

Run `vademecum gaps`. A gap is a place where the spec is silent: a thing nobody creates, a state nothing leads
to, an action no scenario uses. For each one, go back to the code:

- the code has the answer: write the sentence;
- the code has no answer: leave the gap and add a `question … about:` the same name.

Do not close a gap with a sentence you made up. A visible gap is a correct result; an invented sentence is a wrong
one, and nobody will find it later.

### 5. Check your own work with the tool

Read the spec back through the tool, the way its readers will:

- `vademecum may ROLE` for every actor and role: is this really everything they may do, and nothing more?
  Compare with the permission code, not with your memory of it.
- `vademecum who ACTION` for every action that has conditions: the tool also prints the gate of the place
  ("only when they belong to the room"). Is that true in the code?
- `vademecum about THING` for the main things: who creates, reads, changes and deletes them, and what they start as.
- `vademecum scenario NAME` for every scenario: does the story read as something a person would do?
- `vademecum draw states NAME` for every thing that has a life, and `vademecum draw scenario NAME` where a story is
  hard to follow. Count the starts (`[*] -->`): a start you did not mean is a mistake in the spec, and
  [`visualizing.md`](visualizing.md#states-the-life-of-a-thing) says where it comes from. A state nobody can leave
  or a scenario with one step is usually a sign that something is missing.

Mistakes seen most often:

- a permission written for a role when the code checks the state of the thing, or the other way round;
- "any member may", when the code requires belonging to the place;
- a fact copied from a document that the code contradicts;
- an `effect` that is really a `rule` (it always holds, whatever the action);
- a description of the screen instead of the behaviour;
- one action split into its endpoints, or two different actions folded into one verb;
- a scenario goal that repeats the action ("to edit the profile") instead of saying what the person wants;
- a sentence true on one path through the code written as general ("always", "nowhere");
- what a form offers written as a `limit` or a `rule`, when the request itself checks less;
- an `effect` without the state it depends on: look in the code at what happens to the thing in every other state;
- `by:` on a `setting` written from a guess: when the code only reads the setting and nothing in it switches it,
  the code does not say who sets it, and that is a `question`.

### 6. Have one area checked against the code

Whoever wrote a sentence reads the code through it, so a second reading by its author finds little. Where you can
start another agent, give it `words.md`, the ground rules above, `main.rb`, the file of one area and the code, and
not your notes. Take the area where a mistake would cost the owner most: usually the one that decides who may do
what, or the one that moves money. The other agent is to refute, not to confirm:

- a verdict for every statement that claims something (confirmed, partly right, refuted, not in the code), with the
  lines of code that show it, found by its own search and not through the trail;
- then, from the code side: what the code of the area does and the file does not say.

Each finding is a lead, like a document: read the quoted code, then correct the sentence, add the missing one or
make it a `question`. Where you cannot start another agent, do the same yourself, from the code to the spec, and
say in the report that nobody else has.

### 7. Hand over

Write a short report for the owner, in their language:

- **Shown at the start:** what the owner saw before the areas were written (the product sentence, the actors, the
  list of areas) and what they changed. If nobody saw them: these three as you assumed them.
- **Covered:** the areas, with the directories of code you read for each; `vademecum stats`, and for an area above
  about eighty statements one line on why it is one.
- **Not covered:** parts of the code you did not read or could not understand.
- **Checked:** which area was checked against the code again, and by whom (you, or somebody who had not written
  it); of how many statements, how many were confirmed, partly right, refuted and not in the code, and how many
  things the code does that the file did not say. The other areas were not checked: offer the owner the same for
  them.
- **Open questions:** the `question` lines, the important ones first, each with the answer you would give and why,
  where you have one, written into the spec as `recommended:` with `because:`; where you have none, say so. Never
  `assumed:`: in a spec described from code, what the code does is a sentence (ground rule 1), or one of the proposals
  below.
- **Gaps:** the output of `vademecum gaps`, by kind.
- **Proposals:** every sentence that is your reading and not a fact from the code, above all scenario goals and
  journeys. The owner confirms or rewrites them.
- **Surprises:** behaviour you wrote down as it is and suspect is not intended.
- **What the vocabulary could not say:** each place where you wrote the nearest true thing instead (see below),
  and the effects still owed to areas you did not extract.

Confirm the spec with the owner on its page: run `vademecum page` and give them the address it prints. Each drawing
stands there at the full width of the page, with its sketch for where the picture does not come, and each scenario
with its story. For those who read the spec on GitHub you may also write the drawings next to it,
`vademecum draw > vademecum/DIAGRAMS.md`; wide drawings are shrunk there. The spec is confirmed only when the owner has
read it. Until then say so in the comment at the top of `main.rb`.

After handing over, offer the owner a short note for the project's agent instructions file (`CLAUDE.md`, `AGENTS.md`
or whatever the project uses), so that later sessions know the spec is there and ask it. Write the note only when the
owner says yes. Where vademecum is not installed as a plugin, add where its clone is, so that the tool and the guide
can be found:

```markdown
## Business spec
What this system does, who may do what and what follows is described in `vademecum/`, a vademecum spec.
Ask the tool, not the code or your memory: `vademecum about NAME`, `vademecum who ACTION`, `vademecum may ACTOR`,
`vademecum scenario NAME`. "Not stated" means nobody has decided yet: ask a person, do not fill it in yourself.
A change of behaviour starts from the spec, as vademecum's `docs/building.md` describes (the vademecum skill has it).
At the start of a session run `vademecum status` and tell the person what waits.
```

## Large codebases

- Do the survey and `main.rb` once, and keep them stable. Then extract area by area; do not try to hold the whole
  system in your head.
- Areas can be extracted in parallel by several agents. Give each one `words.md`, this guide, `main.rb` and the
  directories of its area, and one rule: introduce only names of your own area, and point at names of other areas
  without redefining them. The tool reports a name introduced twice and a name nobody introduced, so conflicts show
  at the first `check` of the whole. Each of them starts at step 2 with the `main.rb` it was given, does steps 2 to
  5 for its area and hands its file back; steps 6 and 7 are done once, for the whole.
- When an area grows past about eighty statements (as `vademecum stats` counts them, block lines included), ask
  whether it is two. The largest area of the Campfire example has 70. An area you keep as one above that size gets
  a line in the report that says why.
- Say honestly how far you got. A spec of three areas that are right is worth more than a spec of ten that are
  guessed.

## What the vocabulary cannot say yet

Write these as the nearest thing that is true, and list them in the hand-over report. They are limits of the tool,
not questions for the owner of the system. A limit you meet that is not listed here is a problem of vademecum: offer
to report it, as [A problem with vademecum itself](../skills/vademecum/SKILL.md#a-problem-with-vademecum-itself) says.

- A limit counts in a fixed list of units (seconds, minutes, hours, days, characters, kilobytes, attempts, requests,
  queries). For another unit (messages, people, megabytes), write a `rule` with the number in its sentence.
- `if: :creator` means whoever created the thing of this action. For the creator of something else (who may add
  people to a room: the creator of the room, while the action creates a membership), write the condition as
  a sentence: `allow :member, if: "they created the room"`.
- An action names exactly one thing. When it touches several, name the main one and say the rest in `effect` lines,
  which may name another thing with `creates:`, `changes:` or `deletes:`.
- There is no word for a screen, a report layout or a data format, on purpose.
