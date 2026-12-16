# For agents

This repository is `vademecum`: a small Ruby vocabulary for describing what a software system is at business level,
and a tool that loads such a spec, checks it, answers questions about it and draws it.

## If you were sent here to describe or build another project

You do not need to change anything in this repository. Read, in this order:

1. [`docs/words.md`](docs/words.md): the vocabulary. It is binding.
2. [`docs/extracting.md`](docs/extracting.md) to derive a spec from an existing codebase, or
   [`docs/building.md`](docs/building.md) to build or change software from a spec.
3. [`examples/`](examples/) to see what a spec looks like.

The tool is `bin/vademecum` (Ruby 3.4 or newer, no gems). Run it without arguments for help.

## If you are changing vademecum itself

- **The vocabulary is the owner's.** Do not add, rename or redefine a word, an option or a unit on your own. Propose
  it and wait.
- **A spec file is plain Ruby made of bare words.** The loader has no `method_missing`, evaluates no strings and
  defines no methods at run time; a test checks this. Every word is an ordinary method that records one statement.
- **Errors name the file and the line**, say what is wrong and, where a name is near, which one was meant. A spec
  that does not load exits with 1; a name the spec does not know exits with 2 and tells the reader not to guess.
- **Style:** current Ruby (`it`, endless methods, `Data.define`, pattern matching), immutable values, lines of about
  120 characters, no dependencies beyond the standard library.
- **Tests:** `for test in test/*_test.rb; do ruby "$test" || break; done`. Every deliberate mistake in
  `test/negative_controls_test.rb` must stop loading at the right line; every kind of gap in `test/gaps_test.rb`
  must be found, closed by a statement and shown next to a question.
- **The drawn documents of the examples** (`examples/*/DIAGRAMS.md`) are generated. After changing a spec or the
  drawings, write them again: `bin/vademecum draw examples/campfire > examples/campfire/DIAGRAMS.md`, and the same for
  the other examples.
