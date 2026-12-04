(lang dune 3.16)
(name ramen)
(generate_opam_files true)

(source
 (github samoht/ramen))

(authors "Thomas Gazagnaire")

(maintainers "Thomas Gazagnaire")

(license ISC)

(package
 (name ramen)
 (synopsis "Describe a website as OCaml values and render it")
 (description
  "Ramen is the library behind tarides.com, parsimoni.co and gazagnaire.org: a site describes its posts and pages as values, and ramen writes the feed, the sitemap and robots.txt from them.")
 (depends
  (ocaml
   (>= 4.14))
  ptime
  markup
  (alcotest :with-test)
  (yaml :with-test)
  (fmt :with-test)
  (markup :with-test)))
