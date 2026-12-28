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

(* Crawlers named in a group of their own keep the rules however the [*]
   group changes, and each group carries the content signal, since a crawler
   reads only the group that names it. *)
let ai () =
  Alcotest.(check string)
    "robots.txt"
    "User-agent: *\n\
     Content-Signal: search=yes, ai-input=yes, ai-train=no\n\
     Disallow: /drafts/\n\n\
     User-agent: GPTBot\n\
     User-agent: ClaudeBot\n\
     Content-Signal: search=yes, ai-input=yes, ai-train=no\n\
     Disallow: /drafts/\n\n\
     Sitemap: https://example.org/sitemap.xml\n"
    (Ramen.Robots.to_string ~disallow:[ "/drafts/" ]
       ~signal:{ search = true; ai_input = true; ai_train = false }
       ~named:[ "GPTBot"; "ClaudeBot" ] ~sitemap ())

(* The AI crawlers include the ones answering a person's question, which an
   AI search cannot quote a page without. *)
let ai_crawlers () =
  List.iter
    (fun agent ->
      if not (List.mem agent Ramen.Robots.ai_crawlers) then
        Alcotest.failf "%s is not listed" agent)
    [ "OAI-SearchBot"; "ChatGPT-User"; "Claude-SearchBot"; "PerplexityBot" ]

let suite =
  ( "robots",
    [
      Alcotest.test_case "allow all" `Quick allow_all;
      Alcotest.test_case "disallow" `Quick disallow;
      Alcotest.test_case "ai" `Quick ai;
      Alcotest.test_case "ai crawlers" `Quick ai_crawlers;
    ] )
