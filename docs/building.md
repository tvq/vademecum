# Building from a spec

This guide is for an AI coding agent (or a person) who builds or changes software that a vademecum spec describes.
Read [`words.md`](words.md) first: it is short, and it is the only place that says what each word means.
With neither code nor a spec yet, start from [`starting.md`](starting.md); it comes back here for each scenario.

## The spec is the source of the rules

Who may do what, what follows, which limits and rules hold: all of it comes from the spec. Not from what you know
about similar products, not from what the existing code happens to do, not from what would be reasonable.

Ask the tool before you interpret the files yourself. It resolves every name, follows roles that include other
roles, and states things no single line states, such as the gate of a place. Run it from the root of the project:
without a directory it reads the spec in `vademecum/` there (another directory goes last, as `DIR`; after `covered`
it is written as a path, with a slash, as in `./spec`, because a bare word there is a scenario).

```
vademecum about NAME       everything about a name: its definition, who creates, reads, changes and deletes it,
                           the rules, limits and questions about it, and every statement that mentions it
vademecum who ACTION       who may do it and under which conditions
vademecum may ACTOR        everything this actor or role may do
vademecum scenario NAME    a scenario as a story: each step with what it means, when it is allowed, what follows
vademecum gaps             where the spec is silent
```

The tool needs no gems and finds its own Ruby (the Ruby 4.0 that mise has installed, or else `ruby` on the path, 3.4
or newer). Exit code 69 means it cannot run here, and the message says why (no Ruby 3.4 or newer, a `ruby` on the
path that does not start, no Prism, its own files not found): neither a mistake in the spec nor a fault to work
around in the spec, and nothing has been read yet.

## Three kinds of answers

1. **The spec says it.** Build that. Every line of the answer ends with the file and line it comes from.
2. **Not stated.** The name exists and the spec says nothing about what you asked. Nobody has decided yet.
3. **The spec does not know the name** (exit code 2). The tool suggests the nearest name and tells you not to guess.
   A name you made up is not in the spec; do not add it yourself.

## When the spec has no answer

Never guess silently. Where the spec does not answer something you need, or reads two ways:

1. Look for a `question` about the same name: `vademecum about NAME` lists them. The owner may already know it is
   open.
2. If you can ask the owner, ask, and stop that piece of work until they answer.
3. If you cannot, take the reading that adds the least behaviour of your own, and write the case down where the
   owner will see it: what you needed to know, what the spec says (file and line), the readings you saw and the one
   you built.

An answer from the owner goes into the spec as a sentence, and the question is removed. The code follows the spec,
never the other way round: to change what the system does, change the spec first.

## A new feature, written now and built later

A new feature or a larger initiative goes into the spec before any code, written with the person who wants it, so
that it can be built later, perhaps by another agent in another session. The sources are that person and the spec as
it stands: what they did not say becomes a `question`, and nothing comes from what similar products do, as in
[`starting.md`](starting.md#ground-rules).

1. Ask the tool what the spec already says about the names the feature touches (`vademecum about NAME`,
   `vademecum who ACTION`), and state the feature in those names; a new name only for what is new.
2. A feature is one scenario or several, with the things, actions, permissions and effects they need. Where several
   are one hero's way to a larger goal, a `journey` ties them; a journey is not a batch of work.
3. Write it and read it back as in steps 2 to 4 of a slice in [`starting.md`](starting.md#2-one-slice-at-a-time):
   `check`, `gaps`, `scenario NAME`, a drawing where it helps. The person confirms.

In the choir of `starting.md`, the conductor answered its open question (they call a rehearsal off, and those who said
they will come are told), which was then removed. What they did not say is a new question:

```ruby
action :call_off, "to call a rehearsal off", changes: :rehearsal, from: :planned, to: :called_off, by: :conductor do
  effect "every singer who said they will come is told"
end
scenario :spare_the_trip, :conductor, "to spare the singers a trip for nothing" do
  step :conductor, :call_off
end
question "Are the singers who have not answered told too?", about: :call_off
```

The builder is handed the scenario's name: "build `spare_the_trip`" starts at `vademecum scenario spare_the_trip` and
goes on as this guide says. `vademecum covered` with the names of the scenarios already built lists those that wait.

Until it is built, the spec is ahead of the system, and the tool answers from the spec: `vademecum who call_off` says
the conductor may, though nobody can yet. Where readers must not take the feature for one that exists, the change to
the spec stays on a branch until the code lands with it. A planned change to a statement that exists, such as a new
number in a `limit`, can only be carried that way, since a name is introduced once.

## Names you can rely on

- The name of a **scenario** is stable. Use it for issues and for end-to-end tests, one test per scenario, so that
  `vademecum covered NAME…` can say which scenarios and journeys are tested.
- The name of an **action** is one business verb for the whole product. One action is often one operation of your
  interface, and it does not have to be.
- **Limits** carry numbers and units. Take the number from the spec, not from a constant in older code.
- A **rule** with a `formula` comes with examples that the tool has already checked against the formula. They are
  your first unit tests.

## What the spec does not tell you

The spec is at business level on purpose. Screens, data types, storage, interfaces and the technology are yours to
choose, or the project's own guidelines decide them. A choice of that kind must not change who may do what or what
follows; when it would, it is a question for the owner.

## How far this has been tested

Two agents, working alone from the same spec and tool, each built the rooms chapter of the Campfire example behind
a fixed interface. A set of 133 checks written beforehand passed 131 times on each build; the two failures were the
same on both and came from a check that disagreed with the spec. In 300 random runs the two builds diverged only at
one point, and that point is a `question` the spec itself lists as open: whether the creator of a closed room
belongs to it. Without that case they behaved identically over 600 runs.

This covers one chapter of one product, and both builders had the instruction given above ("the reading that adds
the least behaviour"). Permissions are structured, so two builders agree on them; effects are sentences, so they
agree on effects only as far as the sentences are unambiguous.

Writing a new feature into the spec with a person, as described above, has not been tried.
