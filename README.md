# Ramen

Ramen turns an OCaml description of a website into the files that serve it.
You write each page as an OCaml value, built with your own components; Ramen
adds what every site needs around those pages, then writes a directory you
can upload to any static host, or serves the same files with
[Dream](https://aantron.github.io/dream/).

## Who it is for

Ramen is for people who already write OCaml and want their website to be an
OCaml program: pages checked by the type checker, components that are
ordinary functions, content loaded by code they control. It is not a
command-line generator driven by templates and configuration files. If you
do not want to write OCaml, [Hugo](https://gohugo.io) or
[Zola](https://www.getzola.org) will suit you better.

## Why use it

The pages are the part of a site you design. The files around them are
where sites break without anyone noticing: a feed that readers reject
because one title contains `&`, a sitemap with an unescaped URL, a page
without a description, a stylesheet that browsers keep in cache after a
deploy. Ramen produces those files from your page values, in one place, with
tests.

Writers keep what they know: Markdown files with a YAML header (`title`,
`date`, `tags` and so on). Ramen reads the header with its own YAML reader,
with no C library, and a malformed field is an error that names the field
and the line rather than a post that silently loses its date.

### What it does today

- `Ramen.Post` and `Ramen.Frontmatter`: posts from a Markdown file with a
  YAML header, or from an entry of an index file such as a `blogs.yaml`.
  Every field is checked, and `Post.is_published` leaves out drafts and posts
  dated after the day you pass it.
- `Ramen.Yaml`: the part of YAML that front matter and site data files use.
  Every value is a string, so `no` stays the word "no" and `1.10` stays a
  version number. Anything outside that part is an error with a line number.
- `Ramen.Feed`: RSS 2.0 that escapes every field and makes links in post
  bodies absolute, so feed readers show images and links correctly.
- `Ramen.Sitemap` and `Ramen.Robots`: `sitemap.xml` and `robots.txt`.
- `Ramen.Date`: calendar days as writers type them and as feeds need them.
- `Ramen.Tracker`: Plausible, Google Analytics, HubSpot and Common Room,
  loaded after the page so they never hold its load event, with their
  queues ready at once so early events are kept.

### What it will do

[ARCHITECTURE.md](ARCHITECTURE.md) is the design. In short, a site becomes
one value (its address, pages, files and feeds), and Ramen derives from it:

- the `<head>` of every page: title, description, canonical URL, previews
  for social networks and structured data for search engines;
- one stylesheet holding only the Tailwind utilities the pages use,
  generated in OCaml by [tw](https://github.com/samoht/tw), with no Node.js;
- file names that carry a hash of their content (`logo~3f2a1c.svg`), so
  browsers cache them for good and still fetch the new version after a
  deploy;
- a check run by `dune test` that reports pages without a title, internal
  links to pages that do not exist, and classes the stylesheet does not
  know;
- the static directory and the Dream server from the same list of files,
  so what you preview is what you deploy.

## Status

Ramen is being extracted from three sites that each grew a copy of the same
generator: [tarides.com](https://tarides.com),
[parsimoni.co](https://parsimoni.co) and
[gazagnaire.org](https://gazagnaire.org). None of them uses it yet;
parsimoni.co moves first. [docs/survey.md](docs/survey.md) compares what
the three sites do today, and ARCHITECTURE.md gives the order of the work.
Until a site runs on it, expect the interfaces to change.

## Example

```ocaml
let feed posts =
  let item post =
    let link = "https://example.org/blog/" ^ Ramen.Post.slug post ^ "/" in
    Ramen.Feed.item ~title:(Ramen.Post.title post) ~link
      ~date:(Ramen.Post.date post) ~authors:(Ramen.Post.authors post)
      (render_html (Ramen.Post.body post))
  in
  Ramen.Feed.v ~title:"Example" ~link:"https://example.org"
    ~self:"https://example.org/feed.xml" (List.map item posts)
  |> Ramen.Feed.to_rss
```

## Building

Ramen's dependencies are all released on opam:

```shell
opam install . --deps-only --with-test
dune build
dune test
```

## AI Transparency

**This project was developed with significant AI assistance** ([Claude
Code](https://claude.ai/code) by Anthropic). The core architecture
originated from the Tarides.com blog generator, but extensive refactoring,
feature additions, and modernization were performed using AI-assisted
development.

While the tool has been tested and works well in practice, users should
be aware that:

1. **Technical implications**: AI-generated code may have unique patterns
   or subtle issues. We've tested Ramen on real projects, but thorough
   testing is always recommended.

2. **Legal uncertainty**: The copyright status and liability for
   AI-generated code remain legally untested. The original codebase
   provides a foundation, but AI contributions cannot be easily traced to
   specific training data.

3. **Practical use**: Despite these unknowns, Ramen provides useful
   functionality for static site generation and is actively maintained.

**By using this tool, you acknowledge these uncertainties.** As with any
development tool: use version control, review generated sites, and test
thoroughly.

## License

ISC
