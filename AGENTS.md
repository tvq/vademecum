# For agents

This repository is `vademecum`: a small Ruby vocabulary for describing what a software system is at business level,
and a tool that loads such a spec, checks it, answers questions about it, draws it and prints it as data
for other programs.

## If you were sent here to describe or build another project

You do not need to change anything in this repository. Read, in this order:

1. [`docs/words.md`](docs/words.md): the vocabulary. It is binding.
2. [`docs/extracting.md`](docs/extracting.md) to derive a spec from an existing codebase,
   [`docs/starting.md`](docs/starting.md) to start a new system spec first, with the person, or
   [`docs/building.md`](docs/building.md) to build or change software from a spec.
3. [`examples/`](examples/) to see what a spec looks like.

The tool is `bin/vademecum`. It needs no gems beyond what comes with Ruby and finds its own Ruby: the Ruby 4.0 that mise
has installed, or else `ruby` on the path, 3.4 or newer. Exit code 69 means vademecum cannot run here, and the message
says why (no Ruby 3.4 or newer, a `ruby` on the path that does not start, no Prism, its own files not found, memory that
has run out); it is neither a mistake in the spec nor a fault to work around in the spec (see the
[README](README.md#install)). Inside a project `DIR` can be left out: the tool reads `vademecum/` in the current
directory (`vademecum check`). In `covered`, in `cases` and `page` with one argument, and in `draw map` or `sketch map`
with one argument after `map`, the last argument is `DIR` only when written as a path (`./vademecum`); otherwise it is
a name. Run it without arguments for help.

A plugin you install with `claude plugin install` from inside the running session is not loaded in it: it loads once
the person types `/reload-plugins` or starts a new session, which you cannot do for them. Ask them for one of the two
and wait; until then neither the skill nor `vademecum` on the path is there.

When vademecum itself seems at fault, say so and offer to report it on `tvq/vademecum`, as the skill says in
[A problem with vademecum itself](skills/vademecum/SKILL.md#a-problem-with-vademecum-itself): only with the person's
yes to the exact text, and with nothing from their project in it.

## If you are changing vademecum itself

- **The vocabulary is the owner's.** Do not add, rename or redefine a word, an option or a unit on your own. Propose
  it and wait.
- **A spec file is plain Ruby made of bare words.** The loader has no `method_missing`, evaluates no strings and
  defines no methods at run time; a test checks this, in `bin/` and `hooks/` too, so neither the launcher nor the
  hook uses the shell's `eval`. Every word is an ordinary method that records one statement. Before any file runs,
  every file is parsed with Prism, and only words may stand at its top level.
- **The launcher and the program.** `bin/vademecum` is POSIX `sh` and the only file in `bin/`: every file there
  becomes a command on the user's path. It uses shell builtins (`readlink` only to follow a link), installs nothing,
  tells mise not to install, and leaves out the Ruby settings of the project around it. It starts Ruby without
  RubyGems; the program loads RubyGems only where Prism does not load without it (Ruby 4.1, where Prism is a gem that
  comes with Ruby). The program is `lib/vademecum/cli.rb`. Ruby parses a whole file before it runs any of it, so the
  whole of that file is written in syntax that old Rubies parse, and a test checks it; the command line itself is
  `lib/vademecum/command_line.rb`. Requiring `vademecum` runs nothing.
- **The session-start hook.** `hooks/hooks.json` and the script next to it are the plugin's hook: when a session
  starts in a project that has `vademecum/`, it prints the answer of `vademecum status`, calling the tool by the
  plugin's own path; elsewhere it prints nothing. It always exits with 0, also when the spec does not load, so it
  never fails a session. A test runs it in a scratch project, without Claude Code or the real mise.
- **Errors name the file and the line**, the file by its path below the directory of the spec, as every answer does.
  They say what is wrong and, where a name is near, which one was meant. A spec that does not load exits with 1;
  a name the spec does not know exits with 2 and tells the reader not to guess;
  vademecum that cannot run here exits with 69, says why, and is never worded as a mistake in the spec; so does
  memory that has run out, with the file and the line where a formula or a block of the spec was running; an answer that
  cannot be written to the output (a full disk, a closed output) exits with 74 and one line that says why, while a pipe
  closed by its reader (`| head -1`) ends the tool without a word.
  A check that reads one statement to judge another says nothing when the one it reads is itself refused, and
  whatever is written, loading never ends with a backtrace. A signal (Ctrl-C) is no mistake in the spec: it passes
  every `rescue` and ends the tool as it ends any program, by the signal itself, wherever it comes.
- **A text of a spec cannot act on the terminal.** `Vademecum.legible` is the one place that says how such a text is
  shown, in answers, drawings, sketches and the page; an error shows the characters it takes out as Ruby writes them
  (`Vademecum.harmless`), and `data` keeps every value as written.
- **The page is the only file the tool writes.** Every other command prints its answer and writes nothing. `page`
  writes one HTML file outside the project (the user's cache directory, else a directory of the user's own in the
  temporary one) and exits with 73 when no directory takes it; the page, when opened, loads one script from a CDN. The
  version and the hash of that script stand in `Book::MERMAID` (`lib/vademecum/page.rb`) and change only together,
  after the checklist in [`docs/visualizing.md`](docs/visualizing.md#a-new-version-of-mermaid).
- **The spec as data.** `data` and the answers in prose are made from the same facts, never from a second computation.
  Every value is mapped by hand in `lib/vademecum/data.rb`. A key is not removed and does not change its meaning unless
  `Records::FORMAT` is raised, and [`docs/data.md`](docs/data.md) names every key; a test checks that it does.
- **The version.** A change meant to reach installed plugins raises `Vademecum::VERSION` (`lib/vademecum.rb`) and
  the `version` in `.claude-plugin/plugin.json` together; a test keeps them equal. Claude Code moves an installed
  plugin on only when that version changes, however many commits there are. The tag `vX.Y.Z` is put on `main` after
  the merge.
- **Style:** current Ruby (`it`, endless methods, `Data.define`, pattern matching), immutable values, lines of about
  120 characters, no dependencies beyond the standard library.
- **Tests:** `for test in test/*_test.rb; do ruby "$test" || break; done`. Every deliberate mistake in
  `test/negative_controls_test.rb` must stop loading at the right line; every kind of gap in `test/gaps_test.rb`
  must be found, closed by a statement and shown next to a question. `test/cli_test.rb` runs the launcher with stub
  `mise` and `ruby` on an otherwise empty path and never calls the real mise. `test/docs_test.rb` loads the spec code
  the guides and the README show: the whole specs in `docs/starting.md`, the feature in `docs/building.md` on top of
  the second, and the spec in `README.md` on its own, on which every answer and drawing the README prints is replayed
  and which must hold every statement its transcript shows. `test/covered_test.rb` builds the answer of `covered`
  from values handed in, walks trees it writes in a temporary directory, reads the markers on invented test files of
  many technologies with what is taken wrongly and what is missed pinned, runs the command end to end, and pins what
  `covered NAME…` prints. `test/draw_test.rb` checks every line of every drawing against what `draw` writes, on both
  examples and on specs whose names and sentences try to add lines, links, markup, math, icons, directives and
  directions to them. It also holds that what a drawn step shows and leaves out is what its story says follows, word
  for word, that the rows its texts are cut into lose no word, that the settings at the top of a scenario and of
  a journey are `draw`'s own and the same in all of the kind, that an outside service is drawn only where a step calls
  it, and that the document lists what is left out.
  `test/sketch_test.rb` holds the same words for the sketches.
  `test/page_test.rb` reads the pages of both examples, the README's spec and specs of hostile names as text, with
  a small parser of its own: every drawing as `draw` prints it next to its sketch, every text the answer it was made
  from, nothing of a spec able to add a tag to the page's HTML, a story open only where a note of its drawing leaves
  effects out, and the one script under its policy; it fetches nothing. It also loads the library with Ruby's warnings
  on, so that no file of the Book replaces a method of another. `test/cli_test.rb` hands the program a cache and
  a temporary directory of its own, so no test writes a page into the user's. `test/positions_test.rb` holds the file,
  the first and the last line of every form of statement. `test/data_test.rb` holds what each record of `data` says,
  against the examples, the answers in prose and small specs of its own: no statement is lost, no value reaches the
  document as Ruby's own text for it but an infinite number, under the tag `ruby`, where a range stands as a spec
  writes it, and `docs/data.md` names the keys of every record. `test/answers_test.rb` holds the answers in prose on
  small specs, and `docs/words.md` where a row of it was written for what they say.
- **The drawn documents of the examples** (`examples/*/DIAGRAMS.md`) are generated. After changing a spec or the
  drawings, write them again: `bin/vademecum draw examples/campfire > examples/campfire/DIAGRAMS.md`, and the same for
  the other examples.
