let date s =
  match Ramen.Date.of_string s with
  | Ok d -> d
  | Error (`Msg e) -> Alcotest.fail e

let locs ?(base = "https://example.org") entries =
  let xml = Ramen.Sitemap.to_string ~base entries in
  Xml_check.well_formed xml;
  Xml_check.texts ~element:"loc" xml

(* tarides.com has a tag with a space, "functional programming": its URL went
   out unescaped and search engines dropped it. *)
let encoding () =
  Alcotest.(check (list string))
    "locs"
    [
      "https://example.org/";
      "https://example.org/blog/tag/functional%20programming/";
      "https://example.org/a%26b/%C3%A9t%C3%A9/";
      "https://example.org/100%25";
      "https://example.org/x.html";
    ]
    (locs
       (List.map Ramen.Sitemap.entry
          [
            "/";
            "/blog/tag/functional programming/";
            "/a&b/\xc3\xa9t\xc3\xa9/";
            "/100%";
            "/x.html";
          ]))

let base () =
  Alcotest.(check (list string))
    "trailing slashes"
    [ "https://example.org/a/" ]
    (locs ~base:"https://example.org//" [ Ramen.Sitemap.entry "/a/" ])

let lastmod () =
  let xml =
    Ramen.Sitemap.to_string ~base:"https://example.org"
      [
        Ramen.Sitemap.entry ~lastmod:(date "2026-12-02") "/blog/";
        Ramen.Sitemap.entry "/about/";
      ]
  in
  Xml_check.well_formed xml;
  Alcotest.(check (list string))
    "lastmod" [ "2026-12-02" ]
    (Xml_check.texts ~element:"lastmod" xml)

let relative_path () =
  match Ramen.Sitemap.entry "blog/" with
  | _ -> Alcotest.fail "a path without '/' was accepted"
  | exception Invalid_argument _ -> ()

let empty () = Alcotest.(check (list string)) "no url" [] (locs [])

let suite =
  ( "sitemap",
    [
      Alcotest.test_case "encoding" `Quick encoding;
      Alcotest.test_case "base" `Quick base;
      Alcotest.test_case "lastmod" `Quick lastmod;
      Alcotest.test_case "relative path" `Quick relative_path;
      Alcotest.test_case "empty" `Quick empty;
    ] )
