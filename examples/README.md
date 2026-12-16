# Examples

| Directory | What it is |
|---|---|
| [`accounting`](accounting/accounting.rb) | An invented example in one file, 70 lines: invoices between a business owner and an accountant. Start here. |
| [`campfire`](campfire/main.rb) | A full-size example: a whole team chat product in 10 files and 322 statements. Start with `main.rb`. |

Each directory has a `DIAGRAMS.md` drawn from the spec with `vademecum draw`.

```
bin/vademecum check examples/campfire
bin/vademecum about room examples/campfire
bin/vademecum who create_room examples/campfire
bin/vademecum may bot examples/campfire
bin/vademecum scenario ask_bot examples/campfire
bin/vademecum gaps examples/campfire
```

## Where the Campfire example comes from

It was derived by reading the source code of [Campfire](https://github.com/basecamp/once-campfire), the team chat
that 37signals publishes under the MIT licence (revision `8a58768`). No code is copied: the example describes
behaviour in sentences.

It is **unofficial and unconfirmed**. Nobody at 37signals wrote, reviewed or endorsed it, and the name is used only
to say which product the example describes. It may be wrong in places. It was written to try out the vocabulary on
something real, and it shows what such a first pass looks like before an owner has read it: 37 gaps, listed by
`vademecum gaps`, and 22 open questions, written as `question` lines in the areas they concern and in `questions.rb`.
