let ok = function Ok v -> v | Error (`Msg e) -> Alcotest.fail e

let date s =
  match Ramen.Date.of_string s with
  | Ok d -> d
  | Error (`Msg e) -> Alcotest.fail e

let error_on msg ~field s =
  match Ramen.Post.of_string s with
  | Ok _ -> Alcotest.failf "%s: no error" msg
  | Error (`Msg e) ->
      let n = String.length field in
      if not (String.length e > n && String.sub e 0 n = field) then
        Alcotest.failf "%s: %S does not name %s" msg e field

(* The header of tarides.com's 2024-03-20 post. *)
let tarides =
  {|---
author: Isabella Salenius, Thomas Leonard, and Anil Madhavapeddy
title: "Eio 1.0 Release: Introducing a new Effects-Based I/O Library for OCaml"
seo-title: 'Eio 1.0: An Effects-Based I/O Library for OCaml'
date: 2024-03-20
image: eio-port.jpg
image-alt: Containers, cranes, ships, ocean, and industrial area.
tags: multicore, eio, ocaml
description: Eio 1.0 delivers OCaml 5's first effect-based direct-style I/O stack,
  enhancing parallelism with io_uring and boosting safety through formal verification.
---
We are excited to announce Eio 1.0.
|}

(* The header of a parsimoni.co post mirrored from LinkedIn. *)
let parsimoni =
  {|---
author: Miklos Tomka
title: "Software-defined satellites (SDS) for New Space - What are they, and why should you care?"
date: "2024-02-16"
kind: external
link: https://www.linkedin.com/pulse/software-defined-satellites-sds-new-space-what-why-should-tomka-y0ghe
synopsis: |
  The satellite industry faces explosive growth.
description: |
  Discover how software-defined satellites are solving New Space's challenges.
tags: news, spaceos
---
Body.
|}

let tarides_post () =
  let p = ok (Ramen.Post.of_string tarides) in
  Alcotest.(check string)
    "slug"
    "2024-03-20-eio-1-0-release-introducing-a-new-effects-based-i-o-library-for-ocaml"
    (Ramen.Post.slug p);
  Alcotest.(check (list string))
    "authors"
    [ "Isabella Salenius"; "Thomas Leonard"; "Anil Madhavapeddy" ]
    (Ramen.Post.authors p);
  Alcotest.(check (list string))
    "tags"
    [ "multicore"; "eio"; "ocaml" ]
    (Ramen.Post.tags p);
  Alcotest.(check (option string))
    "image" (Some "eio-port.jpg") (Ramen.Post.image p);
  Alcotest.(check (option string))
    "image-alt" (Some "Containers, cranes, ships, ocean, and industrial area.")
    (Ramen.Post.image_alt p);
  Alcotest.(check (option string))
    "description"
    (Some
       "Eio 1.0 delivers OCaml 5's first effect-based direct-style I/O stack, \
        enhancing parallelism with io_uring and boosting safety through formal \
        verification.")
    (Ramen.Post.description p);
  Alcotest.(check (option string))
    "site field" (Some "Eio 1.0: An Effects-Based I/O Library for OCaml")
    (ok (Ramen.Frontmatter.string "seo-title" (Ramen.Post.meta p)));
  Alcotest.(check string)
    "body" "We are excited to announce Eio 1.0.\n" (Ramen.Post.body p);
  Alcotest.(check bool) "not a draft" false (Ramen.Post.draft p);
  Alcotest.(check (option string)) "no link" None (Ramen.Post.link p)

let parsimoni_post () =
  let p = ok (Ramen.Post.of_string parsimoni) in
  Alcotest.(check string)
    "slug"
    "2024-02-16-software-defined-satellites-sds-for-new-space-what-are-they-and-why-should-you-care"
    (Ramen.Post.slug p);
  Alcotest.(check (list string))
    "authors" [ "Miklos Tomka" ] (Ramen.Post.authors p);
  Alcotest.(check (option string))
    "link"
    (Some
       "https://www.linkedin.com/pulse/software-defined-satellites-sds-new-space-what-why-should-tomka-y0ghe")
    (Ramen.Post.link p);
  Alcotest.(check (option string))
    "block scalar" (Some "The satellite industry faces explosive growth.\n")
    (ok (Ramen.Frontmatter.string "synopsis" (Ramen.Post.meta p)))

(* gazagnaire.org: metadata from blogs.yaml, body from its own file. *)
let gazagnaire_post () =
  let entry =
    `O
      [
        ("title", `String "Chaos engineering as a library");
        ("date", `String "2026-11-23");
        ("slug", `String "eio-fs-net");
        ("tags", `A [ `String "ocaml" ]);
        ("repos", `A [ `String "samoht/ocaml-eio-chaos" ]);
        ("draft", `String "true");
      ]
  in
  let m = ok (Ramen.Frontmatter.of_yaml entry) in
  let p =
    ok (Ramen.Post.of_frontmatter ~body:"Testing what a program does." m)
  in
  Alcotest.(check string) "slug" "2026-11-23-eio-fs-net" (Ramen.Post.slug p);
  Alcotest.(check (list string)) "no authors" [] (Ramen.Post.authors p);
  Alcotest.(check bool) "draft" true (Ramen.Post.draft p);
  Alcotest.(check (list string))
    "site field"
    [ "samoht/ocaml-eio-chaos" ]
    (ok (Ramen.Frontmatter.strings "repos" (Ramen.Post.meta p)))

let authors () =
  let authors s =
    Ramen.Post.authors
      (ok
         (Ramen.Post.of_string
            ("---\ntitle: t\ndate: 2026-01-01\nauthor: " ^ s ^ "\n---\n")))
  in
  Alcotest.(check (list string)) "and" [ "A B"; "C D" ] (authors "A B and C D");
  Alcotest.(check (list string))
    "ampersand" [ "A"; "B"; "C" ] (authors "A & B, C");
  Alcotest.(check (list string))
    "list" [ "A, Jr."; "B" ]
    (authors "[\"A, Jr.\", B]")

let tags () =
  let p =
    Ramen.Post.v
      ~tags:[ "OCaml"; "Space"; "ocaml" ]
      ~title:"t" ~date:(date "2026-01-01") ""
  in
  Alcotest.(check (list string))
    "lowercased, deduplicated" [ "ocaml"; "space" ] (Ramen.Post.tags p)

let slugs () =
  let slug ?slug title =
    Ramen.Post.slug (Ramen.Post.v ?slug ~title ~date:(date "2026-12-02") "")
  in
  Alcotest.(check string)
    "given" "2026-12-02-cormack-unikernels"
    (slug ~slug:"cormack-unikernels" "Unikernels in 2026");
  Alcotest.(check string)
    "punctuation" "2026-12-02-it-s-camels-all-the-way-down"
    (slug "It's camels all the way down!");
  Alcotest.(check string)
    "no ASCII letter" "2026-12-02" (slug "\xc3\xa9\xc3\xa9")

let errors () =
  error_on "missing title" ~field:"title" "---\ndate: 2026-01-01\n---\n";
  error_on "missing date" ~field:"date" "---\ntitle: t\n---\n";
  error_on "malformed date" ~field:"date"
    "---\ntitle: t\ndate: 01/02/2026\n---\n";
  error_on "draft not a bool" ~field:"draft"
    "---\ntitle: t\ndate: 2026-01-01\ndraft: maybe\n---\n";
  error_on "no metadata" ~field:"title" "Just a body.\n";
  error_on "updated on date" ~field:"updated"
    "---\ntitle: t\ndate: 2026-01-01\nupdated: 2026-01-01\n---\n";
  error_on "updated before date" ~field:"updated"
    "---\ntitle: t\ndate: 2026-01-02\nupdated: 2026-01-01\n---\n"

let updated () =
  let p =
    ok
      (Ramen.Post.of_string
         "---\ntitle: t\ndate: 2026-12-02\nupdated: 2026-12-08\n---\n")
  in
  let day = Alcotest.testable Ramen.Date.pp Ramen.Date.equal in
  Alcotest.(check (option day))
    "updated"
    (Some (date "2026-12-08"))
    (Ramen.Post.updated p);
  Alcotest.(check day) "lastmod" (date "2026-12-08") (Ramen.Post.lastmod p);
  let q = Ramen.Post.v ~title:"t" ~date:(date "2026-12-02") "" in
  Alcotest.(check (option day)) "never updated" None (Ramen.Post.updated q);
  Alcotest.(check day)
    "lastmod is date" (date "2026-12-02") (Ramen.Post.lastmod q);
  Alcotest.check_raises "v rejects updated on date"
    (Invalid_argument "Post.v: updated 2026-12-02 is not after date 2026-12-02")
    (fun () ->
      ignore
        (Ramen.Post.v ~updated:(date "2026-12-02") ~title:"t"
           ~date:(date "2026-12-02") ""))

let published () =
  let today = date "2026-12-04" in
  let post ?draft day = Ramen.Post.v ?draft ~title:day ~date:(date day) "" in
  Alcotest.(check bool)
    "past" true
    (Ramen.Post.is_published ~today (post "2026-12-02"));
  Alcotest.(check bool)
    "today" true
    (Ramen.Post.is_published ~today (post "2026-12-04"));
  Alcotest.(check bool)
    "future" false
    (Ramen.Post.is_published ~today (post "2026-12-07"));
  Alcotest.(check bool)
    "draft" false
    (Ramen.Post.is_published ~today (post ~draft:true "2026-12-02"))

let order () =
  let post ~slug day = Ramen.Post.v ~slug ~title:"t" ~date:(date day) "" in
  let sorted =
    List.sort Ramen.Post.compare
      [
        post ~slug:"b" "2026-01-01";
        post ~slug:"c" "2026-02-01";
        post ~slug:"a" "2026-01-01";
      ]
  in
  Alcotest.(check (list string))
    "newest first, then slug"
    [ "2026-02-01-c"; "2026-01-01-a"; "2026-01-01-b" ]
    (List.map Ramen.Post.slug sorted)

let suite =
  ( "post",
    [
      Alcotest.test_case "tarides.com header" `Quick tarides_post;
      Alcotest.test_case "parsimoni.co header" `Quick parsimoni_post;
      Alcotest.test_case "gazagnaire.org entry" `Quick gazagnaire_post;
      Alcotest.test_case "authors" `Quick authors;
      Alcotest.test_case "tags" `Quick tags;
      Alcotest.test_case "slugs" `Quick slugs;
      Alcotest.test_case "errors" `Quick errors;
      Alcotest.test_case "updated" `Quick updated;
      Alcotest.test_case "published" `Quick published;
      Alcotest.test_case "order" `Quick order;
    ] )
