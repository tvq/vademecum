# Status

How far vademecum has been tried, what is weak in it and what is not built. The [README](../README.md#status) gives
the short version.

This is an early version. The vocabulary has gone through four rounds and may still change.

## What has been tested

- **The loader:** 192 deliberate mistakes that cover every word and option; each stops loading at the right line
  with a message that says what is wrong. A Ruby file that is not a spec file, next to the spec or in place of it,
  stops loading before any file runs; a file that cannot be read is named in one line. Lists that hold themselves,
  lists too deep, objects of Ruby and text that is not UTF-8 are tried in every option: each is one error at its line,
  never a backtrace. Only in a default, a source and the values of an example may a list be that deep or hold itself,
  and a range stand (`1..3`). Where a check reads one statement to judge another and the one it reads is itself
  refused, only the refused one is said; this is tested on small specs, with the whole list of errors. What a message
  advises for an option that says nothing is done to the letter, for every option, and the spec then loads. A name with
  a character that is not shown (a direction or control character, a zero-width one) is refused with its code, `U+202E`,
  since it would read as another name does; a sentence may hold one, but not that alone.
- **The command line:** the launcher is tested with stand-ins for mise and Ruby on an otherwise empty path: which
  Ruby it takes, that it tells mise not to install, that the project's Ruby settings and `CDPATH` stay out, that it
  reaches the program through links, and that arguments and exit codes pass through. Whether a `ruby` on the path
  that does not start, or a missing file of the tool, gives code 69 with its own message is tested too,
  and so are memory that has run out (code 69 and one line; the error is raised in the test, memory is never used up),
  an answer that a full disk or a closed output does not take (code 74) and a pipe that its reader has
  closed. No text of a spec moves the cursor or turns a line round in a terminal: an answer shows a control character
  as a space; a line break in a sentence (a carriage return alone too), with the space around it, as one space inside
  the sentence and as nothing at its start or its end, as the drawings do; and leaves out the characters that set what
  follows them in another order. An error shows them as Ruby writes them (`\u202E`), and `data` keeps them. A signal
  (Ctrl-C) sent while the tool starts, loads, checks or answers ends it by that signal, without a word about the spec.
- **The gaps:** every kind is found on a small spec, closed by a statement, and shown next to a question.
- **Whether two builders arrive at the same software:** two AI agents built one chapter of the Campfire example
  independently from the spec and the tool. They agreed on all 76 permission checks and diverged only where the
  spec itself lists an open question. One chapter of one product; details in [`building.md`](building.md).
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
  answered; `vademecum gaps` pointed at none. The guides now say: ask, with the answer you recommend, and wait for the
  answer. The guides as they are now are untried; details in
  [`starting.md`](starting.md#how-far-this-has-been-tested). A test keeps its worked example loading.
- **Writing a new feature into a spec before it is built** (a section of [`building.md`](building.md)): tried once,
  in the same run. The second agent wrote one feature into the spec and built it itself. Nobody confirmed it, two of
  the builder's own readings went into the spec as statements, and it accounts for 6 of the 21 decisions and 4 of
  the 14 open questions. The hand-over to a later builder was not tried.
- **The marks and the status** (`status: :draft` and `status: :in_progress` on a scenario, `vademecum status`, and
  the plugin's hook that prints it when a session starts): new, and untried in use.
- **The sketches** (`vademecum sketch`, the drawings as plain text for a terminal): new, and untried in use.
- **Recommendations and assumptions on a question** (`recommended:` and `assumed:`), their order in `vademecum
  status`, and the report of what the agent asked and decided
  ([`building.md`](building.md#when-you-hand-the-work-back)): new, and untried in use.
- **The permission cases** (`vademecum cases`): the cases of the choir in the README and all 27 of the accounting
  example are tested by name and in order against lists written by hand; of accounting, the words as printed are
  compared for four actions (every case of `issue` and of `book`, the allowed case of `mark_paid` and of
  `let_out_accountant`). Campfire's by their counts and by ten of its actions by name. Each form of condition that
  gives a case, and each form left to a reading, is tested on a small spec, with the whole list of its cases; so are
  nevers that together hold wherever a possibility does, and conditions too many to work out at once. New, and
  untried in use: no builder has written tests under them yet.
- **The page** (`vademecum page`, the spec or one name as one HTML page for a browser). The pages of both examples,
  the README's spec, a spec of hostile names and one that tries to add links and directives to the drawings are read
  as text by a small parser in the test: every drawing stands as `draw` prints it, next to its sketch; every text is
  the answer it was made from; nothing a spec says adds a tag, an attribute or a script to the page's HTML; the policy
  and the one script are as written. Where the page goes, the fallback to the temporary directory, a planted link or
  file, a directory of another user's, a broken output, a write that an error or a signal cuts short (no half-made file
  stays, and the page of before does) and exit code 73 are tested in scratch directories. The page has been opened only
  in headless Chromium, with both examples: every drawing was drawn (29 on the Campfire page, 1 on a scenario of
  accounting), and again once the scenarios carried settings, on the same pages and on that of one
  Campfire scenario. Not looked at in Firefox or Safari, nor on a phone. New, and untried in use.
- **What a spec says, in a drawing** (`draw`, and so the page): no name or sentence adds to the Mermaid text a line, a
  row of a label, a link, markup, a Markdown string, math, an icon, a choice of states, a directive or a direction of
  its own. `draw` writes a line break (a carriage return alone too) as a space, or at the start or the end of a sentence
  as nothing, and every other control character as a space, and leaves out the characters that would set what follows
  them in another order (U+202A to U+202E, U+2066 to U+2069); `<`, `>`, `#`, `;`, `"`, a backtick and the first of
  `%%` or `[[` as Mermaid's entity codes; one letter of `direction` before a way (`direction LR`) as its code; in the
  life of a thing, whose labels Mermaid reads as
  Markdown, `*`, `\` and an `_` that does not stand inside a word, and a `:` that stands before another or at the end,
  where the text of a move would end, as their codes; a word joiner (U+2060, which shows as nothing) after the first
  `$` of `$$`, after the colon of `fa:fa-NAME`, after the backslash (itself a code) of a literal `\n`, which Mermaid
  takes for a line break, and after the `ﬂ` of `ﬂ°` and the `¶` of `¶ß`, Mermaid's internal spelling of the start and
  the end of a code, since Mermaid looks for these after it has decoded its codes in a label that holds a line break;
  the spaces inside a name in a node of the map, also inside a mark, as no-break ones, so that a long name does not
  wrap into a row that reads as a mark; `&lt;` and its kin, which on a map, in a life and in a journey would show as
  one character, with the `&` as a code and a word joiner after it; the colon of `wrap:` or `nowrap:` at the start of
  a text of a scenario, which Mermaid would drop, as its code; one letter of `style` or `classDef` as its code in a
  line that Mermaid would take for a style (`style …:#…;`) and cut; and a name that is not a plain word (letters,
  digits and `_`), or has one of these two words in it, as an id of its own. A test checks every line of every drawing
  against what `draw` writes, on both examples and on specs that try. That Mermaid then shows the text as text was
  seen in headless Chromium, on such specs.
- **How wide a scenario is drawn:** every scenario of both examples was rendered in headless Chromium by Mermaid 11.17.2
  and 12.4.1, on a page with a sans-serif font and on one with none. The widest is 1,065 pixels wide (1,660 before its
  texts were cut at 30 characters and its participants set closer), no note is wider than its box, and every text is
  there. In both journeys of Campfire no title of a scenario is covered by a step. On github.com (2026-12-31, the drawn
  documents of both examples as files of a branch) the settings at the top of a scenario are taken and not shown, a
  journey runs from top to bottom with its titles whole, and the widest scenario is shrunk to the column and can still
  be read. Every drawing has its frame, each of its own height (29 and 5); four of each document were looked at.
- **The names read from the tests** (`vademecum covered` without names): the answer is tested from values handed in,
  the walk on trees written in a temporary directory (links, pipes, files it cannot read, other projects inside,
  a file name that is not UTF-8, the C locale), and the markers on invented test files of Minitest, RSpec, pytest,
  a TypeScript runner, Go, JUnit, ExUnit, Rust, Cucumber and tables in CSV, JSON and YAML, with what is taken
  wrongly and what is missed pinned. New, and untried in use.
- **The spec as data** (`vademecum data`): tests hold it against the spec and the prose answers, on both examples and
  on invented specs: every statement is there with its file and lines, every value is one that JSON has, and
  [`data.md`](data.md) names every key. New.

## Known weaknesses

- A spec file is Ruby, and it runs when it is loaded. Only its top level is checked beforehand; Ruby written inside
  a sentence or inside a block runs as it stands. Load only a spec you trust, as you would run only code you trust.
  The plugin's hook loads the spec of the project when a session starts.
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
- `recommended:` and `assumed:` are the word of whoever wrote them, like a mark, and so is the report of what the
  agent asked and decided: the tool counts what is written, and cannot tell whether a question was put to anybody or
  what the code does. A decision the agent did not notice it was making is in no record.
- A mark is somebody's word, and nothing checks it but the names on the tests, which are words too. `vademecum
  covered` reads names and runs nothing: a marker counts above a test that is empty, skipped or failing, in
  a comment or in a pasted list, and code that reads like a case's name (`if send.owner.allowed:`) counts as one.
- `vademecum covered` finds test files by where they stand and how they are named, and misses other layouts:
  integration tests of Maven and Gradle not named `*Test` (`src/it/java/GetPaidIT.java`), tables in Go's
  `testdata/`, `Tests/` with a capital (Swift, .NET), Perl's `t/*.t`, and Rust's tests inside source files. A name
  the program puts together while it runs is not read, nor one written with a letter and a combining mark
  (decomposed, as names copied from macOS file names may be): `ę` written as `e` and its ogonek breaks the name.
- A case whose situation the built system cannot produce gets no test, so `vademecum covered` keeps it as not named.
- The mark stands on scenarios only. An action, a rule or an event written for a draft carries none and reads as
  fact: `vademecum who` answers for an action of a draft as if the system did it.
- The name of a permission case is made of the names of its conditions in the order the line says them: reordering
  `if: [:closed, :creator]` renames the case, and a test under the old name no longer matches.
- Permission cases come only from who may do what. A condition written as a sentence, `unless:` with a list, a
  condition on another thing with a list or several pairs, and a setting whose default is not `true` or `false` are
  left to a reading; so are some cases of acting from outside a place (the list says which).
- Where the thing of an action lives inside a place that is itself inside a place, the tool does not work out which
  belonging the action takes: only who is not named gets cases, and the rest is left to a reading.
- The tool does not always tell whether the situation of a case can arise: a creator, an owner or a member that the
  names of the spec never allow still gets cases. A builder reports such a case to the owner.
- The page (`vademecum page`) goes into `~/.cache`, or else `/tmp`. A browser installed as a snap or a Flatpak, as
  Firefox and Chromium are by default on Ubuntu, may be unable to open either; this is unchecked. The page also stays
  in the cache after the session, readable by the user alone.
- Where Mermaid fails on a drawing of the page, its picture of the error is hidden and the sketch stays. The page
  loads Mermaid at a pinned version, which may lay out a drawing otherwise than GitHub does, and which grows old until
  someone changes it by hand.
- Some texts look otherwise in a picture than written, though never as more than text. On the map a long name may
  still wrap where it has no space, after a hyphen or between Chinese or Japanese characters
  (`a_name_of_some_length_here-of buyer`), a long mark after its `in` or `of`, and a long list of roles after a comma;
  what follows then stands on a row of its own, like a mark. The sketch has no such rows. Mermaid draws no picture of
  a text over 50,000 characters, for which it shows a notice instead while the page hides the sketch (a map of some
  250 things with names that are not plain words reaches it, as such a name makes a longer id), nor of a map with more
  than 500 ties, for which it shows an error, which the page hides, so that the sketch stays. Campfire's longest
  drawing has about 2,500 characters.
- In the drawn document a name or a sentence outside the drawings (a heading, a goal, a cell of the table, an effect
  listed under a drawing) stands as written, and an address in it is no link: seen in three Markdown renderers, marked,
  markdown-it and md4c. md4c alone shows the backslash that `draw` sets before a pipe in the name of an action, which
  stands in a code span. GitHub was checked on 2026-12-31, before scenarios and journeys were drawn narrower; what it
  shows since stands above, under how wide a scenario is drawn. On github.com every drawing in the `DIAGRAMS.md` of both
  examples was drawn (29 of 29 and 5 of 5), and the lists show as lists. GitHub's own Markdown renderer (its API, given
  38 hostile items of such a list, as a file and as a comment) keeps the list whole, with every item in its place. It
  turns the code of an emoji (`:rocket:`) into the emoji, and no backslash prevents that; it can make an address
  (`http://…`, `www.…`, a mail address) a link, with its text left as written. As a comment it also shows `$x$` as math,
  `@name` as a mention and `#1` as a reference. Which of these a file in a repository shows was not seen, because no
  such document is committed.
- The Campfire example was derived from code and never confirmed by its owner. It has 37 gaps and 22 questions.

## Not built yet

Generators for issues and end-to-end tests, the marks in the answers of `who`, `may` and `about` an action and in the
drawings, a strict form of `covered` for CI, names given on standard input, and, from names given (`covered NAME…`),
the same answer as from the tests, with cases. For the page: an option that opens it in a browser, a list of the
scenarios as an answer of `scenario`, a mark that says which state of the spec a page shows (and whether it is still
current), and pictures drawn by the tool itself rather than by Mermaid.
