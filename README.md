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

## Try it

You need Ruby 3.4 or newer. There are no gems to install.

```
git clone https://github.com/tvq/vademecum
cd vademecum
bin/vademecum check examples/campfire          # does the spec load; how many gaps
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

3. The agent reads the code, writes `vademecum/main.rb` and one file per area, and checks its work with the tool. It
   never runs your project. What the code does not say becomes a `question`, not a guess.
4. You get the spec, a hand-over report (what was covered, the open questions, which sentences are the agent's
   proposals) and, with `bin/vademecum draw vademecum > vademecum/DIAGRAMS.md`, the diagrams.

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

## Commands

`DIR` is a directory of spec files, or one file.

| Command | Answer |
|---|---|
| `vademecum check DIR` | Does the spec load and is it consistent; how many gaps |
| `vademecum about NAME DIR` | Everything about a name: its definition, who creates, reads, changes and deletes it, rules, limits and questions about it, every statement that mentions it. `about PRODUCT` is the overview |
| `vademecum who ACTION DIR` | Who may do it and under which conditions, with the gate of the place |
| `vademecum may ACTOR DIR` | What this actor or role may do |
| `vademecum scenario NAME DIR` | A scenario or journey as a story: steps with definitions, conditions and effects, rules and questions along the way |
| `vademecum gaps DIR` | Where the spec is silent, grouped by kind |
| `vademecum covered SCENARIO… DIR` | Name the scenarios you have covered (say, by tests): their share of all scenarios, and which journeys are complete |
| `vademecum stats DIR` | Statements per word and file |
| `vademecum draw DIR` | Every diagram of the spec as one Markdown document (Mermaid) |
| `vademecum draw scenario\|states\|map [NAME] DIR` | One diagram |

Exit codes: 0 answered (also when the answer is "not stated"), 1 the spec does not load (the message names the
file and the line), 2 the spec does not know the name, 64 wrong usage.

## Documentation

- [`docs/words.md`](docs/words.md): the vocabulary, 28 words with their options and rules. Binding.
- [`docs/extracting.md`](docs/extracting.md): from an existing codebase to a spec.
- [`docs/building.md`](docs/building.md): building or changing software from a spec.
- [`docs/visualizing.md`](docs/visualizing.md): which diagram answers which question.
- [`examples/`](examples/README.md): a small invented example and a full-size one, the Campfire team chat.
- [`AGENTS.md`](AGENTS.md): for agents sent to this repository.

## Status

This is an early version. The vocabulary has gone through four rounds and may still change.

What has been tested:

- **The loader:** 104 deliberate mistakes that cover every word and option; each stops loading at the right line
  with a message that says what is wrong.
- **The gaps:** every kind is found on a small spec, closed by a statement, and shown next to a question.
- **Whether two builders arrive at the same software:** two AI agents built one chapter of the Campfire example
  independently from the spec and the tool. They agreed on all 76 permission checks and diverged only where the
  spec itself lists an open question. One chapter of one product; details in [`docs/building.md`](docs/building.md).
- **The extraction guide:** tried once. An agent that had only the guides, the tool and the small example described
  two areas of Campfire from its source code: 144 statements that load, with comments naming the files each fact
  came from. The guide, the vocabulary reference and several error messages were corrected where it stumbled. One
  trial, on the product the large example describes, and on a Rails codebase; other stacks are untried.

Known weaknesses:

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
- The Campfire example was derived from code and never confirmed by its owner. It has 37 gaps and 22 questions.

Not built yet: an export of the spec as data, generators for issues and end-to-end tests, coverage read from real
tests.

## Tests

```
for test in test/*_test.rb; do ruby "$test" || break; done
```

## Licence

MIT. See [`LICENSE`](LICENSE).
