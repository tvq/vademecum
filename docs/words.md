# The words of a spec

A spec is made of statements. Each starts with one of 28 words; after the word come names (symbols, in English)
and sentences in quotes (in the language of the business). The order is always the same: who, what and where, what
is done with it, what for and by which steps, what always holds.

## Question and word

| Layer | Question | Word |
|---|---|---|
| | What system is it? Which chapter of it? | `product`, `area` |
| 1. Who | Who acts? In what role? | `actor`, `role` |
| | What is outside the system? | `external` |
| 2. What and where | Where? What does one belong to? Who has access there? | `place`, `accessed_by` |
| | What? What is this thing? | `define` |
| | What does it have and what is it linked to? | `one`, `many` |
| | Of what kind is it? In what state? What is flagged on it? | `kinds`, `states`, `starts_as`, `flag` |
| 3. Interactions | What can be done, and to what? | `action` with `creates:`, `reads:`, `changes:`, `deletes:` or `on:` |
| | Who may, and under what condition? What never? | `by:` or `allow`, `never` |
| | What happens then? | `effect` |
| | What happens by itself, without anybody's action? | `event` |
| 4. Scenarios | What does somebody come for, and by which steps do they get it? | `scenario`, `step` |
| | What longer way is made of these scenarios? | `journey` |
| 5. Rules | What always holds? How is it calculated? | `rule`, `formula`, `example` |
| | How much, how long, how often? | `limit` |
| | What can be switched, and who does it? | `setting` |
| | What do we not know yet? | `question` |

## Example

The whole file: [`examples/accounting/accounting.rb`](../examples/accounting/accounting.rb). It is an invented example.

```ruby
actor :owner, "a business owner" do
  one :company
end
actor :accountant, "an accountant from an accounting office"

place :company, "the business owner's company" do
  accessed_by :owner, :accountant, through: :access
  one :owner
end

define :access, "the right to enter a company: its business owner has it, and so do the accountants the owner let in",
       in: :company, of: [:owner, :accountant]

define :customer, "a customer: a company or a person that one sells to", in: :company

define :invoice, "a sales document issued to a customer", in: :company do
  one    :buyer, "the buyer", is: :customer
  many   :lines, "the lines: what was sold, the net price and the VAT rate"
  states :draft, :issued, :paid
end

action :draft_invoice, "to prepare an invoice",              creates: :invoice, by: :owner
action :issue,         "to issue an invoice",                changes: :invoice, from: :draft,  to: :issued, by: :owner
action :send,          "to send an invoice to the customer", on:      :invoice, by: :owner
action :mark_paid,     "to mark an invoice as paid",         changes: :invoice, from: :issued, to: :paid,   by: :owner
action :book,          "to book an invoice",                 on:      :invoice, by: :accountant, if: :issued

scenario :get_paid, :owner, "to get paid for the work done" do
  step :owner,      :draft_invoice
  step :owner,      :issue
  step :owner,      :send
  step :accountant, :book
end

rule :vat, "the VAT amount on an invoice line", about: :invoice, source: "the VAT act" do
  formula ->(net:, rate:) { (net * rate).round(2) }
  example net: 100r,  rate: 0.23r, gives: 23r
  example net: 0.99r, rate: 0.23r, gives: 0.23r
end
```

An action reads like a sentence: “`issue`: to issue an invoice; it changes an invoice from a draft into an issued
one; the business owner does it”.

## Words: where they stand, what name they introduce, what they must point at

“Points at” means: the tool checks that such a name is introduced and is of the right kind.

### At the top level

| Word | Introduces the name of | What it must point at |
|---|---|---|
| `product :n, "sentence"` | a product | Stands once, as the first statement. It is the root: everything else is about it. In a spec of several files it stands in `main.rb`: that file describes the product roughly (what it is, who uses it, what stands outside), and the areas have their own files. |
| `area :n, "sentence"` | an area | The first statement of an area's file. A file without `area` speaks about the whole product. The name of an area is a name like any other: nothing else in the product may have it (`area :search` and `define :search` collide). |
| `actor :n, "sentence"` | an actor | The block is optional. An actor with a block is also something that is acted on (an account). |
| `external :n, "sentence"` | an outside service | `via:` points at it. |
| `place :n, "sentence" do … end` | a place | `accessed_by` must stand in the block. `in:` → a place or a thing. |
| `define :n, "sentence"` | a thing | The block is optional. `in:` → the place or the thing it lives in. `of:` → the actor whose it is; with a list, one of the listed actors. |
| `action :n, "sentence", changes: :thing` | an action | Exactly one of `creates:` `reads:` `changes:` `deletes:` `on:` → a place, a thing or an actor. `from:`, `to:` → states of that thing. `by:` → actors and roles. `via:` → an outside service. |
| `event :n, "sentence", changes: :thing` | an event | The same as `action`, only without `by:` and without `allow`. |
| `effect :action, "sentence"` | none | An action or an event from another file. This is how an area adds its own effect to somebody else's action. |
| `scenario :n, :hero, "what for" do … end` | a scenario | The hero → an actor or a role. At least one `step`. `status:` → `:draft` or `:in_progress`; none when the system does it. The name is permanent: tasks and tests find their way here by it. |
| `journey :n, :hero, "what for", through: [...]` | a journey | The hero → an actor or a role. `through:` → scenarios, in order. |
| `rule :n, "sentence"` | a rule | `about:` → any name. `source: "…"` is a source from outside, for example an act of law. |
| `limit :n, "sentence", 10, :attempts` | a limit | A unit from the list. `per: [3, :minutes]`. `about:` → any name. |
| `setting :n, "sentence", by: :who, default: …` | a setting | `by:` → an actor or a role. |
| `question "question?"` | none | `about:` → any name. `recommended:` or `assumed:`: a sentence; not both. |

Units of a limit: `seconds`, `minutes`, `hours`, `days`, `characters`, `kilobytes`, `attempts`, `requests`, `queries`.

### In the block of an entity (`actor`, `place`, `define`)

| Word | Where | Introduces the name of | What it must point at |
|---|---|---|---|
| `role :n, "sentence"` | `actor` | a role, one for the whole product | `is:` → another role of this actor: it may do everything that one may. |
| `accessed_by :a, :b, through: :thing` | `place`, once | none | The actors and roles that may belong. `through:` → a thing that stands `in:` this place and is somebody's (`of:`): whoever has it belongs. |
| `one :n` | anywhere | none | A thing or an actor of this name: this entity has exactly one of them. |
| `one :n, "sentence"` | anywhere | a piece of information or a role in a link, in this entity | Without `is:` it is information that the entity carries. With `is:` → the thing or the actor it is linked to in this role. |
| `many :n …` | anywhere | as `one` | As `one`, only any number of them. |
| `kinds a: "sentence", b: "sentence"` | `place`, `define` | kinds in this entity | An entity is always of exactly one kind. |
| `states :a, :b, :c` | anywhere, once | states in this entity | The life of the entity. The first state is the initial one, unless a `starts_as` without a condition names another. Actions and events move the entity through it with `from:` and `to:`; the tool draws it and reports a state that nothing leads to. |
| `states :n, "sentence", a: "sentence", b: "sentence"` | anywhere | a feature and its values in this entity | A named feature with several values, beside the life or without one. The first is the initial one, unless a `starts_as` without a condition names another. A value is set by an effect (`changes:` with `to:`), not by `from:` and `to:` in a header. |
| `starts_as :value` | anywhere, at most once for each `states` line | none | A state or a value of a feature: the initial one, in place of the first one listed. The first one listed is then like the others: in a life, something has to lead to it, or the tool lists it as a state that nothing leads to. |
| `starts_as :value, if: …` | anywhere | none | A state or a value of a feature: what the entity starts as under this condition (`if:`, `unless:`), beside the initial one. |
| `flag :n, "sentence"` | anywhere | a flag in this entity | Yes or no. It starts as “no”. |

### In the block of an action and an event, a scenario, a rule

| Word | Where | What it must point at |
|---|---|---|
| `allow :who, if: …` | `action` | Actors and roles; conditions. One line is one possibility. |
| `never if: …, because: "…"` | `action` | Conditions. |
| `effect "sentence"` | `action`, `event` | Optionally the thing that the effect touches: `creates:` `changes:` `deletes:`, and with `changes:` `to:` → a state or a value of a feature (with a list, the thing ends in one of them), `sets:` and `clears:` → a flag or a list of flags. `via:`. `if:` and `unless:` → conditions, as with `allow`: the effect follows only then. |
| `step :who, :action, "sentence"` | `scenario` | An actor or a role, and an action they may perform. `if:` → a kind, a state, a value of a feature, a flag or a role of the thing of that action. |
| `step :who, "sentence"` | `scenario` | An actor or a role: a step outside the system. |
| `formula ->(a:, b:) { … }`, `example a: 1, b: 2, gives: 3` | `rule`; `formula` once | Every example must give the result of the formula. Exact numbers: `0.23r`. |

## Options

| Option | What it means |
|---|---|
| `is: :member` | With `role`: it is also that role. With `one` and `many`: this is what stands in this role. |
| `in: :room` | The thing lives in this place or in this thing: in exactly one, and that one has many such things. |
| `of: :user` | The thing is somebody's: exactly one such actor's, and that actor has many such things. |
| `through: :membership` | With `accessed_by`: whoever has this thing belongs to the place. |
| `optional: true` | With `one`: one or none. |
| `creates:` `reads:` `changes:` `deletes:` | The action creates, shows, changes, deletes the thing (CRUD). |
| `on: :invoice` | A business operation on a thing that does not create, show, change or delete it. |
| `from: :draft, to: :issued` | With `changes:`: a change of state. |
| `sets: :unread`, `clears: :unread` | With `effect` that has `changes:`: the effect sets or clears a flag of that thing. |
| `by: :owner` | Who does it: in the header of an action and with `setting`. Naming an actor names every role of it; naming a role names the roles that are also it (`is:`). |
| `if: :issued` | The thing of this action is in this state, of this kind, has this value of a feature, this flag or this role. With `creates:`: the new thing is such, so a state named this way is one the thing may start in. |
| `if: :outgoing_mail` | This setting is on. |
| `if: :creator` | Whoever acts is the one who created this thing: performed the action that creates it (`creates:`), directly or by an effect. So every thing created by an action has exactly one creator. |
| `if: :own` | Whoever acts is the one whose thing it is (`of:`), or is that thing itself. |
| `if: { user: :active }` | Another thing is in this state, of this kind, has this value of a feature or this flag. |
| `if: { customer: [:new, :active] }` | Another thing is in one of these states, of one of these kinds or has one of these flags. |
| `if: "sentence"` | A condition that cannot be named with one word. |
| `if: [:a, "sentence"]`, `unless: …` | All the conditions at once. `unless:` means “except when”. Two states, two kinds or two values of one feature of one thing can never hold at once, so such a list of them is refused; under `if:`, one or the other is written as one line for each (`allow`, `never`, `effect`, `starts_as`), and for another thing as `{ customer: [:new, :active] }`. Under `unless:`, one or the other is written with `if:`, as one line for each of the other states, kinds or values; in the header of an action, as one `never if: …` for each of the two in its block. |
| `via: :bank` | It happens through this outside service. One name: with two services, one effect for each. |
| `only: [...]` | With `effect`: only these values can be chosen. |
| `also_outside: true` | With `by:` and `allow`: also somebody who does not belong to the place. |
| `status: :draft`, `status: :in_progress` | With `scenario`. `:draft`: not agreed with the owner yet; the system does not do it. `:in_progress`: agreed, the owner said to build it; the system does not do it yet. No `status:`: the system does it. |
| `recommended: "…"` | With `question`: the answer whoever asked the owner would choose, as put to them. Not a statement: nothing is built on it. |
| `assumed: "…"` | With `question`: what the code does meanwhile, though nobody has decided it. Not a statement: the question stays open, and nothing more is built on it. Not together with `recommended:`. You build on an assumption only where the owner allowed it for the project ([`building.md`](building.md#when-the-spec-has-no-answer)); otherwise nothing is built on an open question, and it carries `recommended:`. A decision found in the code that nobody made is recorded with `assumed:` too, for the owner to confirm or undo. Never in a spec described from code: there what the code does is a statement. |
| `because: "…"`, `about: :name` | Why; what it is about. They go with every word that claims something. On a line of `kinds` or `states` they speak of the whole line and are not among its values. There a key that is `because` with one letter missing, extra, different or swapped with its neighbour, or `about` with two neighbouring letters swapped, is refused as a misspelling; every other key is a value. On an `example` such a misspelling is refused too, and every key other than `gives:`, `because:` and `about:` is an input. With a `question` that has `recommended:` or `assumed:`, `because:` says why that answer. `about:` takes one name or a list of names, none of them twice. `about:` may also point at a name in an entity: a state, a kind, a feature, a flag or a piece of information (`about: :involvement`). |

## Rules

1. An entity (`actor`, `place`, `define`) says only what it is: what it has, of what kind it is, in what state, who
   has access to it. Everything that is done with it is said by `action`.
2. Every name is introduced once, together with a sentence: the sentence right after a name is always its
   definition. Only the words from the “introduces” column introduce names; no other word makes a name just by
   using it. Only a state and a kind may stand without a sentence; the tool lists them to be filled in. A name holds
   no character that is not shown, such as a zero-width space or a tab: it would read as another name does.
3. Every other symbol is a reference and must point at an introduced name of the right kind. Otherwise the tool
   reports an error and suggests the nearest name.
4. A name is one for the whole product. The exception: kinds, states, features, flags and pieces of information
   belong to their entity (both a user and an import may have `:active`; both a room and an account `:name`), but
   they must not be named like something outside it.
5. An action is a verb from the domain (`post`, `ban`, `issue`), one for the whole product. CRUD is not a separate
   word: an action says what it is for the thing through `creates:`, `reads:`, `changes:`, `deletes:` or `on:`.
6. Who may perform an action is said by `by:` in its header or by `allow` lines in its block: one possibility
   stands in the header, several in the block, never both. A condition (`if:`, `unless:`) stands with its
   possibility: in the header next to `by:`, or on each `allow` line. Whoever they do not name is not allowed;
   `never` wins over every possibility. In one action a second `allow` line for the same name with the same conditions
   is refused, and so is a second `never` line with the same conditions. A missing `status:` is a claim too: a scenario
   without it is done, the system does it. For everything else a missing statement means “not stated”, not “no”: that
   is where a `question` goes.
7. A `place` is an entity that one belongs to. Whoever has the thing from `through:` belongs; without `through:`
   every one of the named actors and roles belongs. Whoever does not belong can do nothing with the place or with
   what lives in it (`in:`), whatever their role. This does not apply to creating the place. `also_outside: true`
   writes down an exception.
8. A condition without braces speaks about the thing of the action, not about who acts: about its state, kind, flag
   or role. Who acts is said by `by:`, `allow`, `:creator` and `:own`.
9. Every link stands once. `in:` and `of:` stand with the thing that lives somewhere or is somebody's. `one` and
   `many` stand with the entity that has something. `one` means exactly one, `one … optional: true` one or none,
   `many` any number, also none.
10. A state of an entity's life is changed only by an action or an event with `to:` (and `from:`, when the move has
    one start) or by an effect with `changes:` and `to:`. A move that nobody wrote down does not exist. A value of
    a feature and a flag are changed by an action or an event whose thing is this entity; an effect in its block
    says what exactly with `to:`, `sets:` and `clears:`. `from:` and `to:` in a header are only for the states of
    a life.
11. One claim per `effect` line: at most one thing that it touches and one outside service (`via:`). The effects
    of an action stand in its block; another area adds its own through `effect :action, "…"`, without opening
    somebody else's entity.
12. A `scenario` is made of steps, a `journey` of scenarios. A step calls an action: the tool checks that the action
    exists and that whoever takes the step may perform it. A scenario stands in the area of its goal; a scenario
    across several areas and every journey stand in a file without `area`. A step that borrows an action from
    another area (entering a room before reading) does not move the scenario: a scenario goes across several areas
    when its goal lies in several.
13. The business level: no data types, screens or addresses. A short lambda only in a formula (`formula`).
14. A `question` claims nothing, and neither does its `recommended:` or `assumed:`: a gap next to it stays a gap, the
    cases of an action it is about wait, and it counts as open wherever the tool counts questions.

## What the tool looks for by itself

An error stops loading. A gap does not: the tool lists it, and a statement in the spec closes it. If there is
a `question` with `about:` on the same name, the tool shows it next to the gap; whether it is about this very gap is
for a person to judge.

| Gap | Example |
|---|---|
| Nobody creates the thing | No action, event or effect has `creates: :invoice`. This applies to things and places, not to actors. |
| It is not known how one stops belonging to the place | Nobody deletes the thing from `through:`. |
| Everybody in a given role belongs to the place | `accessed_by` without `through:`. |
| It is not known what happens to dependents on deletion | An action has `deletes: :customer`, an invoice points at the customer as its buyer, and no effect of that action speaks about the invoice. The same for things that live in the deleted one (`in:`) or are its (`of:`). A `one` makes a dependent, also with `optional: true`: the invoice is left without its buyer. A `many` does not: when an invoice is deleted, the customer's `many :invoices` (any number, also none) still holds. |
| A link with no number on the other side | An invoice has `one :buyer, is: :customer`, and the customer does not say how many invoices may point at it. |
| A state that nothing leads to | No action, event or effect has `to: :paid`. This applies to the states of an entity's life; the initial state, a state from `starts_as` and a state that an action creates the thing in (`creates:` with `if:`) are reached from the start. |
| A state or a kind without a sentence | `states :draft, :issued, :paid`. |
| An action outside the scenarios | No `step` uses it. |

## What the tool answers

Three kinds of answers: what the spec says; “not stated” (the name is there, but nothing is said about this);
“the spec does not know it, do not guess, ask the owner” (the name is not there).

```
vademecum check                 # whether it loads and is consistent; how many gaps; what waits, in numbers
vademecum status                # what waits: open questions (assumed: first), scenarios in progress, drafts; how many gaps
vademecum about NAME            # all about a name: definition; who creates, reads, changes, deletes; rules, limits, questions
vademecum who ACTION            # who may and under what condition
vademecum may WHO               # what this actor or this role may do
vademecum scenario NAME         # the story: steps with when, never, then; what stands along the way
vademecum gaps                  # the gaps from the table above
vademecum covered [SCENARIO…]   # which scenarios and cases the tests here name, and which not; given names, their share
vademecum cases [NAME]          # the permission cases, one test each, of the spec or of a scenario, journey or action
vademecum stats                 # statements per word and file
vademecum draw                  # every diagram of the spec as one Markdown document; see visualizing.md
vademecum sketch                # the same drawings as plain text, for a terminal; sketch scenario|states|map [NAME]
vademecum page [NAME]           # the spec, or one name, as one HTML page for a browser; prints where it is
vademecum data                  # the whole spec as one JSON document, for other programs; see data.md
```

Run from the root of a project, the tool reads the spec in `vademecum/`; a spec elsewhere goes last, as `DIR`
(`vademecum check DIR`). In `covered`, in `cases` and `page` with one argument, and in `draw map` or `sketch map`
with one argument after `map`, the last argument is `DIR` only when it is written as a path (`vademecum covered share
./spec`); otherwise it is a name.

`vademecum cases` names each case a system must pass: `ACTION.WHO`, the situation, and `allowed` or `refused`, as
`book.accountant.not_issued.refused`. Its cases come only from who may do what (`by:`, `allow`, their `if:` and
`unless:`, `from:`, `never`, the gate of a place). A condition written as a sentence gives no case of its own: it is
listed apart, with its file and line, for a person to read. What follows an action, rules and limits give no cases.
