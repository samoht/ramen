# Survey: what three sites implement for the same concerns

This survey compares the three OCaml sites that ramen is meant to serve, one
concern at a time, so that the shared library takes only what is common and
names what is not.

| Site | Commit read | Shape |
|------|-------------|-------|
| tarides.com | `d1693196` (origin/main; the local `main` checkout is 17 commits behind and predates the tw migration) | Dream server, data compiled into the binary |
| parsimoni.co | `d3345df` | static generator writing `docs/` for GitHub Pages |
| gazagnaire.org | `d4eb8fd` (master) | static generator writing `site/` and `staging/`, rsync to a Caddy host |

Pointers are `file:line` relative to each repository root. The short names
are **T** (tarides.com), **P** (parsimoni.co) and **G** (gazagnaire.org).

## 0. Lineage, the fact that explains most of the rest

P is a fork of T's skeleton: the same `src/{component,data,gen,layout,pages}`
libraries with the same module names. `src/gen/surgery.ml` is byte-identical,
`src/pages/robots_txt.ml` differs by the domain constant, and
`src/pages/feed.ml`, `src/pages/sitemap.ml`, `src/gen/utils.ml` differ by 4
to 50 lines each. The two copies have since drifted in both directions: P
fixed things T has not (feed links made absolute, `atom:link rel=self`,
sitemap `lastmod`), and T fixed things P has not (CDATA escaping, percent
encoding in the sitemap).

G was written separately: one `lib/` of four modules (`data`, `render`,
`rss`, `site`) plus `og_card`, driven by `bin/build.ml`. It borrows the
search algorithm from T (`lib/search/search.ml:35`, "same as tarides.com").

Ramen itself started as a copy of T's generator (README, "AI Transparency"),
so its `lib/ui/layout.mli`, `lib/core/page.mli`, `lib/views/{feed,sitemap,robots}.ml`
are a fourth copy of the same code, at T's state of mid-2025.

So "duplicated three times" mostly means "written once by T, copied by P,
rewritten by G". Where G and T agree after being written independently, the
concern is essential; where only T and P agree, the agreement may be an
accident of the fork.

## 1. Content model: posts, authors, tags, front matter

| | T | P | G |
|-|---|---|---|
| Where metadata lives | YAML front matter in `data/blog/content/*.md` | YAML front matter in `data/blog/<date>.<slug>.md` | one central `data/blogs.yaml`; the `.md` files carry no front matter |
| Splitting header from body | `src/gen/utils.ml:1` (`---\n` cut) | `src/gen/utils.ml` (same) | n/a |
| YAML library | `yaml` + `ppx_deriving_yaml` (`src/gen/blog.ml:16-30`) | `nox-yaml` codecs from vendored `mono` (`src/gen/blog.ml:77-122`) | `nox-yaml` codecs (`lib/data.ml:136`, `lib/data.ml:208`) |
| Unparseable YAML | re-quoted by `Surgery.rewrite` (`src/gen/blog.ml:259`, `src/gen/surgery.ml:24`) | same (`src/gen/surgery.ml`) | build fails |
| Post record | `Gen.Blog.t`, `src/gen/gen.mli:27-49` | `Gen.Blog.t`, `src/gen/blog.ml:7-22` | `Data.Post.t`, `lib/data.mli:51-72` |
| Slug | `date-slug`, or `date-` + title folded to `[a-z0-9-]` (`src/gen/blog.ml:51-69`) | same (`src/gen/blog.ml:142`) | `date-slug`, slug required (`lib/site.ml:3`) |
| Authors | `author: A, B and C` split on `,` `&` `and` (`src/gen/blog.ml:32-43`), resolved against `data/team` (`:224-230`) | same (`src/gen/blog.ml:124`) | none: single-author site, `Site.author` |
| Tags | comma-separated string, lowercased, sorted (`src/gen/blog.ml:45-49`) | comma-separated, case kept (`src/gen/blog.ml:137`) | YAML list (`data/blogs.yaml`) |
| Description fallback | `synopsis`, itself the first 300 characters of body text (`src/gen/blog.ml:71-88`, `:218-223`) | same | body text cut at 160 characters on a word boundary (`lib/render.ml:722-725`, `lib/site.ml:141`) |
| Drafts | none | `draft: true` (`src/gen/blog.ml:281`), plus `bin/check.ml` refusing future dates | `draft: true` and a stable `hash:` for an unlisted URL (`lib/data.mli:56-66`, `bin/build.ml:386-475`) |
| External posts | `kind: external` + `link:` (`src/gen/blog.ml:209-216`) | same; the whole mechanism of `bin/import.ml` | none |
| Site-specific fields | `seo-title` (`src/gen/gen.mli:36`), case studies, grants, papers, pages | FAQ, partners | `refs`, `repos`, `js`, `discuss`, papers, people |

**Essential**: a post is a title, a date, a slug derived from the date, a
description, tags, an optional cover image, a draft flag and a body in
Markdown; every site also carries fields of its own that the shared code
must let through. External posts (T, P) and unlisted draft URLs (G) are each
real needs of one site.

**Accidental**: two YAML libraries for the same job; `Surgery` guessing at
malformed YAML instead of reporting it; tags as a comma string versus a list;
two description heuristics; T and P resolving authors with the same code at
two places. Where metadata lives (front matter versus one index file) is a
choice each site has made for its writers; both are reasonable, and both
reduce to "a YAML mapping plus a Markdown body".

## 2. Markdown rendering and code highlighting

| | T | P | G |
|-|---|---|---|
| Parser | cmarkit, `strict:false`, `safe:false` (`src/gen/blog.ml:171-178`) | same (`src/gen/blog.ml:230`) | cmarkit, `strict:false`, `safe:false` (`lib/site.ml:98`) |
| Highlighting | hilite at build time, with extra TextMate grammars from `data/syntaxes` (`src/gen/blog.ml:142-169`) | hilite, default grammars (`src/gen/blog.ml:233`) | highlight.js in the browser (`lib/render.ml:33-35`) |
| Post-processing | lambdasoup: image `src` rewritten to digest URLs, internal `href` normalised (`src/gen/blog.ml:92-138`) | same | regex passes: external links get `target=_blank` (`lib/site.mli:54`), people auto-linked (`:91`), GitHub issue titles added (`lib/site.ml:43-97`) |
| Search words | cmarkit folder over text and code spans (`src/gen/blog.ml:180-203`) | same | stripped HTML text (`bin/build.ml:279`) |

**Essential**: cmarkit with raw HTML allowed, and a hook between parsing and
rendering for site-specific rewrites (G's issue titles are a cmarkit mapper).
**Accidental**: highlighting in two different places. Build-time hilite costs
nothing at view time and removes three vendored scripts from G.

## 3. Page and URL model

| | T | P | G |
|-|---|---|---|
| Page type | closed variant, 17 cases (`src/data/page.ml:1-18`) | same type, 8 cases (`src/data/page.ml:1-9`) | none: `bin/build.ml:503-613` calls `generate path page` for each output |
| URL shape | `/blog/<slug>/` (directory) (`src/data/page.ml:36`) | `/blog/<slug>`, written as `blog/<slug>.html` (`src/data/page.ml:15`, `src/deploy/main.ml:17-28`) | `blog/<date>-<slug>.html`, relative links with a `base` prefix (`lib/render.ml:561`, `:884`) |
| List of all pages | `Page.all` (`src/data/page.ml:56`) | `Page.all` (`src/data/page.ml:26`) | implicit in `run` |
| Page to renderer | `Pages.render`/`Pages.file` matches (`src/pages/pages.ml:1-39`) | same (`src/pages/pages.ml:1-21`) | direct calls |
| Blog index pagination | 49 posts a page, `/blog/page/N/`, `/blog/tag/T/`, `/blog/author/A/` (`src/data/blog.ml:12-25`, `:146-156`) | same code (`src/data/blog.ml:17`, `:145`) | one page, client-side tag filter (`lib/render.ml:586`) |

**Essential**: every site has a fixed set of URLs that inbound links and feed
readers already know, and they differ (`/x/`, `/x`, `/x.html`). The shared
code must take each page's path as given and never compute it. A list of all
pages, as a value, is what T and P already have and what G's `run` builds
implicitly.

**Accidental**: the closed `Page.t` variant plus the two parallel `match`es in
`pages.ml` are the indirection a list of `(path, page)` values makes
unnecessary; P's rewriting of every absolute link into a relative one at
deploy time (`src/deploy/main.ml:6-65`) and G's `base` parameter both exist so
that pages open from `file://`, which a local server does as well.

## 4. Layout, head and SEO metadata

| | T | P | G |
|-|---|---|---|
| Head builder | `Layout.render` (`src/layout/layout.ml:103-207`) | same, fewer trackers (`src/layout/layout.ml:69-139`) | `head_el` (`lib/render.ml:51-101`) |
| `<title>` | `"%s \| Tarides"` (`:178`) | `"%s \| %s"` with the site name (`:137`) | `"Thomas Gazagnaire :: %s"` (`:87`) |
| description | optional (`:137-141`) | optional | always, with a default (`:51`) |
| OpenGraph | record `og` (`:7-13`), image = site logo or post cover (`src/pages/blog_post.ml:310-316`) | same | optional args (`:51-66`), image = generated card |
| twitter:card | `summary` + `twitter:site` (`:126-131`) | `summary` | `summary` or `summary_large_image` (`:1199`) |
| canonical, prev/next | yes (`:104-125`) | yes | no |
| Feed alternates | RSS (`:171-177`) | RSS | RSS and JSON Feed (`:69-86`) |
| JSON-LD | Organization on every page, BlogPosting on posts, own JSON writer with `</script>` escaping (`src/layout/structured_data.ml:1-139`) | none | none |
| robots meta | via middleware for preview hosts (`src/bin/middleware.ml:43`) | none | `noindex` on drafts (`:58`) |
| Analytics | Plausible, HubSpot, CommonRoom, GA, Reo inline (`:54-101`) | Plausible (`:56-58`) | Plausible, external `site.js` for a strict CSP (`:91-100`) |
| Livereload | `Livereload.script` in head (`:154`) | same (`:115`) | none |

**Essential**: title, description, canonical URL, OpenGraph, twitter card and
feed alternates, all derived from the page plus site-wide constants. JSON-LD
is needed by any site that wants rich results; only T has done the work, and
its writer is the right one to share. **Accidental**: three hand-written heads
that disagree on which tags to emit, the canonical link missing from G, the
head being rebuilt per site. Trackers, fonts and the title format are
site data.

## 5. Feeds

All three write RSS 2.0 with `Fmt` templates; ramen's own
`lib/views/feed.ml` was a fourth copy.

| | T `src/pages/feed.ml` | P `src/pages/feed.ml` | G `lib/rss.ml` |
|-|---|---|---|
| Escaping | CDATA with `]]>` split (`:1-3`, fixed in #1189) | CDATA, `]]>` not handled (`:15`) | CDATA, `]]>` not handled (`:107`) |
| Relative links in bodies | left relative | root-relative made absolute (`:5-10`) | root-relative and bare relative made absolute, scripts, iframes, `style` and `on*` stripped (`:32-101`) |
| `guid` | `https://tarides.com/blog/<slug>.html`, `isPermaLink=false`, kept so readers do not see every post as new (`:5-6`, `:11`) | the link, `isPermaLink=true` | the link, `isPermaLink=false` |
| `atom:link rel=self` | no | yes (`:24`) | yes (`:130`) |
| Dates | `Ptime` RFC 822 with weekday, at `00:00:00 GMT` (`src/data/blog.ml:132-139`) | same | weekday by Zeller's congruence by hand (`:3-30`) |
| `lastBuildDate` | newest item | newest item | newest item |
| Item limit | none (`FIXME: cutoff?`, `:18`) | none (FIXME, `:22`) | none |
| Empty feed | `List.hd` raises (`:17`) | same (`:21`) | handled (`:118-119`) |
| JSON Feed | no | no | yes, through the `jsonfeed` package (`bin/build.ml:70-91`) |
| Tests | parses as XML, CDATA (`test/feed.ml:9-30`) | none | valid XML, RFC 822, relative URLs, empty feed (`test/test_rss.ml:68-73`), W3C validator (`bin/check_feed.sh`) |

**Essential**: one RSS writer whose channel and items are data, item ids that
can differ from links (T must keep its legacy guids), absolute links in
bodies, RFC 822 dates. **Accidental**: every difference in the table except
the guid. Each site fixed a different subset of the same bugs.

## 6. Sitemap and robots.txt

| | T | P | G |
|-|---|---|---|
| sitemap.xml | `src/pages/sitemap.ml:1-49` | `src/pages/sitemap.ml:1-44` | none |
| Pages listed | `Page.all` minus feed, sitemap, robots (`:38-46`) | same (`:33-41`) | n/a |
| `loc` escaping | segments percent-encoded (`:8-19`), no XML escaping | neither | n/a |
| `lastmod` | no | newest post of the page (`:1-12`) | n/a |
| `changefreq`, `priority` | `daily`, `0.7` on every URL (`:27-28`) | no | n/a |
| Namespaces | five, four unused (`:34`) | same five (`:29`) | n/a |
| robots.txt | `Allow: /`, `Sitemap:`, `Host:` (`src/pages/robots_txt.ml:3-10`) | identical (`src/pages/robots_txt.ml:1-8`) | none |
| Test | every `loc` is a valid URL (`test/seo.ml:129`) | none | n/a |

**Essential**: a sitemap of the indexable pages with absolute, encoded URLs,
and a robots.txt that points at it. G lacks both. **Accidental**: everything
else; `Host:` is a non-standard Yandex extension and `changefreq`/`priority`
are values Google documents that it ignores.

## 7. OG card images

Only G generates them: `lib/og_card.ml` draws a 1200x630 card with Vg in one
of ten styles, `bin/build.ml:34-57` writes the SVG, injects an avatar and
shells out to `rsvg-convert`. T and P use the post's cover image or the logo
(`src/pages/blog_post.ml:310-316`, `src/layout/layout.ml:21-32`).

**Essential** for G, absent elsewhere. A post without a cover image is common
on G and rare on T. This stays in G until a second site wants it; the shared
head only needs "an image URL per page".

## 8. Search

| | T | P | G |
|-|---|---|---|
| What runs | js_of_ocaml over the whole `data` library (`src/search/dune`, `src/search/search.ml:6-20`) | none | js_of_ocaml over the rendered index, reading `data-search` attributes (`lib/search/search.ml`, `lib/render.ml:620-630`) |
| Matching | each query word a case-folded regexp, all must match title, tags, authors, words (`src/search/search.ml:22-40`) | n/a | same algorithm (`lib/search/search.ml:35`) |
| Size | 4.7 MB, 1.5 MB gzipped (T's TODO.md, item 4) | n/a | small: no data compiled in |
| Papers | n/a | n/a | separate dictionary generated by `bin/gen_dict.ml` |

**Essential**: client-side filtering of the blog index by words. **Accidental**:
T compiling all post bodies into the script. G's design (search text in the
page, a small script that filters) is the one to share.

## 9. Stylesheet generation with tw

| | T | P | G |
|-|---|---|---|
| Class source | global `Hashtbl` filled as pages render (`src/layout/layout.ml:47-52`, `:205`) | same registry (`Layout.styles`) | page values collected in a list (`bin/build.ml:511`, `:558`) |
| Raw HTML classes | not scanned | not scanned | regex scan of post bodies (`bin/build.ml:370-382`) |
| Theme | `Tw.Scheme.with_overrides` for two fonts (`src/css/main.ml:3-13`) | three fonts (`src/deploy/main.ml:69-80`) | default |
| Generation | `Tw.to_css ~theme ~base:true ~forms:true`, optimise, minify (`src/css/main.ml:15-22`) | same (`src/deploy/main.ml:84-95`) | `Tw.to_css ~base:true`, optimise, minify (`bin/build.ml:560-564`) |
| Extra CSS | `extra.css` appended (`src/css/main.ml:16`, `@font-face`) | `data/css/` copied | `<style>` inline in head (`lib/render.ml:38-49`) |
| Delivery | compiled into the server as `Stylesheet.css` (`src/css/dune`) | file `css/main.css`, no digest | file `css/site.css?v=<md5>` substituted into the HTML afterwards (`bin/build.ml:568-605`) |
| Unknown class check | test (`test/tailwind.ml:35`) | none | none |

**Essential**: one stylesheet for the whole site, from every page's
utilities including those in raw Markdown HTML, with a site theme and extra
CSS. **Accidental**: the global registry (pages must be rendered for their
side effect before the CSS can be computed, `src/pages/pages.ml:43-58`),
the string substitution in G, the missing digest in P.

## 10. Static assets and digest URLs

| | T | P | G |
|-|---|---|---|
| Scheme | `name~<base64url sha>.ext` (`src/gen/file.ml:54-62`), served `immutable` (`src/bin/static.ml:26-30`) | plain `/name.ext` (`src/gen/file.ml:10-12`) | `?v=<md5 prefix>` for CSS and JS only (`bin/build.ml:366`, `:584-600`) |
| Inventory | generated `File_gen` module listing every data file (`src/data/dune`, rule `file_gen.ml`) | same mechanism, no digests | `copy_images` plus hand-listed vendor files (`lib/site.mli:103`, `site/vendor`) |
| Responsive images | `magick` rules generated into `data/dune`, `srcset` (`src/gen/file.ml:15-52`) | none | `sips` resize to 1200 px (`Makefile`, `lib/site.mli:99`) |
| Directory list | four copies (T's TODO.md, item 3) | `src/gen/file.ml:18` (marked TODO) | implicit |

**Essential**: a content digest in the URL so that assets can be cached
forever. T's filename scheme is the one that works on any static host and
lets a server decide `immutable` from the path alone. **Accidental**: three
schemes; the inventory being OCaml code generated at build time.

## 11. Serving versus static output

| | T | P | G |
|-|---|---|---|
| Output | Dream server (`src/bin/router.ml:67-86`), pages rendered at startup; a separate `src/extract` writes every page to a directory for diffs | `src/deploy/main.ml` writes `docs/`; root `dune` promotes it and `rsync`s data dirs | `bin/build.ml` writes `site/` (and `staging/` with drafts), `rsync` to the server |
| Data | compiled into the binary by `src/gen/main.exe` (`src/data/dune`) | same | read at build time |
| Server-only features | compression, `HEAD`, trailing-slash normalisation, redirects of old URLs, `noindex` on preview hosts (`src/bin/middleware.ml`), livereload | n/a | Caddy serves the files, sets security headers and the CSP, and maps misses to `404.html` (`deploy/Caddyfile:3-31`) |

**Essential**: T is deployed as a server image and P and G as directories;
both outputs are needed, from the same page list. Only T redirects old URLs
(`src/bin/middleware.ml:54-75`). **Accidental**: T's `extract` and P's `deploy` are the same
program written twice (`src/extract/main.ml:17-37`, `src/deploy/main.ml:97-113`);
compiling content into OCaml modules exists for the server and for the search
script, and neither needs it once search ships a small index.

## 12. Link and HTML checks, tests

| | T | P | G |
|-|---|---|---|
| Rendered HTML | one `h1`, title length, description present, `href`s resolve, `alt` on images, JSON-LD parses (`test/seo.ml:25-129`) | none | unit tests of render helpers (`test/test_render.ml:156-164`) |
| Content | tags and attributes in post bodies, internal links, titles (`test/blog.ml`) | publish safety: no future date, no draft mirrored (`bin/check.ml`) | YAML loads (`test/test_data.ml`) |
| Assets | every served file exists, no source file served (`test/files.ml:107-125`) | none | none |
| External links | none | none | `bin/check_links.ml` (842 lines): fetches each link, compares page title with link text, DOI and arXiv metadata, GitHub issue titles |
| Feed | parses (`test/feed.ml`) | none | `test/test_rss.ml`, W3C validator (`bin/check_feed.sh`) |
| CSS | no unknown class (`test/tailwind.ml:35`) | none | none |

**Essential**: checks over the rendered site (every page has a title and a
description, every internal link resolves, the feed and sitemap parse, no
unknown class). These need only the page list and apply to all three sites.
G's external link checker is a writer's tool tied to its references file.
**Accidental**: the checks exist in one site each.

## 13. Search-engine audit of T

An Ahrefs site audit of T (crawl of 2026-12-07) is the first outside measure
of what the shared head, sitemap and checks must get right. Its findings, the
cause in T, and the fix (all in tarides/tarides.com#1257 unless noted):

| Finding | Cause in T | Fix |
|-|-|-|
| Article page without Article schema (8 pages) | JSON-LD only on blog posts (`src/layout/structured_data.ml`, §4) | an Article node on case studies and research projects; the JSON-LD is a typed model with jsont codecs instead of an untyped tree |
| Article page without machine-readable dates (8) | no publication date in case-study data: `date` is when the work happened | a `published` field, a `<time>` element, `datePublished`; a research project gives its span as `temporalCoverage` |
| `dateModified` missing (9 posts) | no update date in the post model (§1) | an optional `updated` field, shown when set and emitted as `dateModified` (the publication date until it is set, since tarides/tarides.com#1306), rejected if not after `date`; set by hand on the five flagged posts whose body changed. Deriving it from git was measured and rejected: 187 of 228 posts would be dated by site-wide sweeps, and the other flagged posts changed only around the body |
| no `lastmod` in the sitemap (§6) | not derived | a post's `updated` or `date`, a case study's `published`, a listing's newest publication date; `changefreq`, `priority` and the unused namespaces dropped |
| Page with one internal inlink (7) | case studies and projects linked only from their index; page 2 of an archive only from page 1 | sibling lists on each, and research projects linked to and from their announcement posts; pagination accepted |
| Internal link to a redirect (1) | a post linked `/newsletter/`, a redirect of T's own (`src/bin/middleware.ml`) | link the target |
| robots.txt unreachable (2 hosts) | posts linked `data.tarides.com` and `sandmark.tarides.com`, both gone | links repointed or removed |
| Redirect chain (1) | `http://www` → `https://www` → apex: Caddy's automatic HTTPS redirect runs before the www block | Caddy configuration, outside the site; fixed |
| Changed pages not submitted to IndexNow (45) | no submission | a manifest of page digests built with the image and served by each deployment; the new server submits the pages whose digest differs from the live manifest fetched at build time |
| Image over 1 MB (11) | animated GIFs of 1.1 to 16.7 MB in two posts: T resizes JPEG and PNG to WebP but serves a GIF as it is | MP4 videos of 0.2 to 1 MB at 1360 px; the server answers byte ranges, without which Safari plays no video |
| Google shows another title (5) | the snapshot predates T's title change of 2026-12-02 on three; on two Google only drops the " \| Tarides" suffix | none: wait for the recrawl |

Each fix has a test in T's `test/seo.ml` that failed on the defect: every
internal link names a page, every indexable page has two inbound links,
dated pages carry `<time datetime>`, articles carry an Article node, no GIF
exceeds 1 MB, and every `related-posts` slug names a post.

**Essential**: every row but the redirect chain and the titles follows from data the site already
holds and applies to any of the three sites: dates on articles, an update
date on posts, `lastmod`, structured data per page kind, links that resolve
without a redirect, more than one way into each page, and telling engines
what changed. **Accidental**: that each is fixed in T alone; P has `lastmod`
already (§6), G has none of them.

## Summary

Duplicated in all three, with each copy having different bugs:

- RSS feed writing and RFC 822 dates.
- The head: title, description, OpenGraph, twitter card, feed alternates.
- Collecting tw utilities from all pages into one minified stylesheet.
- Markdown to HTML with cmarkit and raw HTML allowed.
- Writing every page of a list to a directory (T's `extract`, P's `deploy`,
  G's `run`).
- Cache-busting asset URLs, three ways.

Duplicated in T and P only, because P is a fork: front matter parsing and
the post record, `Surgery`, sitemap, robots.txt, the `Page.t` variant and its
URL function, pagination by tag and author, code generation of content into
OCaml modules. Of these, front matter, the post record, the sitemap and
robots.txt are needed by G as well (G has a post record and no sitemap).

Only looks similar:

- Post metadata: in front matter (T, P) versus one index file (G). Both are
  "a YAML mapping plus a Markdown body"; the loader differs, the model does
  not.
- URL shapes: three different ones, all fixed by existing inbound links.
- Search: same matching, opposite delivery (all data compiled in versus text
  in the page).
- Code highlighting: server-side (T, P) versus browser (G).

Needed by one site only, stays there for now: JSON Feed and OG cards (G),
unlisted draft URLs (G), external post import and publish-safety check (P),
responsive images, HubSpot forms, case studies and grants (T), the external
link checker (G).
