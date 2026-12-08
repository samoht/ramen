# Guide for AI assistants

Ramen is the library shared by tarides.com, parsimoni.co and gazagnaire.org.
Read [ARCHITECTURE.md](ARCHITECTURE.md) and [docs/survey.md](docs/survey.md)
before changing the design: a change that contradicts them needs a new fact
from one of the three sites, named with the survey section it reopens.

## Layout

- `lib/`: the `ramen` library. Pure: no file, network or clock access.
- `test/`: one alcotest suite per module, run by `test/test.ml`.

## Commands

```bash
dune build
dune test
dune fmt
```

## Rules

- Plain values and functions; no functors, no global state.
- One way to do each thing: a second site's need extends the existing
  module, it does not add a variant of it.
- Errors in content (front matter, dates) are `result`s whose message names
  the field. Programmer errors (a path without a leading `/`) raise
  `Invalid_argument`.
- Nothing reads the clock; a function that depends on "today" takes it as an
  argument.
- Paths and feed ids are given by the site and written as given: published
  URLs are frozen.
