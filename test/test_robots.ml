let sitemap = "https://example.org/sitemap.xml"

let allow_all () =
  Alcotest.(check string)
    "robots.txt"
    "User-agent: *\nAllow: /\n\nSitemap: https://example.org/sitemap.xml\n"
    (Ramen.Robots.to_string ~sitemap ())

let disallow () =
  Alcotest.(check string)
    "robots.txt"
    "User-agent: *\n\
     Disallow: /drafts/\n\
     Disallow: /tmp/\n\n\
     Sitemap: https://example.org/sitemap.xml\n"
    (Ramen.Robots.to_string ~disallow:[ "/drafts/"; "/tmp/" ] ~sitemap ())

let suite =
  ( "robots",
    [
      Alcotest.test_case "allow all" `Quick allow_all;
      Alcotest.test_case "disallow" `Quick disallow;
    ] )
