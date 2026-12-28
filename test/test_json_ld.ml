let date s =
  match Ramen.Date.of_string s with
  | Ok d -> d
  | Error (`Msg e) -> Alcotest.fail e

let graph nodes =
  let s = Ramen.Json_ld.to_string nodes in
  match Jsont_bytesrw.decode_string Jsont.json s with
  | Ok (Jsont.Object (mems, _) as j) -> (
      match List.find_opt (fun ((k, _), _) -> k = "@graph") mems with
      | Some (_, Jsont.Array (nodes, _)) -> (s, j, nodes)
      | _ -> Alcotest.fail "no @graph")
  | Ok _ -> Alcotest.fail "not an object"
  | Error e -> Alcotest.fail e

let rec find path (j : Jsont.json) =
  match (path, j) with
  | [], j -> Some j
  | k :: rest, Object (mems, _) -> (
      match List.find_opt (fun ((n, _), _) -> n = k) mems with
      | Some (_, v) -> find rest v
      | None -> None)
  | _ -> None

let str path j =
  match find path j with Some (String (s, _)) -> Some s | _ -> None

let strs path j =
  match find path j with
  | Some (Array (l, _)) ->
      List.filter_map (function Jsont.String (s, _) -> Some s | _ -> None) l
  | _ -> []

let site = "https://example.org"
let me = site ^ "/#person"

let posting ?author_url p =
  Ramen.Json_ld.blog_posting ?author_url ~url:(site ^ "/blog/x.html")
    ~publisher:me ~image:(site ^ "/x.png") p

(* gazagnaire.org: a personal site, so the publisher is a person, and its posts
   have no author field. *)
let personal () =
  let p =
    Ramen.Post.v ~tags:[ "ocaml" ] ~description:"d" ~updated:(date "2026-12-08")
      ~title:"Unikernels in 2026" ~date:(date "2026-12-02") ""
  in
  let _, j, nodes =
    graph
      [ Ramen.Json_ld.person ~id:me ~name:"Me" ~url:(site ^ "/") (); posting p ]
  in
  Alcotest.(check (option string))
    "context" (Some "https://schema.org") (str [ "@context" ] j);
  match nodes with
  | [ person; post ] ->
      Alcotest.(check (option string))
        "person" (Some "Person") (str [ "@type" ] person);
      Alcotest.(check (list string)) "no sameAs" [] (strs [ "sameAs" ] person);
      Alcotest.(check (option string))
        "type" (Some "BlogPosting") (str [ "@type" ] post);
      Alcotest.(check (option string))
        "published" (Some "2026-12-02")
        (str [ "datePublished" ] post);
      Alcotest.(check (option string))
        "modified" (Some "2026-12-08")
        (str [ "dateModified" ] post);
      Alcotest.(check (option string))
        "publisher" (Some me)
        (str [ "publisher"; "@id" ] post);
      Alcotest.(check (option string))
        "credited to the publisher" (Some me)
        (match find [ "author" ] post with
        | Some (Array ([ a ], _)) -> str [ "@id" ] a
        | _ -> None);
      Alcotest.(check (list string))
        "keywords" [ "ocaml" ] (strs [ "keywords" ] post)
  | _ -> Alcotest.fail "two nodes expected"

(* tarides.com: named authors, each resolved to a team page. *)
let authors () =
  let p =
    Ramen.Post.v ~authors:[ "A"; "B" ] ~title:"t" ~date:(date "2026-01-01") ""
  in
  let author_url = function "A" -> Some (site ^ "/a/") | _ -> None in
  let _, _, nodes = graph [ posting ~author_url p ] in
  match nodes with
  | [ post ] -> (
      (* A post never updated was last modified when it was published. *)
      Alcotest.(check (option string))
        "never updated" (Some "2026-01-01")
        (str [ "dateModified" ] post);
      Alcotest.(check (option string))
        "no description" None
        (str [ "description" ] post);
      match find [ "author" ] post with
      | Some (Array ([ a; b ], _)) ->
          Alcotest.(check (option string)) "a" (Some "A") (str [ "name" ] a);
          Alcotest.(check (option string))
            "a url"
            (Some (site ^ "/a/"))
            (str [ "url" ] a);
          Alcotest.(check (option string)) "b url" None (str [ "url" ] b)
      | _ -> Alcotest.fail "two authors expected")
  | _ -> Alcotest.fail "one node expected"

let headline () =
  let title = String.concat " " (List.init 30 (fun _ -> "word")) in
  let p = Ramen.Post.v ~title ~date:(date "2026-01-01") "" in
  let _, _, nodes = graph [ posting p ] in
  match nodes with
  | [ post ] ->
      let h = Option.value ~default:"" (str [ "headline" ] post) in
      Alcotest.(check bool) "at most 110" true (String.length h <= 110);
      Alcotest.(check bool)
        "on a word" true
        (String.length h > 0 && h.[String.length h - 1] <> ' ')
  | _ -> Alcotest.fail "one node expected"

let article () =
  let _, _, nodes =
    graph
      [
        Ramen.Json_ld.article
          ~temporal_coverage:(date "2024-01-01", None)
          ~url:(site ^ "/r/") ~publisher:me ~headline:"h" ~description:"d"
          ~image:(site ^ "/r.png") ();
      ]
  in
  match nodes with
  | [ a ] ->
      Alcotest.(check (option string))
        "type" (Some "Article") (str [ "@type" ] a);
      Alcotest.(check (option string))
        "open span" (Some "2024-01-01/..")
        (str [ "temporalCoverage" ] a);
      Alcotest.(check (option string))
        "no date" None
        (str [ "datePublished" ] a)
  | _ -> Alcotest.fail "one node expected"

(* Each step is a ListItem at its position from 1, home page first. *)
let breadcrumbs () =
  let _, _, nodes =
    graph
      [
        Ramen.Json_ld.breadcrumb_list
          [ ("Home", site ^ "/"); ("Blog", site ^ "/blog/") ];
      ]
  in
  match nodes with
  | [ l ] -> (
      Alcotest.(check (option string))
        "type" (Some "BreadcrumbList") (str [ "@type" ] l);
      match find [ "itemListElement" ] l with
      | Some (Array ([ a; b ], _)) ->
          let int path j =
            match find path j with
            | Some (Number (n, _)) -> Some (int_of_float n)
            | _ -> None
          in
          Alcotest.(check (option int)) "first" (Some 1) (int [ "position" ] a);
          Alcotest.(check (option int)) "second" (Some 2) (int [ "position" ] b);
          Alcotest.(check (option string))
            "name" (Some "Blog") (str [ "name" ] b);
          Alcotest.(check (option string))
            "item"
            (Some (site ^ "/blog/"))
            (str [ "item" ] b)
      | _ -> Alcotest.fail "two steps expected")
  | _ -> Alcotest.fail "one node expected"

(* A service names who provides it and offers no price; a course says how long
   it takes and what it costs. *)
let offers () =
  let org = site ^ "/#organization" in
  let _, _, nodes =
    graph
      [
        Ramen.Json_ld.service
          ~id:(site ^ "/services/#support")
          ~name:"Support" ~provider:org "Help with your systems.";
        Ramen.Json_ld.course ~days:3 ~price:("2400", "EUR")
          ~id:(site ^ "/training/#intro")
          ~name:"Intro" ~provider:org "Three days of OCaml.";
      ]
  in
  match nodes with
  | [ s; c ] ->
      Alcotest.(check (option string))
        "service" (Some "Service") (str [ "@type" ] s);
      Alcotest.(check (option string))
        "provider" (Some org)
        (str [ "provider"; "@id" ] s);
      Alcotest.(check (option string))
        "url"
        (Some (site ^ "/services/#support"))
        (str [ "url" ] s);
      Alcotest.(check bool) "no offer" true (find [ "offers" ] s = None);
      Alcotest.(check (option string))
        "course" (Some "Course") (str [ "@type" ] c);
      Alcotest.(check (option string))
        "days" (Some "P3D") (str [ "timeRequired" ] c);
      Alcotest.(check (option string))
        "price" (Some "2400")
        (str [ "offers"; "price" ] c);
      Alcotest.(check (option string))
        "currency" (Some "EUR")
        (str [ "offers"; "priceCurrency" ] c);
      Alcotest.(check (option string))
        "description" (Some "Three days of OCaml.") (str [ "description" ] c)
  | _ -> Alcotest.fail "two nodes expected"

(* A title containing "</script>" must not end the element. *)
let script_safe () =
  let p = Ramen.Post.v ~title:"a </script> & b" ~date:(date "2026-01-01") "" in
  let s, _, nodes = graph [ posting p ] in
  let contains sub =
    let n = String.length sub in
    let rec go i =
      i + n <= String.length s && (String.sub s i n = sub || go (i + 1))
    in
    go 0
  in
  Alcotest.(check bool) "no <" false (contains "<");
  Alcotest.(check bool) "no &" false (contains "&");
  match nodes with
  | [ post ] ->
      Alcotest.(check (option string))
        "same text" (Some "a </script> & b") (str [ "headline" ] post)
  | _ -> Alcotest.fail "one node expected"

let suite =
  ( "json_ld",
    [
      Alcotest.test_case "personal site" `Quick personal;
      Alcotest.test_case "authors" `Quick authors;
      Alcotest.test_case "headline" `Quick headline;
      Alcotest.test_case "article" `Quick article;
      Alcotest.test_case "script safe" `Quick script_safe;
      Alcotest.test_case "breadcrumbs" `Quick breadcrumbs;
      Alcotest.test_case "offers" `Quick offers;
    ] )
