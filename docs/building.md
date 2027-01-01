# Building from a spec

This guide is for an AI coding agent (or a person) who builds or changes software that a vademecum spec describes.
Read [`words.md`](words.md) first: it is short, and it is the only place that says what each word means.
With neither code nor a spec yet, start from [`starting.md`](starting.md); it comes back here for each scenario.

## The spec is the source of the rules

Who may do what, what follows, which limits and rules hold: all of it comes from the spec. Not from what you know
about similar products, not from what the existing code happens to do, not from what would be reasonable. What you
know of similar products has one use: the answer you recommend when you ask the owner (below).

Ask the tool before you interpret the files yourself. It resolves every name, follows roles that include other
roles, and states things no single line states, such as the gate of a place. Run it from the root of the project:
without a directory it reads the spec in `vademecum/` there (another directory goes last, as `DIR`; after `covered`,
and after `cases` with one argument, it is written as a path, with a slash, as in `./spec`, because a bare word there
is a name).

```
vademecum about NAME       everything about a name: its definition, who creates, reads, changes and deletes it,
                           the rules, limits and questions about it, and every statement that mentions it
vademecum who ACTION       who may do it and under which conditions
vademecum may ACTOR        everything this actor or role may do
vademecum scenario NAME    a scenario or a journey as a story: each step with what it means, when it is allowed,
                           when never and what follows; the events, rules, limits and questions along the way
vademecum gaps             where the spec is silent
vademecum cases [NAME]     the permission cases of the spec, or of a scenario, a journey or an action
vademecum covered          which scenarios and cases the test files of the project name, and which they do not
```

The tool needs no gems beyond what comes with Ruby and finds its own Ruby (the Ruby 4.0 that mise has installed, or else
`ruby` on the path, 3.4 or newer). Exit code 69 means it cannot run here, and the message says why (no Ruby 3.4 or
newer, a `ruby` on the path that does not start, no Prism, its own files not found, memory that has run out): neither
a mistake in the spec nor a fault to work around in the spec, and nothing has been answered.

## Three kinds of answers

1. **The spec says it.** Build that. Every line of the answer ends with the file and line it comes from.
2. **Not stated.** The name exists and the spec says nothing about what you asked. Nobody has decided yet.
3. **The spec does not know the name** (exit code 2). The tool suggests the nearest name and tells you not to guess.
   A name you made up is not in the spec; do not add it yourself.

## When the spec has no answer

What exists and what it carries, who may do what, what follows, how a rule or a limit applies and what a sentence of
the spec means are business questions. The owner answers them, never you: do not fill a hole with what seems
sensible. What you know of similar systems has one use here: the answer you recommend when you ask. The choices that
are yours are those in [What the spec does not tell you](#what-the-spec-does-not-tell-you). When you cannot tell
which kind a choice is, it is the owner's.

Do not build a scenario marked `status: :draft`: the owner has not agreed to it. Ask them, and write
`status: :in_progress` once they say to build it.

Before you write code for a scenario, ask the owner every question that `vademecum scenario NAME` lists along the way,
and those about the whole product, which `vademecum about PRODUCT` lists (when there are any, the story's last line
points there). Ask each with the answer you would choose and why, where you have one: "I would say: …, because …";
where you have none, say so. Where a question carries `recommended:`, put that answer, and if you would now answer
otherwise, say both. A recommendation is not an answer: build nothing on it. While you build, where the spec does not
answer something you need, or reads two ways:

1. Look for a `question` about the same name: `vademecum about NAME` lists them. The owner may already know it is
   open.
2. Ask the owner, with the answer you recommend and why where you have one, and stop that piece of work until they
   answer.
3. If nobody can be asked now, take no reading of your own into the code. Write the point into the spec as a
   `question` with `about:` the name it concerns, `recommended:` the answer you would choose (where you have one) and
   `because:` why;
   a question claims nothing, and neither does its recommendation. Leave unbuilt what depends on it, go on only with
   what does not, and hand the work back with [the report](#when-you-hand-the-work-back).

What depends on a question is everything its answer could change. An action is not built without the condition, the
`never` or the effect that a question is about: it is left unbuilt whole, unless the project allows building on an
assumption (below).

You build on an answer of your own only where the project's own instructions (`CLAUDE.md`, `AGENTS.md` or whatever
the project uses) say in so many words that you may when nobody can be asked. Then, before the code, write the
question with `assumed:` (what the code will do) in place of `recommended:`, and `because:` (why that answer). The
scenario you build it for keeps `status: :in_progress` until the owner answers; write no test under the permission
cases it holds; and name the line that allows it in your report. A decision already made in the code without such
a line goes into the spec the same way, and the report says the project did not allow it. Why you went on without an
answer goes into the report, not into the spec. For every later agent a question with `assumed:` is open: build
nothing more on it, change nothing of what was built on it, and put it to the owner first. When what was built on it
is taken out, `assumed:` becomes `recommended:` again.

An answer from the owner goes into the spec as a sentence, and the question is removed; their "yes" to your
recommendation, or to an assumption, writes that sentence. When they answer an `assumed:` question otherwise, their
answer is the sentence, the question goes, and the code is changed to match, in the same change. If they say "you
decide", say once more the sentence you recommend, and write it once they accept it. "I don't know yet" is an answer
too: the question stays, with your recommendation, and you go on as in step 3. The code follows the spec, never the
other way round: to change what the system does, change the spec first.

## When you hand the work back

Whenever you hand work back, give a report under these headings, each with its number, 0 too. Build it from what you
wrote into `vademecum/` in this change and from `vademecum status`, not from memory; write each answer, question and
assumption into the spec when it happens. An invented hour on `know_who_comes` in the choir of
[`starting.md`](starting.md#a-worked-example): the conductor was there for the first twenty minutes, and the
project's `CLAUDE.md` allows building on an assumption.

```text
Built: know_who_comes, except what waits below. status: :in_progress stays on it (main.rb:17).
Asked, and answered (1):
  - Until when may a singer answer? You: until the rehearsal starts, as I recommended.
    Now in the spec: reply …, by: :singer, if: "the rehearsal has not started" (main.rb:13).
Asked, no answer yet (1): in the spec with what I recommend; nothing is built on it.
  - Who calls a rehearsal off, and what are the singers told? (main.rb:23)
    I recommend: you; those who said they will come are told.
Not asked: nobody could be asked (1): in the spec with what I recommend; nothing is built on it.
  - Is a singer who joins the choir later asked about the rehearsals already planned? (main.rb:30)
    I recommend: yes.
Decided without you (1): the code does it; in the spec as assumed:. Allowed by CLAUDE.md:31 of this project.
  - May a singer change their answer after giving it? (main.rb:24)
    The code: yes, until the rehearsal starts; the last answer counts.
    Why I went on: the second answer had to do something for the scenario to be tried.
    To undo: refuse a second answer instead of keeping the last.
Not built, waits for you (1):
  - asking a singer who joins later about rehearsals already planned (waits for main.rb:30).
Looked for decisions in plan_rehearsal, reply, see_answers: who may; what follows; a number or a time;
  a default; what a person is told; what happens at an edge. Found: the one under "Decided without you".
The tool says: Open questions: 3 (assumed without the owner 1, with a recommendation 2). Scenarios in progress: 1.
  Drafts: 0.
```

A decision is anything the code does in one of these that no sentence of the spec says: who may; what follows (also
who is told, and what is kept or deleted with it); a number or a time; a default; what a person is told (not its
wording); what happens at an edge (the second time, too late, nobody there, the last one, two at once). "Decided
without you (0)" is a claim: it says you looked at each of these in each action named under "Looked for decisions
in". The number under "Decided without you" is the number of `assumed:` this change added, as the change to
`vademecum/` and `vademecum status` show.

Where vademecum itself was at fault on the way (a wrong answer, an error that misled, a word it lacks), say so below
the report, and offer to open an issue for it, as
[A problem with vademecum itself](../skills/vademecum/SKILL.md#a-problem-with-vademecum-itself) says.

## A new feature, written now and built later

A new feature or a larger initiative goes into the spec before any code, written with the person who wants it, so
that it can be built later, perhaps by another agent in another session. The sources of its statements are that
person and the spec as it stands: what they did not say becomes a `question`, asked with the answer you recommend
where you have one, and no statement comes from what similar products do (that is for the answer you recommend), as
in [`starting.md`](starting.md#ground-rules).

1. Ask the tool what the spec already says about the names the feature touches (`vademecum about NAME`,
   `vademecum who ACTION`), and state the feature in those names; a new name only for what is new.
2. A feature is one scenario or several, with the things, actions, permissions and effects they need. Each new
   scenario is written with `status: :draft`: not agreed with the owner yet; the system does not do it. Where several
   are one hero's way to a larger goal, a `journey` ties them; a journey is not a batch of work, and takes no
   `status:`.
3. Write it and read it back as in steps 2 to 4 of a slice in [`starting.md`](starting.md#2-one-slice-at-a-time):
   `check`, `gaps`, `scenario NAME`, and the page (`vademecum page NAME`) on which the owner confirms it.
4. When the owner has confirmed the story and says to build it, the mark becomes `status: :in_progress`: agreed, the
   owner said to build it; the system does not do it yet. Who works on it, and whether they have started, is the
   tracker's business.

In the choir of `starting.md`, the conductor said yes to the answer recommended with its open question (they call
a rehearsal off, and those who said they will come are told): it became a sentence, and the question was removed. What
they did not say is a new question, with the answer recommended when it was asked, and they have not said to build it
yet:

```ruby
action :call_off, "to call a rehearsal off", changes: :rehearsal, from: :planned, to: :called_off, by: :conductor do
  effect "every singer who said they will come is told"
end
scenario :spare_the_trip, :conductor, "to spare the singers a trip for nothing", status: :draft do
  step :conductor, :call_off
end
question "Are the singers who have not answered told too?", about: :call_off,
         recommended: "no: only those who said they will come", because: "the others never planned the trip"
```

Once they say to build it and the mark is `:in_progress`, the builder is handed the scenario's name: "build
`spare_the_trip`" starts at `vademecum scenario spare_the_trip` and goes on as this guide says. `vademecum status`
lists the scenarios in progress and the drafts, with the open questions.

The mark comes off in the same change as the code. That change is done when:

- the end-to-end test that carries the scenario's name passes (the name goes on it once nothing of the scenario
  waits for an answer: [Tests that carry the names](#tests-that-carry-the-names));
- every answer given along the way, wherever it was given (in the conversation, in an issue), is in the spec as
  a sentence, and its question is removed;
- `status:` is off the scenario;
- `vademecum check` loads the spec.

A scenario built except for what waits for an answer keeps `status: :in_progress`, and so does one built on an answer
nobody gave (`assumed:`), until the owner answers. When the code is already in (built elsewhere, say) and the owner
says the scenario is finished, check the rest of this list: when it holds, take `status:` off in a change of its own;
when it does not, tell the owner what does not hold and leave the mark until they say.

A draft goes on the main branch, so that `vademecum status` shows it to everyone: the scenario and every new name it
needs (a thing, an action, a rule, a limit, an event), as `call_off` above. The mark stands on the scenario only. The
tool states those new names as fact: `vademecum who call_off` says the conductor may, though nobody can yet, and
a reader takes them for built unless they look at the scenario that uses them. What the feature changes in
a statement that is already there (an `allow`, a `never` or an effect added to an action that exists; a new number in
a `limit`) cannot be told apart from what the system does today. That part stays on a branch with its code until the
code lands; since a name is introduced once, a new number in a `limit` can only be carried that way.

To drop a draft, take the scenario out. `vademecum gaps` then shows what it leaves behind, such as an action that no
scenario uses. What is left in the spec is stated as something the system does, so ask the owner whether each of
those goes too.

## Names you can rely on

- The name of a **scenario** is stable. Use it for issues and for end-to-end tests, one test per scenario, which
  carries it as `scenario :NAME` ([Tests that carry the names](#tests-that-carry-the-names)).
- The name of an **action** is one business verb for the whole product. One action is often one operation of your
  interface, and it does not have to be.
- **Limits** carry numbers and units. Take the number from the spec, not from a constant in older code.
- A **rule** with a `formula` comes with examples that the tool has already checked against the formula. They are
  your first unit tests.

## Permission cases, one test each

`vademecum cases` (of the whole spec, or `vademecum cases NAME` for a scenario, a journey or an action) lists, from
who may do what, the cases the system must pass, each under a name that stays while the statements it comes from stay
as written: `book.accountant.issued.allowed`, `book.accountant.not_issued.refused`, `book.accountant.outside.refused`,
`book.owner.refused`. The words after each name say who tries, in which situation, and whether the system carries the
action out. The head of the list says what to do with them, in these words:

Write one test per case, with its name in the test's title or in a comment. The one named tries the action in the
situation its words give (the name carries only part of it), and the system carries it out (allowed) or does not
(refused). A refused case starts from an allowed case of the same action and makes true what its words say; whatever
they do not name stays as in that allowed case, as far as the spec lets it. Its test counts only next to a passing
test of that allowed case.

- The one named is that actor, or has that role and the roles it is (`is:`), and no other role. Where a role is also
  another, the words say whom a refusal is about: "`:member` who is not `:administrator` may not" is a member without
  the administrator's role.
- The name stands verbatim, whole and on one line, in a title, a comment or a row of a table: a dot cannot stand
  in an identifier in most languages ([Tests that carry the names](#tests-that-carry-the-names)). An `allowed` test
  checks that the action is carried out, a `refused` test that nothing was carried out: a refusal alone passes on
  a system that does nothing.
- A question about the action, about what it acts on, about a name in its conditions or about who acts holds all the
  cases of the action until the owner answers, also one with `recommended:` or `assumed:`: write no test under them
  yet. The tool prints the questions about the action in full, and counts the others, with `vademecum about NAME` for
  each name they are about.
- An action with no standing line under it (none of the three below) is used by a scenario the system does: its
  cases are built and tested now.
- The cases of a scenario in progress (`of scenarios in progress`) are built and tested with that scenario.
- The cases of no scenario (`of no scenario`) are stated as fact, as everything in the spec is: test them, and report
  the gap to the owner.
- The cases of a draft (`of drafts only`) are not built and not tested. A draft's change to an action that exists
  (an `allow` or a `never` added) reads as what the system does today, which is why that change stays on a branch
  ([A new feature, written now and built later](#a-new-feature-written-now-and-built-later)).
- A case whose situation the built system cannot produce is reported to the owner, not given an empty test.
- What is listed under "Left to a reading" (a condition written as a sentence, and the forms the list names) has no
  case: read it in the spec, and where it is not clear, ask the owner and wait. What follows an action, rules and
  limits give no cases at all; their tests are yours to write from the spec.

## Tests that carry the names

`vademecum covered`, run from the root of the project without names, reads the project's test files and sets the
names on them against the spec:

- each scenario done or in progress, and a draft when a test file names it, with the places where the test files
  read name it, or the note that none of them does;
- each action, with how many of its cases the test files read name and which they do not; for an action whose cases
  no test should carry yet (an open question holds them, or only drafts use the action), where they are named
  instead. The actions an open question holds are counted, and listed only where a test file names one of their
  cases;
- a marker `scenario :NAME` for which the spec has no scenario, and the name of a case that the spec does not have
  but whose first part is an action and second an actor or a role of the spec, each with its place. Other dotted
  names are not taken for the names of cases, and nothing is said of them.

It reads text and runs nothing, so it cannot tell whether a test under a name passes, or tests what the name says.
Its last line says so.

It reads two markers, each whole on one line of a test file, wherever it stands on that line (a comment, a title,
a string, a row of a table):

- `scenario :NAME` on the end-to-end test of a scenario: the word `scenario` in lower case, a space, a colon and the
  name as the spec writes it. It goes on the test once nothing of the scenario waits for an answer; until then the
  answer lists it among those no test file that was read names, which is true.
- the name of a permission case, with its dots, as `vademecum cases` prints it.

A name the program puts together while it runs (`f"issue.{who}.refused"`, a loop over a table of actors) is not
read. Neither are RSpec metadata (`scenario: :get_paid`), tags (`@get_paid`), pytest marks or the title of a Gherkin
scenario: put the marker in a comment next to them. A marker in a comment counts like any other, also above a test
that is skipped or empty, so it goes on a test that walks the scenario's steps. In the accounting example
(`get_paid` is one of its scenarios, `issue.owner.outside.refused` one of its cases):

```text
# test/system/get_paid_test.rb (Minitest)
# scenario :get_paid
test "the owner gets paid for the work done" do
test "issue.owner.outside.refused" do

# spec/system/get_paid_spec.rb (RSpec)
it "the owner gets paid for the work done" do  # scenario :get_paid
it "issue.owner.outside.refused" do

# tests/test_invoices.py (pytest)
def test_get_paid(page):  # scenario :get_paid
def test_an_owner_outside_the_company_cannot_issue():  # issue.owner.outside.refused

// e2e/get-paid.spec.ts (Playwright, Jest, Vitest, Mocha)
test("the owner gets paid for the work done", async ({ page }) => {  // scenario :get_paid
test("issue.owner.outside.refused", async () => {

// invoice_test.go (Go)
func TestGetPaid(t *testing.T) { // scenario :get_paid
t.Run("issue.owner.outside.refused", func(t *testing.T) {

// src/test/java/com/example/InvoiceTest.java (JUnit)
@Test void getPaid() { // scenario :get_paid
@Test @DisplayName("issue.owner.outside.refused") void ownerOutsideCannotIssue() {

# features/get_paid.feature (Cucumber)
# scenario :get_paid
Scenario: The owner gets paid for the work done
Scenario Outline: An owner outside the company may not issue an invoice
  Examples:
    | case                        |
    | issue.owner.outside.refused |
```

The test files are found, not given: the files below a directory named `test`, `tests`, `spec`, `specs`, `e2e`,
`__tests__`, `cypress` or `playwright`, and the files named like a test (`*_test.*`, `*.test.*`, `test_*.*`,
`*_spec.*`, `*.spec.*`, `*Test.*`, `*.feature` and a few more); when it reads none, the answer says all it looked
for. It does not enter hidden directories or dependencies (`node_modules`, `site-packages` and a few more), nor,
outside a test directory, build output (`vendor`, `build`, `dist`, `tmp` and a few more), and it follows no link.
Documents and reports (`*.md`, `*.txt`, lock files and a few more) are not read, and those in a test directory are
counted. Files over 1 MB, files with a zero byte (binary, or UTF-16), files and directories it cannot read, links in
a test directory or named like one or like a test file, and other projects (a directory with a `.git` of its own, or
with a `vademecum/` of its own when it is no test directory and lies in none) are not read either: the first row of
the answer names them, and a name on them is not counted.

The test files are read only when the spec stands directly in the current directory. For a spec elsewhere (`DIR`)
none is read, and the answer says what to do; for a spec that is one file there, the files that stand next to it are
not read as tests. Given names, `vademecum covered NAME…` reads no file: the names are the scenarios you have
covered, and it says their share.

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

This covers one chapter of one product. Both builders had an earlier instruction for a point the spec left open,
"take the reading that adds the least behaviour of your own", which this guide now gives only where the project
allows it, and then with the reading written as `assumed:`. Permissions are structured, so two builders agree on them;
effects are sentences, so they agree on effects only as far as the sentences are unambiguous.

The trial described in [`starting.md`](starting.md#how-far-this-has-been-tested) built from a spec alone under that
same instruction; what it found is why the instruction was dropped. Writing a new feature into a spec was tried once
in that run: the builder wrote one feature into the spec from one sentence of the simulated person and built it
itself. Nobody confirmed it, two of the builder's own readings went into the spec as statements, and it accounts for
6 of the 21 business decisions and 4 of the 14 open questions. The hand-over to a later builder has not been tried.
