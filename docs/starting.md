# A new system, spec first

This guide is for an AI coding agent (or a person) asked to start a system that has no code and no spec yet. The spec
is written with the person who wants the system, one scenario at a time, and each scenario is built once they have
confirmed it. Read [`words.md`](words.md) first; it is the vocabulary and it is binding.

## How to start

In the empty project the person gives an agent one instruction (with the Claude Code plugin, in their own words):

> Read `<path to vademecum>/docs/starting.md` and follow it: we start this project spec first. Write the spec into
> `vademecum/` with me, one scenario at a time, and build each one when I have confirmed it.

The spec lives in `vademecum/` at the root of the project, and the tool runs there. Until `vademecum/main.rb` exists,
the tool says there is no spec: start one by writing that file, do not point the tool at another directory.

## Ground rules

1. **The person is the only source of what the spec states.** In an existing project the code keeps you from
   inventing; here only the person does. What they said goes in as a sentence, in their words; what they did not say
   is not written as a statement. Where the next piece of work needs what they have not said, ask it with the answer
   you would choose and why, where you have one (where you have none, say so), and wait; their answer becomes the
   statement, never yours. Until then it is a `question` with `about:`, and your answer stays with it as
   `recommended:`, which states nothing (the goal of a scenario excepted: [step 1](#2-one-slice-at-a-time)); what
   follows "you decide" and "I don't know yet" is in
   [When the spec has no answer](building.md#when-the-spec-has-no-answer).
2. **No statement comes from what such products usually do.** Your knowledge of similar systems is a source of
   recommendations, said as such, and never of statements. A recommendation answers the question in hand; it is not
   a list of what such products have. A tidy, complete spec the person never dictated is a wrong result; a short one
   with open questions is a right one. This is "never invent, never smooth over" from [`extracting.md`](extracting.md),
   with no code behind it to catch you.
3. **Ask only what the slice in hand needs**, a few questions at a time, not everything the vocabulary could hold.
   When they tell you more, even the whole system at once: what they add about a thing the slice in hand already has
   goes in now, with a `question` for what is missing (`called_off` in the worked example); what belongs to another
   slice stays in their words as a comment in `vademecum/main.rb` until its slice comes.
4. **Business level only**, as in [`building.md`](building.md#what-the-spec-does-not-tell-you): no screens, data
   types, storage or technology in the spec. The person will bring up technology early: it goes into the project's
   own documents (its README, `CLAUDE.md` or `AGENTS.md`).
5. **The spec first, then the code**, for every slice and every later change. When building shows that the spec does
   not say something, it is a question for the person, not a decision made in the code; see
   [When the spec has no answer](building.md#when-the-spec-has-no-answer).

## 1. The first conversation

Ask what the system is, in one sentence; who uses it, in which roles; what stands outside it, if anything; and the one
scenario they want first. Not the whole system. Write `vademecum/main.rb`: `product`, the actors with their roles, any
`external` they named, and a `question` for each thing the first scenario needs that they have not said, asked with
the answer you would choose and why, where you have one; where you have none, say so. **Show the person the product
sentence and the actors, and wait for their answer before you go on**: it is the cheapest place to be corrected.

Then offer the note under "## Business spec" from [step 7 of `extracting.md`](extracting.md#7-hand-over) for the
project's `CLAUDE.md` or `AGENTS.md`. There it comes last; in a new project offer it now, so that every later session
asks the tool. Write it only when the person says yes.

## 2. One slice at a time

1. A slice is one scenario. The person describes it: who comes, what for, by which steps, what follows. When they do
   not say what for, ask, without an answer of your own: the goal is theirs, and a proposed one is the easiest to
   accept unread. Until they give it, the scenario is not written.
2. You write the things it touches, the actions with who may and what follows, and the scenario with
   `status: :draft`: not agreed with the person yet; the system does not do it. An action's definition is an
   infinitive with "to", a thing's a noun phrase, so that the tool's sentences read well.
3. Run `vademecum check`, `vademecum gaps` and `vademecum scenario NAME`. Show the person the story as the tool tells
   it: reading it back is how they confirm it. Run `vademecum page NAME` too and give them the address it prints: the
   page has the drawing of the scenario and its story.
4. Their answers become sentences, and the questions they answered are removed; one they cannot answer yet stays,
   with the answer you recommended, if you had one (`recommended:`), and why (`because:`).
5. **Build nothing before they have confirmed the story and been asked the questions that
   [`building.md`](building.md#when-the-spec-has-no-answer) puts before any code.** When they say to build it, the
   mark becomes `status: :in_progress`: agreed, they said to build it; the system does not do it yet. Then build the
   slice as that guide says, and take the mark off in the same change as the code
   ([`building.md`](building.md#a-new-feature-written-now-and-built-later) says when that change is done). Then ask
   which scenario comes next.

Two things then speak for a built slice, and both are words: a scenario without the mark is somebody's word that the
system does it, and `vademecum covered` says whether a test file it read names it; it runs no test
([`building.md`](building.md#tests-that-carry-the-names)).

`vademecum gaps` reports silence around what is written: a thing nobody creates, a state nothing leads to, an action
no scenario uses. A product with two actors has no gaps at all, so zero gaps says nothing about how much is described.
Gaps in parts no slice has reached yet are expected; close those of the slice in hand before you build it. When a part
grows into a chapter, give it a file that opens with `area` ([`extracting.md`](extracting.md#2-one-area-at-a-time)).

## A worked example

An invented choir. After the first conversation `vademecum/main.rb` is:

```ruby
# From conversations with the conductor. Confirmed: the product sentence and the actors.
# First slice, as the conductor wants it: to know who will come to the next rehearsal.
product :rehearsals, "rehearsals of a choir: the conductor plans them, the singers say whether they will come"
actor :conductor, "the conductor, who leads the choir"
actor :singer,    "a singer in the choir"
question "Is it for one choir, or may a conductor lead several choirs in it?", about: :rehearsals
question "Which singers are asked about a rehearsal: all of them, or some voices only?", about: :singer
```

The conductor described the slice: they plan a rehearsal, the singers say whether they will come, and they see who
will come and who has not answered. They answered both questions (one choir; every singer) and mentioned that
a rehearsal is sometimes called off, "but not now". After the slice is confirmed and built:

```ruby
# From conversations with the conductor. Confirmed: know_who_comes.
product :rehearsals, "rehearsals of one choir: the conductor plans them, the singers say whether they will come"
actor :conductor, "the conductor, who leads the choir"
actor :singer,    "a singer in the choir"
define :rehearsal, "a rehearsal: when and where the choir meets" do
  states planned: "on the calendar", called_off: "called off"
end
define :answer, "a singer's yes or no to one rehearsal", in: :rehearsal, of: :singer
action :plan_rehearsal, "to plan a rehearsal", creates: :rehearsal, by: :conductor do
  effect "every singer is asked whether they will come"
end
action :reply,       "to say whether one will come",                   creates: :answer,  by: :singer
action :see_answers, "to see who will come and who has not answered", reads: :rehearsal, by: :conductor

scenario :know_who_comes, :conductor, "to know who will come to the next rehearsal" do
  step :conductor, :plan_rehearsal
  step :singer,    :reply
  step :conductor, :see_answers
end
question "Who calls a rehearsal off, and what are the singers told?", about: :called_off,
         recommended: "the conductor; those who said they will come are told",
         because: "the conductor plans the rehearsals"
```

`know_who_comes` was written with `status: :draft`, became `:in_progress` when the conductor said to build it, and
lost the mark in the change that built it. Both answers became sentences, in the product and in the effect, and their
questions are gone. `called_off` is there because the conductor said it; nothing leads to it yet, so `vademecum gaps`
reports it, with the question next to it. The conductor has not decided who calls a rehearsal off, so the question
keeps the answer the agent recommended when it asked, and why; nothing is built on it.
Reminders, a deadline, voices: choir apps often have them; the conductor said none of it, so none of it is there.

## How far this has been tested

This route was run once, on an invented system (a tool-lending library), under the earlier version of this guide.
The person was simulated by a written description given all at once, so no real conversation was tested, and nobody
confirmed anything. One agent wrote the spec from it: it loaded with no gaps and 12 questions. A second agent got only
the spec and built the program (about 450 lines, 28 tests that pass) with nobody to answer. It made 21 business
decisions on its own; 14 of them had a `question` in the spec that nobody had answered, and `vademecum gaps` pointed
at none. Six of those decisions and four of those questions came from one feature that the builder wrote into the
spec itself ([`building.md`](building.md#how-far-this-has-been-tested)). That led to the rule this guide and
[`building.md`](building.md#when-the-spec-has-no-answer) now give: ask, with the answer you recommend, and wait for
the answer; build nothing on a recommendation. The guides as they are now have not been tried.

The building half was also tried on one chapter of one product, from a spec written beforehand (see
[`building.md`](building.md#how-far-this-has-been-tested)). The two specs above load, and `test/docs_test.rb` keeps
them loading. Nothing more is claimed.
