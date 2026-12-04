# Ramen

Ramen is the OCaml library shared by [tarides.com](https://tarides.com),
[parsimoni.co](https://parsimoni.co) and
[gazagnaire.org](https://gazagnaire.org). A site describes its posts and
pages as OCaml values; ramen derives what follows from them.

The library is being extracted from the three sites. What exists today:

- `Ramen.Date`: calendar days, as front matter writes them and as RFC 822
  feeds need them.
- `Ramen.Frontmatter`: the YAML header of a Markdown file, or an entry of an
  index file, with typed accessors that report malformed fields.
- `Ramen.Post`: the fields every site's posts share, read from front matter.
- `Ramen.Feed`: RSS 2.0, escaped, with absolute links in item content.
- `Ramen.Sitemap` and `Ramen.Robots`.

[ARCHITECTURE.md](ARCHITECTURE.md) is the design the rest of the extraction
follows, and [docs/survey.md](docs/survey.md) the comparison of the three
sites it rests on.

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
