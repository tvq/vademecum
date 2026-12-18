# vademecum

vademecum gives your project one spec of what the whole system does, at business level, kept next to the code.
Your coding agent writes it with you, asks it instead of guessing and builds from it one scenario at a time;
whoever wants the high level sees it drawn.

**get_paid**: as owner, to get paid for the work done

```mermaid
sequenceDiagram
  actor p_accountant as accountant
  actor p_owner as owner
  participant p_accounting as accounting
  p_owner->>p_accounting: draft_invoice: to prepare an invoice
  p_owner->>p_accounting: issue: to issue an invoice
  p_owner->>p_accounting: send: to send an invoice to the customer
  p_accountant->>p_accounting: book: to book an invoice
  p_owner->>p_accounting: mark_paid: to mark an invoice as paid — when<br/>the bank did not report the payment itself
```

`bin/vademecum draw scenario get_paid examples/accounting` drew that. A whole team chat product, drawn the same way:
[Campfire's diagrams](examples/campfire/DIAGRAMS.md).

Here is the spec it was drawn from, shortened from the made-up example
[`examples/accounting`](examples/accounting/accounting.rb). It is plain Ruby in a vocabulary of 28 words
([`docs/words.md`](docs/words.md)), with sentences in the language of the business; saved alone, these lines load
and draw the same picture:

```ruby
product :accounting, "a business owner issues invoices, and an accountant from an accounting office books them"
actor :owner,      "a business owner"
actor :accountant, "an accountant from an accounting office"

place :company, "the business owner's company" do
  accessed_by :owner, :accountant, through: :access
end
define :access,  "the right to enter a company", in: :company, of: [:owner, :accountant]
define :invoice, "a sales document issued to a customer", in: :company do
  states :draft, :issued, :paid
end

action :draft_invoice, "to prepare an invoice",              creates: :invoice, by: :owner
action :issue,         "to issue an invoice",                changes: :invoice, from: :draft,  to: :issued, by: :owner
action :send,          "to send an invoice to the customer", on:      :invoice, by: :owner
action :book,          "to book an invoice",                 on:      :invoice, by: :accountant, if: :issued
action :mark_paid,     "to mark an invoice as paid",         changes: :invoice, from: :issued, to: :paid,   by: :owner

scenario :get_paid, :owner, "to get paid for the work done" do
  step :owner,      :draft_invoice
  step :owner,      :issue
  step :owner,      :send
  step :accountant, :book
  step :owner,      :mark_paid, "when the bank did not report the payment itself"
end

question "May the accountant book an invoice that is already paid?", about: :book
```

Asked, the full example answers with the file and line of each fact:

```
$ bin/vademecum may accountant examples/accounting
:accountant — actor (accounting.rb:6)
  an accountant from an accounting office
May (what is not here is not allowed):
  :book  acts on :invoice; if :invoice is :issued; only if they belong to :company: they have :access   (accounting.rb:42)

$ bin/vademecum about vat_rate examples/accounting
:vat_rate is not a name in the spec.
The spec does not know it. Do not guess and do not add it yourself: ask the owner of the spec.
$ echo $?
2

$ bin/vademecum status examples/accounting
Open questions: 1. Scenarios in progress: 0. Drafts: 0.

Questions (1):
  May the accountant book an invoice that is already paid?   about :book   (accounting.rb:70)

Gaps: 0. Details: vademecum gaps DIR.
```

The second answer is the point of the whole thing: the agent learns that the spec has no answer instead of making
one up, and is told to ask you.

## Why

Coding agents guess where nothing is written down. Documentation written once goes stale. A plan written for each
change piles up, and nobody keeps the whole.

vademecum is spec-driven development with one spec for the whole system instead, at business level: its names
checked by a tool, its diagrams redrawn with one command. The guides have every change start in it. *Vade mecum* is
Latin for "go with me": a handbook kept at hand and consulted instead of guessing.

## What you get

- **One spec of the whole system** in `vademecum/`: who uses it, what exists in it, who may do what, what follows and
  which rules always hold. No implementation in it.
- **Questions, not guesses.** For a name the spec does not know the tool says "Do not guess and do not add it
  yourself: ask the owner of the spec."; what nobody has decided is written as a `question`, and `vademecum status`
  lists what waits.
- **Work by scenario.** A scenario is what somebody comes for and the steps by which they get it, under a name that
  does not change: one task in your tracker and one end-to-end test, which you make; vademecum writes neither. A new
  one is a draft until the owner agrees, then in progress, and the mark comes off in the same change as the code.
  `vademecum scenario NAME` prints the story a builder starts from.
- **Diagrams for the high level.** `vademecum draw` writes the map of the product, who may do what, the states and
  every scenario as one Markdown document that GitHub renders: the diagrams as pictures, who may do what as a table
  ([Campfire's](examples/campfire/DIAGRAMS.md)).
- **Names that connect.** The tool stops at the file and line of a name nobody introduced, and `vademecum gaps` lists
  what is missing around what is written: a thing nobody creates, a state nothing leads to.

## Start

In Claude Code, install the plugin. The tool needs Ruby 3.4 or newer ([Install](#install)). The plugin puts
`vademecum` on the path, gives Claude the guides as a skill and adds a hook that runs when a session starts.

```
claude plugin marketplace add tvq/vademecum
claude plugin install vademecum@vademecum
```

Then say what you want, in your own words:

| You have | Say to Claude | The guide it follows |
|---|---|---|
| Code, and no spec | "describe this project as a vademecum spec" | [`docs/extracting.md`](docs/extracting.md) |
| Nothing yet | "let's start this project spec first with vademecum" | [`docs/starting.md`](docs/starting.md) |
| A spec, and a new feature | "let's write this feature into the vademecum spec first" | [`docs/building.md`](docs/building.md#a-new-feature-written-now-and-built-later) |

The sentences are examples and have not been tried as written; say it in your own words.

Described from code, the spec is a first pass: the agent reads the code and runs none of it, has one area checked
again, and hands you a report with the open questions. It becomes the description of your system once somebody who
owns it has read it and answered them.

To build a scenario, hand over its name: "build `NAME`" ([`docs/building.md`](docs/building.md)). With another
coding agent, clone this repository and tell it: "Read `<path to vademecum>/docs/extracting.md` and follow it", or
the guide for your case. For one Claude Code session from a clone: `claude --plugin-dir <path to vademecum>`.

When a session starts in a project that has `vademecum/`, the hook gives Claude what waits. With one scenario in
progress and one draft, it prints (shortened):

```
What follows is the status of this project's business spec, in vademecum/ (vademecum status):
Below is what waits. Tell the person, and ask about it in this order: first put the open questions to them, …
Open questions: 1. Scenarios in progress: 1. Drafts: 1.
…
Scenarios in progress (1): status: :in_progress — agreed, the owner said to build it; the system does not do it yet.
  :open_the_books, as :owner — to run the company together with an accounting office; …   (accounting.rb:45)
Whether one of them is finished, the tool cannot tell: the tracker or the owner can. …

Drafts (1): status: :draft — not agreed with the owner yet; the system does not do it.
  :change_accountant, as :owner — to move the bookkeeping to another office; …   (accounting.rb:59)
…
```

In a project without `vademecum/` the hook prints nothing. Claude Code does not update a plugin from a marketplace
unless you turn that on (so its documentation says): `claude plugin marketplace update vademecum`, then
`claude plugin update vademecum@vademecum` and `/reload-plugins`.

## Status

- vademecum has no AI of its own and is not a service: guides your coding agent follows, a tool that runs on your
  machine, a Claude Code plugin. It talks to no tracker and writes no tasks or tests; you cut the tasks.
- An early version: the vocabulary may still change. A spec that loads may still be wrong: the tool checks that
  names connect, not that sentences are true.
- Describing an existing codebase was tried twice, and the guide was changed after each; the changed guide is
  untried. Spec first was tried once, on an invented system with a simulated person; the agent that then built
  from that spec, with nobody to answer, made 21 business decisions on its own, 14 where the spec had an open
  question. The guides now say to ask and wait; untried since. A feature was written into a spec once, by the agent
  that then built it, and never handed to another builder.
- Two agents built one chapter of the Campfire example independently, from the spec and the tool: they agreed on
  all 76 permission checks and diverged only where the spec lists an open question.
- New and untried in use: the draft and in-progress marks, `vademecum status` and the session-start hook.

The full record, with every known weakness and what is not built yet: [`docs/status.md`](docs/status.md).

## Install

The tool runs on Ruby 3.4 or newer and needs no gems. Its launcher, `bin/vademecum`, is POSIX `sh`: it takes the
Ruby 4.0 that [mise](https://mise.jdx.dev) has installed, or else `ruby` on the path. It installs nothing, tells
mise not to install anything, and leaves out the Ruby settings of the project around it (`RUBYOPT`, `RUBYLIB`,
`GEM_HOME`, `GEM_PATH` and Bundler's). Without a new enough Ruby, `mise install ruby@4.0` adds one next to the
Rubies you have and changes no default. When the tool cannot run, it exits with code 69 and the message says why;
that is a setup step, not a mistake in the spec.

Without the plugin, the tool is `bin/vademecum` in a clone:

```
git clone https://github.com/tvq/vademecum
```

This repository's CI runs the tests, and a check that the examples load, on Ubuntu with Ruby 3.4 and 4.0; that is
the only system it records the tool running on. Windows is untried and would need an environment with `sh`, such as
WSL.

A spec file is code: it runs when the tool loads it, and only its top level is checked beforehand. Load only a spec
you trust, as you would run only code you trust. With the plugin, the spec of the project is loaded when a session
starts.

## Commands

In a project the tool reads the spec in `vademecum/`; a spec elsewhere goes last, as `DIR`.

| Command | Answer |
|---|---|
| `vademecum check` | Does the spec load and hold together; how many gaps; what waits, in numbers |
| `vademecum status` | What waits: the open questions, the scenarios in progress, the drafts |
| `vademecum about NAME` | Everything about a name |
| `vademecum who ACTION` | Who may do it, under which conditions |
| `vademecum may ACTOR` | What this actor or role may do |
| `vademecum scenario NAME` | A scenario or a journey as a story |
| `vademecum gaps` | The gaps, by kind |
| `vademecum covered SCENARIO…` | Given the scenarios you have covered (say, by tests): their share, what is missing |
| `vademecum draw` | Every diagram as one Markdown document; `draw scenario\|states\|map` draws one |
| `vademecum sketch` | The same drawings as plain text, for a terminal; `sketch scenario\|states\|map` prints one |

The rest, and how a name is told from `DIR`: [`docs/words.md`](docs/words.md#what-the-tool-answers), or `vademecum`
with no arguments. Exit codes: 0 answered (also "not stated"), 1 the spec does not load, 2 the spec does not know
the name, 64 wrong usage, 69 vademecum cannot run here.

From a clone, try them on the [examples](examples/README.md): `bin/vademecum status examples/campfire` shows the
22 open questions in the spec of a whole team chat product, 10 files and 322 statements, derived from its code and
never confirmed by its owner.

## Documentation

- [`docs/words.md`](docs/words.md): the vocabulary, 28 words with their options and rules. Binding.
- [`docs/extracting.md`](docs/extracting.md): from an existing codebase to a spec.
- [`docs/starting.md`](docs/starting.md): a new system, spec first, written with the person.
- [`docs/building.md`](docs/building.md): building from a spec, and writing a new feature into it first.
- [`docs/visualizing.md`](docs/visualizing.md): which diagram answers which question.
- [`docs/status.md`](docs/status.md): what has been tried, the known weaknesses, what is not built.
- [`AGENTS.md`](AGENTS.md): for agents sent to this repository.

## Tests

```
for test in test/*_test.rb; do ruby "$test" || break; done
```

## Licence

MIT. See [`LICENSE`](LICENSE).
