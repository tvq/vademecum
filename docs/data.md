# The spec as data

`vademecum data` prints the whole loaded spec as one JSON document, for another program to read: a panel next to an
editor, a script that compares two versions of a spec. A person asks `about`, `who`, `scenario` and `status` instead.
This page names every key of the document and says what it means. The vocabulary itself is in [`words.md`](words.md).

The facts are those the other answers print, worked out once for both. A program that reads this document does not
have to read the prose, nor work out again who may do what.

```
vademecum data                  # the spec in vademecum/ of the current directory
vademecum data DIR              # a spec elsewhere
```

It writes no file. The exit codes are those of every command: 0 with the document on standard output; 1 when the spec
does not load, with nothing on standard output and the reason on standard error; 69 when vademecum cannot run here;
74 when the document could not be written to standard output, so that what came out is not whole.

**A vademecum that is too old** (before 0.0.4) does not know the command: it exits with 64, prints nothing on
standard output and its usage on standard error. A program that called `vademecum data` or `vademecum data DIR` and
got 64 says that vademecum has to be updated; the spec was not read and is not at fault. `vademecum --version` prints
which version is installed.

## General rules

- **Every key is always there.** A list with nothing in it is `[]`; a single value that the spec does not give is
  `null`; yes and no are `true` and `false`.
- **Order.** Records stand in the order in which the spec is loaded: `main.rb` first, then the other files by path, and
  each file from top to bottom. Where another order holds, the key says so.
- **Names** are strings without the colon: `:invoice` is `"invoice"`. A line break in a name is a space, but in
  a [free value](#free-values) a name stays exactly as written. **Sentences** are strings exactly as written, never
  shortened or put in other words.
- **Text is UTF-8.** A spec with any other text does not load. In the name of a file, a byte that is not valid
  UTF-8 becomes U+FFFD, the replacement character.
- **A statement inside another** stands inside the record of that one: a role in its actor, a step in its scenario.
- **Where the spec may give one name or several**, there is always a list: `by: :owner` is `["owner"]`.
  `in:` takes one name only, and its key is a list all the same: `in: :room` is `["room"]`.

### What the record of a statement always holds

| Key | Meaning | From |
|---|---|---|
| `name` | The name, for a word that introduces one. | written |
| `text` | The sentence, for a word that takes one; `null` where it is left out. | written |
| `because` | Why, as written after `because:`, or `null`. | written |
| `about` | The names after `about:`. | written |
| `area` | The area whose file the statement stands in, or `null` in a file without `area`. | written, once for the file |
| `at` | Where the statement stands: see [Positions](#positions). | computed |

The tables below do not repeat these keys. A smaller record, one that only points at a statement or lists a value,
holds the keys its table names and no others.

### Written or computed

The last column says where a value comes from. **Written**: it stands in the statement. **Computed**: the tool worked
it out, often from other statements. When one statement changes, computed keys may change in the records of statements
that nobody touched. [Comparing two documents](#comparing-two-documents) lists what to leave out.

### Conditions

`if` and `unless` are lists of terms; all the terms of a list count together, as they do in the spec. `[]` means that
there is no condition. In a record of `allow`, `bare` is `true` when both are `[]`. A term has one of these forms:

- `{"name": "issued", "sort": "state", "entity": "invoice"}`: a name. `name` is written, `sort` and `entity` are
  computed.
- `{"text": "the till is open"}`: a sentence.
- `{"entity": "user", "values": [{"name": "active", "sort": "state"}]}`: another thing that has one of these `values`.
  `if: { user: :active, room: :open }` gives two terms. Here `entity` is written and only `sort` is computed.

No term is a free value: a spec with anything else under `if:` or `unless:` does not load.

`sort` says what the name is:

| Sort | What the name is | `entity` |
|---|---|---|
| `state` | a state in the life of an entity | that entity |
| `kind` | a kind of an entity | that entity |
| `value` | a value of a feature | the entity that has the feature |
| `flag` | a flag | the entity that has it |
| `role` | a role of the actor the action is about | that actor |
| `setting` | a setting | `null` |
| `fixed` | a word of the vocabulary, `creator` or `own` | `null` |

### Free values

A default, and the inputs and the result of an example, may be a number, a sentence, a name, `nil`, `true` or `false`,
a range between two numbers, names or sentences (or with one end open), or a list or a hash of those; a spec with any
other object of Ruby there does not load. An amount is a number, written in the same way. `null`, `true`, `false`,
whole numbers, decimal fractions, strings and lists are written as JSON has them.
An object in a free value is always a tag, with exactly one key that says what the value is:

- `{"rational": [23, 100]}`: the exact number `0.23r`, as numerator and denominator.
- `{"name": "days"}`: a symbol.
- `{"hash": [[{"name": "net"}, 5], ["of", "a sale"]]}`: a hash, as a list of its pairs in its own order. The key and
  the value of a pair are free values themselves.
- `{"ruby": "1..3"}`: a range as a spec writes it (`0.5r..1.5r`), or a number that JSON does not have (`Infinity`).
- `{"ruby": "[...]"}` in place of a list, `{"ruby": "{...}"}` in place of a hash: it is cut there, because it stands
  inside itself or inside 20 others.

## Positions

`at` is `{"file": "rooms.rb", "line": 3, "last_line": 8}`. `file` is relative to the directory of the spec; `line` and
`last_line` are the first and the last line of the statement, its block included. When the spec was given as one file,
`file` is its name.

A statement inside another has a range of its own, within that of the other. To find what a line says, take the
innermost match: the statement with the smallest range that holds the line. Several statements may stand on one line.

Some records point at a statement that has its record elsewhere (those of `touching` and `holds`, for example), and
repeat its `at`. An effect said in another area stands under its action, with the file and lines where it is said.

Places in test files are different: `named_at` and `not_read`, under `covered`, are relative to the current directory.

## The document

| Key | Meaning | From |
|---|---|---|
| `format` | The number of this format: see [What `format` promises](#what-format-promises). | computed |
| `vademecum` | The version of the tool that printed the document. | computed |
| `product` | The product, one record. | written |
| `areas` | The areas. | written |
| `actors` | The actors, with their roles. | written |
| `externals` | The outside services. | written |
| `entities` | The places and the things. | written |
| `actions` | The actions. | written |
| `events` | The events. | written |
| `scenarios` | The scenarios. | written |
| `journeys` | The journeys. | written |
| `rules` | The rules. | written |
| `limits` | The limits. | written |
| `settings` | The settings. | written |
| `questions` | The questions, all of them. | written |
| `status` | What waits. | computed |
| `gaps` | Where the spec is silent. | computed |
| `covered` | What the test files name. | computed |

The product, an area and an outside service hold only the keys that every statement has.

## Actors

| Key | Meaning | From |
|---|---|---|
| `roles` | The roles, each a record with `is`. | written |
| `is` | In a role: the other role that it also is, or `null`. | written |

An actor also holds every key under
[What an actor, a place and a thing say of themselves](#what-an-actor-a-place-and-a-thing-say-of-themselves).

## Entities: places and things

| Key | Meaning | From |
|---|---|---|
| `word` | `place` or `define`. | written |
| `in` | The name after `in:`, in a list of one; `[]` without `in:`. | written |
| `of` | The names after `of:`. | written |
| `place` | The place it lives in, found by following `in:` upwards, or `null`. A place that lives nowhere has `null`, not itself. | computed |
| `place_area` | The area of that place, or `null`. | computed |
| `accessed_by` | Who belongs to a place: records with `who` and `through`. `[]` for a thing. | written |
| `who` | In a line of `accessed_by`: the actors and roles that may belong. | written |
| `through` | In a line of `accessed_by`: the thing that one has to have to belong, or `null`. | written |
| `kinds` | The kinds, each `name`, `text`, `because`, `about` and `at`; the last three are those of the line that lists them. | written |

### What an actor, a place and a thing say of themselves

| Key | Meaning | From |
|---|---|---|
| `links` | The `one` and `many` lines, in the keys below. | written |
| `states` | The states of its life, each `name`, `text`, `because`, `about`, `initial` and `at`; `because`, `about` and `at` are those of the line that lists them. | written |
| `initial` | In a state or a value of a feature: it starts as this one when no condition says otherwise. | computed |
| `starts_as` | The `starts_as` lines: `value`, `if`, `unless`. | written |
| `value` | In a line of `starts_as`: the state, or the value of a feature, that it starts as. | written |
| `features` | The features (`states` with a name and a sentence), each with its `values`. | written |
| `values` | In a feature: its values, each `name`, `text`, `because`, `about` and `initial`; `because` and `about` are those of the feature. | written |
| `flags` | The flags. | written |
| `starts` | The states its life may start in, the initial one first: also those of a `starts_as` with a condition, and those an action creates it in. | computed |
| `lost` | The states that nothing leads to and that it does not start in. | computed |
| `created_as` | What the actions that create it say the new one is: `value`, `action`, `at`. It covers the values of features too. | computed |
| `moves` | What moves its life, in the keys below. | computed |
| `touching` | What is done to it: an object with `creates`, `reads`, `changes`, `deletes` and `on`, each a list of `word`, `name`, `said_by` and `at`. | computed |
| `holds` | The places and things that live in it or are its (`in:`, `of:`): `word`, `name`, `at`. | computed |
| `linked` | The lines of other entities that lead to it (one or many): `entity` (whose line it is), `word`, `name`, `at`. | computed |

A record of `links`:

| Key | Meaning | From |
|---|---|---|
| `word` | `one` or `many`. | written |
| `is` | What stands in this role, or `null`. | written |
| `target` | The entity it leads to: that of `is`, or the one that a bare name names. `null` for information. | computed |
| `optional` | `optional: true` is written. | written |
| `sort` | `link` when it leads to an entity, `info` when it is information. | computed |

A record of `moves`, one for each statement that moves the life. It repeats what that statement says, `because` and
`about` included, and its `at` is that of the statement:

| Key | Meaning | From |
|---|---|---|
| `from` | The states it moves from: those of `from:`, else those that its `if:` names. `[]`: from any. | computed |
| `to` | The states it moves to: the names after `to:` that are states of this life. A value of a feature, which an effect may set in the same `to:`, is left out; the `to` of the effect itself has it. | computed |
| `moved_by` | The action or event that moves it, as `word` and `name`. | computed |
| `said_by` | The word of the statement that says it: `action`, `event` or `effect`. With `effect`, `moved_by` is the action or event that the effect belongs to. In `touching` it means the same, for `word` and `name`. | computed |
| `if`, `unless` | The conditions of that statement. | written |

## Actions and events

| Key | Meaning | From |
|---|---|---|
| `word` | `action` or `event`. | written |
| `touches` | What it does to the thing: `creates`, `reads`, `changes`, `deletes` or `on`. | written |
| `entity` | The thing it does it to. | written |
| `from`, `to` | The names after `from:` and `to:`. | written |
| `via` | The outside service, or `null`. | written |
| `effects` | Everything that follows, in the keys below: first the effects in its block, then those said apart from it, in other areas. | written |

An action also holds:

| Key | Meaning | From |
|---|---|---|
| `by` | The names after `by:` in the header. `[]` when only the block says who may. | written |
| `if`, `unless` | The conditions in the header. | written |
| `also_outside` | `also_outside: true` in the header. | written |
| `gate` | The place one must belong to, or `null`. | computed |
| `allow` | Every way to be allowed, in the keys below. That of `by:` is one of them, with the `at` of the action, so that who may is read in one place. | written |
| `never` | The `never` lines: `if`, `unless`. They win over every way to be allowed. | written |

A record of `allow`:

| Key | Meaning | From |
|---|---|---|
| `who` | The actors and roles it names. | written |
| `heirs` | Who gets it without being named: the roles of a named actor, and the roles that are also a named role (`is:`). | computed |
| `if`, `unless`, `also_outside` | As written on the line. | written |
| `bare` | It has no condition of its own, whatever the gate. It makes the "yes" in the table of who may do what that `draw` and `sketch` print. | computed |
| `always` | `vademecum who` prints "no conditions" for it: it has no condition of its own, and the action has no gate. With a gate it is `false`, also when the line says `also_outside: true`: then `also_outside` tells that those outside the place may too. | computed |

Neither `bare` nor `always` counts what `from` and `never` say.

A record of `effects`:

| Key | Meaning | From |
|---|---|---|
| `touches`, `entity` | What the effect does to which thing, or `null` for both. | written |
| `to` | The states or values of a feature it sets. With several, the thing ends in one of them. | written |
| `sets`, `clears` | The flags it sets and clears. | written |
| `via` | The outside service, or `null`. | written |
| `if`, `unless` | When it follows. | written |
| `only` | The only values that can be chosen. | written |

## Scenarios and journeys

| Key | Meaning | From |
|---|---|---|
| `hero` | Who it is about. | written |
| `status` | In a scenario: `draft` or `in_progress`, as written after `status:`. Without `status:` it is `done`, a word of the tool that no spec can write. | written, except `done` |
| `steps` | In a scenario: its steps, in the keys below. | written |
| `through` | In a journey: its scenarios, in order. | written |
| `areas` | The areas it goes through. | computed |
| `along` | What stands along the way: `events` and `rules` as names, the limits among the `rules`, and `questions` as records. | computed |

`areas` lists the area of the scenario itself, then those of the actions its steps use, each once; for a journey, its
own, then those of its scenarios, then those of their actions. It is `[]` when none of these statements stands in
a file with an `area`. That is when, and only when, `vademecum scenario` prints "areas: the whole product".

A record of `steps`:

| Key | Meaning | From |
|---|---|---|
| `number` | Its place in the scenario, from 1. | computed |
| `who` | Who takes the step. | written |
| `action` | The action, or `null` for a step outside the system: then `text` says what happens. | written |
| `if` | What the step is taken for: a kind, a state, a value of a feature, a flag or a role. `[]` for a step outside the system, which cannot have one. | written |
| `allow` | How whoever takes the step may take it: the records of the action's `allow` that name them or a role they are, without those said for another kind or state than the step is taken for. `[]` for a step outside the system. | computed |
| `never` | The records of the action's `never`, without those said for another kind or state than the step is taken for. | computed |
| `effects` | What follows at this step: the effects of the action, without those said for another kind or state than the step is taken for. | computed |

## Rules, limits, settings and questions

| Key | Meaning | From |
|---|---|---|
| `source` | In a rule: where it comes from, or `null`. | written |
| `formulas` | In a rule: its formula, in a list of one; `[]` without one. `text` is the source code, whole lines, also when it takes several. | written |
| `examples` | In a rule: the examples. | written |
| `inputs` | In an example: an object with the inputs by name, each a free value. The object itself is a record, not a tag. | written |
| `gives` | In an example: the result, a free value. | written |
| `amount` | In a limit, and in its `per`: how much, a free value. | written |
| `unit` | In a limit, and in its `per`: the unit. | written |
| `per` | In a limit: per how long, `amount` and `unit`, or `null`. | written |
| `by` | In a setting: who sets it. | written |
| `default` | In a setting: what is written after `default:`, a free value. | written |
| `default_stated` | In a setting: `default:` is written. It tells `default: nil` from no default. | written |
| `recommended` | In a question: what is written after `recommended:`, or `null`. It is not an answer. | written |
| `assumed` | In a question: what is written after `assumed:`, or `null`. | written |

## Status: what waits

The same as `vademecum status`, in its order: what holds up a scenario in progress comes first, then what holds up
a draft, then the rest.

| Key | Meaning | From |
|---|---|---|
| `assumed` | The questions with `assumed:`, to be confirmed first. Here a list of records; in a question, a sentence. | computed |
| `questions` | The other questions. In a scenario listed here: the questions along its way. | computed |
| `in_progress` | The scenarios in progress: `name`, `hero`, `text`, `questions`, `at`. In a question listed here: the names of those it stands along the way of. | computed |
| `drafts` | The same for the drafts. | computed |

A question said twice on one line, word for word, stands twice under `questions` of the document. Here it stands once
when it is along the way of a scenario in progress or of a draft, and twice when it is along none.

## Gaps

A list with every kind of gap the tool knows, in its own order, also a kind with nothing found.

| Key | Meaning | From |
|---|---|---|
| `kind` | The kind: `uncreated`, `no_leaving`, `open_door`, `orphans`, `one_sided`, `unreachable`, `unnamed` or `no_scenario`. | computed |
| `label` | The heading that `vademecum gaps` prints for it, in English. | computed |
| `found` | The gaps: `name`, `detail`, `questions` and `at`. | computed |
| `detail` | What is missing, a sentence of the tool in English. | computed |
| `questions` | The questions about the same name. Whether one is about this very gap is for a person to judge. | computed |

## Covered: what the test files name

The same as `vademecum covered` without names. It reads the test files under the **current directory**, not those next
to the spec, so run `data` from the root of the project. A name in a test file says that somebody wrote it there, not
that a test passes. What is read, and how a test names a scenario or a case, is in
[`building.md`](building.md#tests-that-carry-the-names).

| Key | Meaning | From |
|---|---|---|
| `looked` | How many files and directories were looked at. | computed |
| `read` | How many test files were read. | computed |
| `alone` | The spec is one file in the current directory, so the files next to it were not read as tests. | computed |
| `away` | `null`, or why no test was looked for: `given`, `why`, `instead`. | computed |
| `given` | The spec as it was given on the command line. | computed |
| `why` | Where the spec stands: it is the current directory `itself`; it lies `elsewhere`, outside it; it lies `below`, deeper in it; or it is a file `within` a directory that stands in it. | computed |
| `instead` | In `away`: the directory to give, when `why` is `within`, else `null`. In a case that the spec does not have: the case with the other verdict, or `null` when the spec does not have that one either. | computed |
| `not_read` | What was found and not read, by why: `document` (a document or report in a test directory), `large`, `binary`, `unreadable`, `link`, `project` (another project). Each is a list of paths. | computed |
| `scenarios` | Every scenario: `name`, `status`, `usable`, `named_at`, `at`. | computed |
| `usable` | The name can stand in the marker `scenario :NAME`: it has only letters, digits and `_`. | computed |
| `named_at` | The places in test files that name it, each `file` and `line`. | computed |
| `actions` | Every action with its permission cases: `name`, `standing`, `held_by`, `cases`, `readings`, `unusable`, `at`. | computed |
| `standing` | How far the scenarios that use the action have come: `done`, `in_progress`, `draft`, or `none` when no scenario uses it. | computed |
| `held_by` | The questions that hold its cases, `text` and `at`: no test is expected until the owner answers. | computed |
| `cases` | The cases: `name`, `who`, `allowed`, `named_at`. | computed |
| `allowed` | The system carries the action out (`true`) or refuses it (`false`). | computed |
| `readings` | How many things are left to a reading, so that they give no case. | computed |
| `unusable` | How many cases stand under names that cannot be used. | computed |
| `strangers` | What test files name and the spec does not have: `scenarios` (`name`, `known`, `near`, `named_at`) and `cases` (`name`, `action`, `instead`, `named_at`). | computed |
| `known` | What else in the spec has this name, `sort`, `entity` and `at`, or `null`. | computed |
| `near` | A scenario that may be meant, or `null`. | computed |
| `nameless` | `readings` and `unusable`, summed over all actions. | computed |

In `known`, `sort` is the word that introduces the name (`action`, `define` and so on) and `entity` is `null`; for
a name that belongs to an entity, `sort` says what it is there (a state, a flag and so on) and `entity` whose it is.

**A spec directory that stands alone**, taken out of its project, gives an answer and no error: `read` is 0, every
`named_at` is `[]` and nothing is a stranger. The scenarios and the actions are listed all the same.

## Comparing two documents

To say which statements a branch changed, compare the records of the two documents by name, and those without a name
(effects, `allow` and `never` lines, steps, questions) by what they say. Leave out what is computed: a difference there
may be a consequence of a change made elsewhere.

- Everywhere: `at`, which moves when a line is added above; and in a condition the `sort`, and the `entity` of a term
  that has a `name`.
- In an actor, a place and a thing: `place`, `place_area`, `initial`, `starts`, `lost`, `created_as`, `moves`,
  `touching`, `holds` and `linked`; in a link, `target` and `sort`.
- In an action: `gate`; in a row of `allow`, `heirs`, `bare` and `always`.
- In a scenario and a journey: `areas` and `along`; in a step, `number`, `allow`, `never` and `effects`.
- The whole of `format`, `vademecum`, `status`, `gaps` and `covered`.

The order of states, kinds and values is written: the first state is the initial one unless `starts_as` says otherwise.

Some statements appear in more than one place: an effect, an `allow` and a `never` line under their action and in the
steps that use it, a question under `questions`, `along`, `status` and `gaps`, a possibility in the header of an action
(`by`, `if`, `unless`, `also_outside`) and in `allow`, the `because` and `about` of a `kinds` or `states` line in every
value it lists. Count each once. An effect added in another file is a change of
that effect, not of the header of its action. To show the consequences too, compare the keys left out, apart from the
changed statements.

## What `format` promises

`format` is 1. It is raised when a key is removed or changes its meaning, and not when a key is added. So a program
checks the number, and passes over a key it does not know. A vademecum before 0.0.4 prints no document and so no
`format`: it exits with 64, as said [at the top](#the-spec-as-data).

## What is not in it

- What `vademecum cases` says beyond the names: the words of each case, and the text of what is left to a reading.
- The shares that `vademecum covered NAME…` works out from the names given to it.
- What would close a gap, beyond the sentence in `detail`.
- The questions of a single step: `along` holds those of the whole scenario.
