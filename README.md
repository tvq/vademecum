# vademecum

One description of what a software system is: who uses it, what exists in it, what can be done, who is allowed,
what follows and which rules always hold. It is written in a small Ruby vocabulary and has no implementation in it.
A tool loads it, checks that every name connects, shows where it is silent, answers questions about it and draws it.

A *vademecum* (Latin *vade mecum*, "go with me") is a handbook one keeps at hand and consults instead of guessing.
A spec in this vocabulary is that for a software system: it travels with the project, and whoever builds or changes
the system looks things up in it.

## What it looks like

```ruby
actor :owner, "a business owner"
actor :accountant, "an accountant from an accounting office"

place :company, "the business owner's company" do
  accessed_by :owner, :accountant, through: :access
end

define :invoice, "a sales document issued to a customer", in: :company do
  one    :buyer, "the buyer", is: :customer
  states :draft, :issued, :paid
end

action :issue, "to issue an invoice", changes: :invoice, from: :draft, to: :issued, by: :owner
action :book,  "to book an invoice",  on: :invoice, by: :accountant, if: :issued

scenario :get_paid, :owner, "to get paid for the work done" do
  step :owner,      :issue
  step :accountant, :book
end

question "May the accountant book an invoice that is already paid?", about: :book
```

That is shortened from [`examples/accounting`](examples/accounting/accounting.rb), which is 70 lines and loads as
it stands. Names are symbols and are introduced once; sentences are in the language of the people who own the
system. Then you ask:

```
$ bin/vademecum who book examples/accounting
:book — action (accounting.rb:42)
  to book an invoice
  acts on :invoice
Who may:
  :accountant  if :invoice is :issued; only if they belong to :company: they have :access   (accounting.rb:42)
Nobody else: whoever by: or allow does not name is not allowed.

$ bin/vademecum about vat_rate examples/accounting
:vat_rate is not a name in the spec.
The spec does not know it. Do not guess and do not add it yourself: ask the owner of the spec.
```

The second answer exits with code 2. It is the point of the whole thing: a reader, human or not, learns that the
spec has no answer instead of making one up.

## Who reads a spec

- **A person who opens a project** and wants to know what it is in an hour, not in a month.
- **AI agents that build or change the software.** They ask the tool, build what the spec says, and stop to ask
  a person where it says nothing.
- **Tools.** Diagrams are drawn from the spec today. User stories, end-to-end tests and coverage can be derived
  from scenarios, whose names are stable; those generators are not built yet.

## Install

The tool needs Ruby 3.4 or newer and no gems. We recommend [mise](https://mise.jdx.dev) for Ruby:

```
mise install ruby@4.0
```

This installs Ruby 4.0 next to the Rubies you have and changes no default: not the global Ruby, not the Ruby of any
project. According to mise's documentation, it takes a precompiled Ruby where one exists for your system and compiles
one otherwise.

`bin/vademecum` is a short `sh` script that picks its own Ruby, so a project that pins another Ruby does not get in
the way. It takes the Ruby 4.0 that mise has installed (it asks `mise where ruby@4.0` from `/`, so the project's own
mise configuration plays no part), and otherwise `ruby` on the path, which must be 3.4 or newer. It never installs
anything, and it tells mise not to install anything either. It also leaves out the Ruby settings of the project
around it (`RUBYOPT`, `RUBYLIB`, `GEM_HOME`, `GEM_PATH` and Bundler's), so `bundle exec` or a Gemfile that pins
another Ruby does not reach the tool. At the least you need one of the two: mise with Ruby 4.0 installed, or any
Ruby 3.4 or newer on the path.

When the tool cannot run, it exits with code 69 and the message says why: no Ruby 3.4 or newer, a `ruby` on the path
that does not start (a version manager's stand-in for a Ruby that is not installed, say), a Ruby without Prism, or its
own files not found. It is neither a mistake in the spec nor a fault to work around in the spec; it is a setup step:
run `mise install ruby@4.0` once, or put a Ruby 3.4 or newer on the path.

## Try it

From a clone:

```
git clone https://github.com/tvq/vademecum
cd vademecum
bin/vademecum check examples/campfire          # does the spec load; how many gaps; what waits, in numbers
bin/vademecum about room examples/campfire     # everything about one name
bin/vademecum may bot examples/campfire        # what a role may do
bin/vademecum scenario ask_bot examples/campfire
bin/vademecum gaps examples/campfire           # where the spec is silent
```

[`examples/campfire`](examples/campfire/main.rb) describes a whole team chat product in 10 files and 322
statements. Its diagrams are in [`examples/campfire/DIAGRAMS.md`](examples/campfire/DIAGRAMS.md).

## Describe a project you already have

This is the first thing most people will want: point an AI coding agent at an existing codebase and get a spec of
what it does. The repository carries the knowledge the agent needs.

1. Clone `vademecum` next to your project.
2. In your project, give your agent this instruction:

   > Read `<path to vademecum>/docs/extracting.md` and follow it to describe this project. Write the spec into
   > `vademecum/`. Show me `main.rb` and the list of areas before you go on.

3. The agent reads the code, writes `vademecum/main.rb` and one file per area, and checks its work with the tool.
   Where it can start another agent, that one checks one area against the code again, with the aim of refuting it.
   Neither runs your project. What the code does not say becomes a `question`, not a guess.
4. You get the spec, a hand-over report (what was covered, how much was checked again and what that found, the open
   questions, which sentences are the agent's proposals) and, with `vademecum draw > vademecum/DIAGRAMS.md`, the
   diagrams.

The result is a first pass. It becomes the description of your system when somebody who owns the system has read
it and answered the questions. [`docs/extracting.md`](docs/extracting.md) is the whole procedure.

### In Claude Code

The repository is also a plugin with one skill. Installed, it puts `vademecum` on the path and Claude knows the
guides without being told where they are:

```
claude plugin marketplace add tvq/vademecum
claude plugin install vademecum@vademecum
```

Or for one session, from a clone: `claude --plugin-dir <path to vademecum>`. Then ask in your own words: "describe
this project as a vademecum spec".

When a session starts in a project that has `vademecum/`, the plugin's hook gives Claude the answer of
`vademecum status` (the open questions, the scenarios in progress, the drafts), so that it tells you what waits and
asks you about it. In a project without `vademecum/` the hook prints nothing.

According to Claude Code's documentation, a plugin from a marketplace like this one is not updated automatically
unless you turn that on, and these commands take a new version:

```
claude plugin marketplace update vademecum
claude plugin update vademecum@vademecum
```

followed by `/reload-plugins` or a new session.

## Start a project that does not exist yet

With no code to read, the spec is written with you, and the system is built from it one scenario at a time.

1. In the empty project, give your agent this instruction:

   > Read `<path to vademecum>/docs/starting.md` and follow it: we start this project spec first. Write the spec
   > into `vademecum/` with me, one scenario at a time, and build each one when I have confirmed it.

   With the plugin your own words are enough: "let's start this project spec first with vademecum".

2. The agent asks what the system is, who uses it and which scenario you want first, and shows you the product
   sentence and the actors before it goes on. It writes down only what you said; what it needs and you have not
   said becomes a question for you, not a guess, and the agent waits for your answer
   ([`docs/building.md`](docs/building.md#when-the-spec-has-no-answer) says what follows "I don't know yet").
3. For each scenario it writes the spec, with the scenario marked as a draft, reads the story back to you through
   the tool and asks you the questions along the way. Once you have confirmed it and said to build it, the mark
   becomes "in progress"; the agent builds it as [`docs/building.md`](docs/building.md) says, and takes the mark off
   in the same change as the code. Later changes start in the spec too.

This route has been tried once, on an invented system; see [Status](#status).

## Commands

`DIR` is the directory of the spec, or one file. It is optional: without it the tool reads `vademecum/` in the
current directory, so at the root of a project `vademecum check` is enough. Mostly the number of arguments tells a
name from `DIR`. Where it cannot, a slash decides: in `covered`, and in `draw map` with one argument after `map`, the
last argument is `DIR` only when it is written as a path (`./spec`, `spec/`, `examples/campfire`, `/abs/spec`, or `.`
and `..`); otherwise it is a name. So `vademecum covered share` names the scenario `share` even where a directory
`share/` exists, and a spec in `vademecum/` is given as `vademecum covered share ./vademecum`. After `draw`, the words
`scenario`, `states` and `map` always name the kind of drawing; a directory of that name is given as `./map`.

| Command | Answer |
|---|---|
| `vademecum check [DIR]` | Does the spec load and is it consistent; how many gaps; what waits, in numbers |
| `vademecum status [DIR]` | What waits: the open questions, the scenarios in progress and the drafts, each with its file and line, and how many gaps there are |
| `vademecum about NAME [DIR]` | Everything about a name: its definition and the rest of its statement (a limit's amount, a rule's source, `about:`, `because:`), who creates, reads, changes and deletes it, rules, limits and questions about it, every statement that mentions it. `about PRODUCT` is the overview, with what is said and asked about the product and the questions without `about:` |
| `vademecum who ACTION [DIR]` | Who may do it and under which conditions, with the gate of the place |
| `vademecum may ACTOR [DIR]` | What this actor or role may do |
| `vademecum scenario NAME [DIR]` | A scenario or journey as a story: steps with definitions, conditions, `never` lines and effects; events, rules, limits and questions along the way; a scenario's `status:`, if it has one, and the edit that moves it on |
| `vademecum gaps [DIR]` | Where the spec is silent, grouped by kind |
| `vademecum covered SCENARIO… [DIR]` | Name the scenarios you have covered (say, by tests): their share of all scenarios, and which journeys are complete |
| `vademecum stats [DIR]` | Statements per word and file |
| `vademecum draw [DIR]` | Every diagram of the spec as one Markdown document (Mermaid) |
| `vademecum draw scenario\|states\|map [NAME] [DIR]` | One diagram |

The tool reads every `.rb` file under `DIR`, and it parses them all before it runs any. A file that is not a spec
file (a class, a `require`, an assignment) stops loading with its file and line, and nothing is run.

Exit codes: 0 answered (also when the answer is "not stated"), 1 the spec does not load (the message names the
file and the line), 2 the spec does not know the name, 64 wrong usage, 69 vademecum cannot run here and the message
says why (see [Install](#install); neither a mistake in the spec nor a fault to work around in the spec).

## Documentation

- [`docs/words.md`](docs/words.md): the vocabulary, 28 words with their options and rules. Binding.
- [`docs/extracting.md`](docs/extracting.md): from an existing codebase to a spec.
- [`docs/starting.md`](docs/starting.md): a new system, spec first: written with the person, built one scenario at
  a time.
- [`docs/building.md`](docs/building.md): building or changing software from a spec, and writing a new feature into
  the spec now so that it can be built later.
- [`docs/visualizing.md`](docs/visualizing.md): which diagram answers which question.
- [`examples/`](examples/README.md): a small invented example and a full-size one, the Campfire team chat.
- [`AGENTS.md`](AGENTS.md): for agents sent to this repository.

## Status

This is an early version. The vocabulary has gone through four rounds and may still change.

What has been tested:

- **The loader:** 123 deliberate mistakes that cover every word and option; each stops loading at the right line
  with a message that says what is wrong. A Ruby file that is not a spec file, next to the spec or in place of it,
  stops loading before any file runs; a file that cannot be read is named in one line.
- **The command line:** the launcher is tested with stand-ins for mise and Ruby on an otherwise empty path: which
  Ruby it takes, that it tells mise not to install, that the project's Ruby settings and `CDPATH` stay out, that it
  reaches the program through links, and that arguments and exit codes pass through. Whether a `ruby` on the path
  that does not start, or a missing file of the tool, gives code 69 with its own message is tested too.
- **The gaps:** every kind is found on a small spec, closed by a statement, and shown next to a question.
- **Whether two builders arrive at the same software:** two AI agents built one chapter of the Campfire example
  independently from the spec and the tool. They agreed on all 76 permission checks and diverged only where the
  spec itself lists an open question. One chapter of one product; details in [`docs/building.md`](docs/building.md).
- **The extraction guide:** tried twice. An agent that had only the guides, the tool and the small example described
  two areas of Campfire from its source code: 144 statements that load, with comments naming the files each fact
  came from. The guide, the vocabulary reference and several error messages were corrected where it stumbled. That
  trial was on the product the large example describes, a Rails codebase. The second time an agent described
  a whole private codebase. The spec loaded, and was still wrong in places that showed only when an agent that had
  not written it read the code again: sentences true on one path through the code and written as general, and
  things the code does that the spec left out. The guide was changed after that (every place that does the same
  thing, one area checked again by another agent, what the hand-over report must say). The changed guide is
  untried.
- **Starting a new system spec first:** tried once, on an invented system, with a simulated person who gave
  a written description all at once, so no real conversation was tested. One agent wrote the spec: it loaded with
  no gaps and 12 questions. A second agent built the program from the spec alone, with nobody to answer: its 28
  tests pass, and it made 21 business decisions on its own. For 14 of them the spec had a `question` nobody had
  answered; `vademecum gaps` pointed at none. The guides now say: ask, and wait for the answer. The guides as they
  are now are untried; details in [`docs/starting.md`](docs/starting.md#how-far-this-has-been-tested). A test keeps
  its worked example loading.
- **Writing a new feature into a spec before it is built** (a section of `docs/building.md`): tried once, in the
  same run. The second agent wrote one feature into the spec and built it itself. Nobody confirmed it, two of the
  builder's own readings went into the spec as statements, and it accounts for 6 of the 21 decisions and 4 of the
  14 open questions. The hand-over to a later builder was not tried.
- **The marks and the status** (`status: :draft` and `status: :in_progress` on a scenario, `vademecum status`, and
  the plugin's hook that prints it when a session starts): new, and untried in use.

Known weaknesses:

- A spec that loads may still be wrong: the tool checks that names connect, not that sentences are true. In a spec
  derived from code such mistakes show when somebody who did not write the spec reads the code; the author's own
  second reading finds few.
- Effects and some conditions are sentences. The tool checks the names in them and nothing else.
- A role used as a condition reads two ways: `by: :administrator, if: :bot` means "when the account the action is
  about is a bot", and looks like "an administrator who is a bot".
- The tool does not notice a flag or a feature that nothing ever changes.
- The gate of a place ("only those who belong to the room") is not written at the action. It follows from
  `accessed_by … through:`; `vademecum who` states it.
- A limit counts only in a fixed list of units.
- `if: :creator` speaks about the thing of the action. "The creator of the room may add people to it" (where the
  action creates a membership) has to be a sentence.
- Two answers print awkwardly: a condition on several other things under `unless:`, and a setting used as
  a condition of `starts_as`.
- A mark is somebody's word, and nothing checks it. `vademecum covered` says which scenarios are tested, from the
  names you give it, and does not read the marks.
- The mark stands on scenarios only. An action, a rule or an event written for a draft carries none and reads as
  fact: `vademecum who` answers for an action of a draft as if the system did it.
- The Campfire example was derived from code and never confirmed by its owner. It has 37 gaps and 22 questions.

Not built yet: an export of the spec as data, generators for issues and end-to-end tests, coverage read from real
tests, the marks in the answers of `who`, `may` and `about` an action and in the drawings, and `covered` set against
the marks.

## Tests

```
for test in test/*_test.rb; do ruby "$test" || break; done
```

## Licence

MIT. See [`LICENSE`](LICENSE).
