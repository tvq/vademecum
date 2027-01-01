# Drawing a spec

A spec is text, and some questions are answered faster by a picture: in what order things happen, how a thing moves
through its states, what lives where. This page says which picture answers which question, what `vademecum draw` gives
today, and what we advise against.

## The one rule

**A diagram is derived from the spec, never drawn by hand.** A hand-drawn diagram is a second description of the
system, and it starts to disagree with the first one the day after it is made. `vademecum draw` writes diagrams as
text ([Mermaid](https://mermaid.js.org)), which GitHub and GitLab render inside Markdown. There is no build step,
the diagram sits in the repository next to the spec, and drawing it again after a change is one command.

## Which picture for which question

The commands are run from the root of the project, where the tool reads the spec in `vademecum/`. For a spec in
another directory, give it as the last argument: `vademecum draw states NAME DIR`. In `draw map` with one argument
after `map`, that argument is the directory only when it is written as a path (`vademecum draw map ./spec`);
otherwise it is an area or a place. After `draw`, the words `scenario`, `states` and `map` always name the kind of
drawing.

| Question | Picture | Command |
|---|---|---|
| In what order does somebody get what they came for, and what does the system do each time? | Sequence diagram of one scenario | `vademecum draw scenario NAME` |
| Which scenarios make up a longer way through the product? | A strip: the scenarios of a journey one under another, each with its steps | `vademecum draw scenario JOURNEY` |
| How does a thing live: what does it start as, what moves it, where can it get stuck? | State diagram | `vademecum draw states NAME` |
| What exists, where does it live, whose is it, what does it have? | Map: areas as boxes around what they define, where a thing lives and whose it is under its name | `vademecum draw map [AREA or PLACE]` |
| Who may do what? | Not a diagram: a table, one row per action, one column per role | in `vademecum draw` |
| Everything at once, for those who read the spec on GitHub | One Markdown document with all of the above | `vademecum draw > vademecum/DIAGRAMS.md` |
| Everything at once, or one name, for the person who confirms the spec | One HTML page with all of the above and the answers | `vademecum page [NAME]` |

A spec is confirmed with the person on the page: each drawing stands there at the full width of the page, with its
sketch for where the picture does not come, and each scenario with its story. The Markdown document is an option;
GitHub shrinks a drawing wider than its column.

The examples have their documents drawn: [`examples/campfire/DIAGRAMS.md`](../examples/campfire/DIAGRAMS.md) and
[`examples/accounting/DIAGRAMS.md`](../examples/accounting/DIAGRAMS.md).

### Scenarios: a sequence diagram

A scenario is a conversation between people and the system, so it is drawn as one. The hero stands next to the
system, other actors to the left, outside services to the right. Each step is an arrow labelled with the action,
its definition and the note of the step. A step that happens outside the system is a note over the person who
takes it. Calls to outside services (`via:`) are arrows from the system. The other effects of a step are one note
under the arrow. An outside service is drawn only when a step of this scenario calls it: one named only in an effect
said for another kind or state than the step is taken for is not there.

The label of a call and each line of a note say an effect in the words of the story, the `then:` line of `vademecum
scenario NAME`: what follows, in which of several states (`to:` with a list), under which condition, why (`because:`)
and about what (`about:`). An action that itself goes through a service (`via:` on the action) has an arrow labelled
with the name of the service.

An action can have many effects, and a picture with twenty notes is not a picture any more. So a note lists at
most five effects, those written by the scenario's own area first, and says how many it left out. In the drawn
document (`vademecum draw`) these are listed under the drawing, step by step, as text like every name and sentence
outside the drawings there; on the page of the whole spec the story under such a drawing stands open. `vademecum
scenario NAME` prints every effect of each step. The note itself points to `about ACTION`, which lists every effect of
the action, not only those of this step: a step taken for one kind or state leaves out the effects said for another.

The text of a note and the label of an arrow are cut into rows of at most 30 characters, between words. At the top of
the drawing three lines (`---`, `config: …`, `---`) hold settings for Mermaid, the same in every scenario: the
participants stand closer together (`actorMargin: 10`) and in smaller boxes (`width: 100`) than Mermaid sets them, and
the font is named, so that Mermaid measures a note in the font it draws it in and the text stays in its box on any page.
Drawn so, the widest scenarios of the Campfire example are some 900 to 1,065 pixels wide, close to the 880 or so of
GitHub's column, and longer than they would be otherwise.

We chose a sequence diagram over a flowchart because a flowchart loses who is acting, and over Mermaid's own
`journey` chart because that chart needs a satisfaction score for every step, which a spec does not have and
should not invent.

### Journeys: a strip of scenarios

A journey is drawn from top to bottom, one box per scenario with its goal as the title and its steps inside, one under
another too. Side by side the scenarios would be wider than a page can show. Steps taken outside the system have round
corners. A title has at most two rows, longer ones for a long goal, and a line of settings at the top (`config: …`,
the same in every journey) keeps room for the second. Effects are left out: a journey is about the order of goals.
This is the backbone of a user story map, and it is a good first page for somebody planning work.

### States: the life of a thing

One box per state, an arrow per action or event that moves the thing, labelled with its name; events are marked.
The diagram starts at the initial state (the one that a `starts_as` without a condition names, or else the first
one listed), at every `starts_as` with a condition and at every state that an action creates the thing in
(`creates:` with `if:`). A move that names no `from:` starts where its condition says the thing is: `if: :draft`
when the action is about this thing, `if: { invoice: :draft }` in an effect on another one. With no such condition
it may start anywhere, so it is drawn once, from a box called "any state", instead of once from every state.

This picture checks the spec as much as it explains it. A state with the note "nothing leads here" is a gap. A
state with no arrow out is either final or forgotten. An "any state" arrow into a state such as `failed` is worth a
second look: can a finished import really fail? So is a second start that nobody meant. It comes from a `starts_as`
with a condition or from `if:` on the action that creates the thing; where the thing never starts in the first
state listed, a `starts_as` without a condition says where it does start.

### The map

An area is a box around what it defines, wherever that lives: Campfire's `message` lives in a room, and stands in
`conversation`, the area that defines it, not in `rooms`. What no area defines stands outside every box. Where
a thing lives (`in:`) and whose it is (`of:`) are marks under its name, `in room` and `of user`, one for each name;
no box and no arrow repeats them. A place is a node like any other, with the mark `place`. A solid arrow says what an
entity has (`one`, `many`), with the name of the link; a dotted arrow says who belongs to a place (`accessed_by`).
Actors have round corners and list their roles. A role that belongs to a place without a thing of its own
(`accessed_by` without `through:`) stands there by its name, with round corners too. In a sketch the marks stand beside
the name: `membership — in room, of user`.

The map of an area holds what the area defines, what lives in its places, what these things have, the things they live
in and whose they are, each in the box of its own area: the map of `rooms` shows `message` in a box `conversation`.
Whoever belongs to a place by a dotted arrow is drawn with it; a sketch says that tie in a row with their name.
The map of a place does the same for the place and what lives in it. A thing counts under one place, the one that its
`in:` leads to, and that place is drawn with it. A place inside a place is not on the map of the outer one, and
a place that only a mark names, the one around a place, may not be drawn.

The map runs across (`flowchart LR`) and every area runs down (`direction TB`). Mermaid sets what no arrow joins beside
that way, so the areas stand one under another, and what an area defines stands in a row, or in two or three under a
newer Mermaid: a map to scroll down, at a width a page can show. An arrow over the border of an area makes Mermaid
pass over the direction of that area: its things then stand one under another.

A map of a whole product is an overview, good for the first five minutes. For working on one chapter, draw the
area: `vademecum draw map rooms`. A map with few arrows and marks says something too: the spec names things without
saying how they are tied together.

### Permissions: a table

Who may do what is a grid, and a grid is a table. `vademecum draw` prints one row per action and one column per
actor or role: `yes` when the action is allowed without a condition of its own, `if` when only under a condition,
empty when not at all. The conditions, the `never` lines and the gate of the place are in `vademecum who ACTION`.
Drawing permissions as arrows from roles to actions gives a picture nobody can read.

## In a terminal: the sketch

A Mermaid block is a picture on GitHub and code in a terminal. `vademecum sketch` prints the same drawings as plain
text: the same kinds, asked for the same way (`vademecum sketch scenario NAME`, `sketch states NAME`, `sketch map
[AREA or PLACE]`, and `sketch` alone for all of them, the table of who may do what included), and the same facts,
worked out by the same code. A sketch shows what the drawing of the same kind shows and nothing more, with two
exceptions, both in a scenario: the mark of a scenario the system does not do yet, in its first line, and what a
step does to the state of a thing, after the name of its action (`issue (invoice: draft → issued)`). The conditions
of the steps stay out, and the last line says where they are.

A line has at most 100 characters, and a line break of any kind in a name or a sentence is a space, or nothing at the
start or the end of a sentence. A terminal gives a wide character, such as a Chinese or Japanese one, two columns, so
a sketch in such a language comes out wider. A scenario with one or two actors has a column for each, the hero first,
and each step is written under whoever takes it; from three actors on, each row starts with its actor instead. Calls
to outside services (`→`) and what follows (`•`) stand in the column of the system. In a life, `──▶` before a state
marks where the thing starts:

```
$ vademecum sketch scenario get_paid examples/accounting
get_paid: as owner I want to get paid for the work done
   owner     accountant
1. draft_invoice: to prepare an invoice
2. issue (invoice: draft → issued): to issue an invoice
3. send: to send an invoice to the customer
4.           book: to book an invoice
5. mark_paid (invoice: issued → paid): to mark an invoice as paid — when the bank did not report the
   payment itself
The conditions of each step and what stands along the way: vademecum scenario get_paid
$ vademecum sketch states invoice examples/accounting
invoice: ──▶ draft ──issue──▶ issued ──mark_paid──▶ paid
                              issued ──payment_reported (event)──▶ paid
```

Draw what is kept and read where Mermaid is rendered: the drawn document, a pull request, an issue. Sketch what is
read once, where it is asked for: in a terminal, or in a session with an agent asked to show a scenario, the life
of a thing or the map.

## In a browser: the page

`vademecum page` writes the whole spec as one HTML page, for a person who would rather see it than read it;
`vademecum page NAME` writes the page of one name. It prints where the page is, and the `file://` address to open.
With one argument after `page`, that argument is the directory only when it is written as a path
(`vademecum page ./spec`); otherwise it is a name.

The page is made of what the other commands answer and of nothing else. The whole spec: what the product is
(`about` the product), what waits (`status`), the map, the table of who may do what, the life of each thing with
states, and each scenario and journey with its drawing and, folded under it, its story (`scenario NAME`), which
stands open where a note in the drawing of a scenario leaves effects out. The page of a scenario or
a journey holds its drawing and its story; that of an area or a place, its map, and the drawing of its states if it
has them; that of a thing with states, that drawing; then what `about` says of the name. Any other name gets what
`about` says. Like the drawn document, the page is written again after a change of the spec, never edited; it says
when it was written and from how many files and statements.

Each drawing stands twice: as the Mermaid text `draw` prints, and as its sketch. Mermaid draws the pictures in the
browser. The page fetches Mermaid's one-file build from jsDelivr when it is opened, at the exact version written in
`Book::MERMAID` (`lib/vademecum/page.rb`) next to the hash of that file, and the browser runs the file only if it has
that hash. The request for it carries nothing of the spec. The page runs no script of its own, and its policy
(a Content-Security-Policy in the page itself) lets the browser load that one script and no other resource: no image,
font, frame, connection or form. The policy cannot keep a script from leading the page elsewhere; what keeps the spec
on the machine is that the only script that runs is that file, pinned by its hash. Once a picture is drawn, its sketch
is hidden. Without network, with the CDN blocked, or where Mermaid fails on a drawing, the sketch stays and the page
reads as text; Mermaid's own picture of the error is hidden. The pictures stand on a light panel in a dark scheme
too, as Mermaid's own look is light. On paper a sketch is set small enough for its 100 columns. A page with no
drawing, such as that of an action, loads nothing.

The page goes into the user's cache directory (`$XDG_CACHE_HOME`, or else `~/.cache`) as
`vademecum/PRODUCT-XXXXXXXX/index.html`; the eight characters come from the path of the spec, so two specs of one
name get two pages. When the cache cannot take it, the page goes into a directory of the user's own in the temporary
directory (`$TMPDIR`, or else `/tmp`), `vademecum-UID/…`, and the answer says why. It never goes into the project,
so nothing lands in the repository to be committed by mistake. A spec has one page: every `page` of it writes the
same file, so a tab open on it shows the last page asked for once it is reloaded. Only the user may read the page.
The directories of vademecum's own below the cache or the temporary directory, `vademecum/` or `vademecum-UID/` and
the page's own in it, are taken only as real directories of the user's that nobody else may enter, never through
a link. When no directory takes the page, the tool exits with 73 and names each one with its reason; that is no
mistake in the spec. `page` is the only command that writes a file.

A browser installed as a snap or a Flatpak, as Firefox and Chromium are by default on Ubuntu, may not be able to
open files under `~/.cache` or in `/tmp`; this has not been checked. There, copy the page where that browser can open
it.

### A new version of Mermaid

The version and the hash stand in one place, `Book::MERMAID`, and change only together, by someone with network and
a browser:

1. Take the newest Mermaid `11.x.y`, and compute the hash of the file the page will fetch:
   `curl -fsSL https://cdn.jsdelivr.net/npm/mermaid@11.x.y/dist/mermaid.min.js | openssl dgst -sha384 -binary |
   openssl base64 -A`.
2. Compute it for the same file of the published package as well (`npm pack mermaid@11.x.y`, then
   `package/dist/mermaid.min.js`): equal hashes show that the CDN serves the published file. Write the address, and
   `sha384-` followed by the hash, into `Book::MERMAID`.
3. Open from `file://`, in Chrome and Firefox, the page of Campfire, the page of the choir's scenario in the README and
   the page of a spec with odd names, and check: the pictures come and the sketches go; the console shows no breach of
   the policy (if Mermaid needs more than the policy allows, stop and ask the owner); offline, or with one character
   of the hash changed, the page shows the sketches and the note on them; dark mode; print preview.

The limit of large maps below holds on the page too.

## Turning the text into images

GitHub, GitLab and most Markdown viewers render the Mermaid blocks as they are. For a slide or a PDF, render a
diagram with [mermaid-cli](https://github.com/mermaid-js/mermaid-cli):

```
bin/vademecum draw scenario ask_bot examples/campfire > ask_bot.mmd
mmdc -i ask_bot.mmd -o ask_bot.svg
```

Every diagram of both examples has been rendered this way (Mermaid 12.4) to check that the text is valid. A name or a
sentence of a spec stands in a drawing as text and adds nothing to it, no line, link, markup, Markdown string, math,
icon, directive or direction: `draw` writes what Mermaid would take as more than text (`<`, `>`, `#`, `;`, `"`, a
backtick, the first of `%%` or `[[`, a letter of `direction LR` and its kin; in the life of a thing, where Mermaid
reads a label as Markdown, also `*`, `\`, an `_` that does not stand inside a word, and a `:` before another or at the
end) as Mermaid's entity codes, sets a word joiner, which shows as nothing, inside `$$`, `fa:fa-NAME`, `\n` and both
halves of Mermaid's own spelling of a code (`ﬂ°`, `¶ß`), writes a line break as a space (at the start or the end
of a sentence as nothing), and gives a name that is not a plain word an id of its own. In the same way `&lt;` stands
as written, and Mermaid neither drops a `wrap:` at the start of a text nor cuts a line that reads as a style
(`style x fill:#fff;`). On the map the spaces inside a name, also inside a mark, are
no-break ones: Mermaid wraps a long label at its spaces, and the end of a name (`… of buyer`)
would stand on a row of its own like a mark. Wherever a text of a spec is shown, in a drawing, a sketch, the drawn
document or the page, it stands in the order it was written: the characters that embed, override or isolate a
direction of writing (U+202A to U+202E, U+2066 to U+2069) are left out, the marks that a text written from right to
left needs (U+200E, U+200F, U+061C) stay, and a control character is a space. A few texts still look otherwise than
written ([`status.md`](status.md#known-weaknesses)). The tests of this repository check every line of the text against
what `draw` writes, on both examples and on specs that try; they do not run Mermaid.

## What we advise against

- **One diagram of everything.** Above roughly fifteen boxes people stop reading. Draw per scenario, per thing,
  per area.
- **Diagrams edited by hand**, or kept in a drawing tool. They cannot be checked against the spec.
- **Class diagrams with attributes and types.** That is the level of implementation; the spec is deliberately
  above it.
- **BPMN and swimlanes** unless the audience already reads them. A sequence diagram says the same with less to
  learn.
- **Colour as the only carrier of meaning.** The diagrams use shape and labels, so they survive printing and
  colour blindness.

## Limits of the drawings today

- A scenario shows conditions on effects as text; it does not branch. A scenario with real alternatives is better
  written as two scenarios.
- State diagrams cover the life of an entity (`states :a, :b`), not its named features
  (`states :involvement, "…", …`), and they do not show deletion.
- The map shows links the spec states. It does not guess a link from a sentence.
- Mermaid lays out large maps poorly. For a product with dozens of things, draw the areas one by one. If that is
  not enough, `vademecum data` prints the whole spec as data ([`data.md`](data.md)), from which a program of your own
  can write for Graphviz, D2 or an interactive viewer.

## Ideas not built

- Open questions and gaps drawn into the scenario they touch, so a reviewer sees them where they matter.
- Coverage on the journey strip: scenarios with an end-to-end test in one style, the rest in another.
- A difference between two versions of a spec as a picture: what a change adds to a scenario or a life.
