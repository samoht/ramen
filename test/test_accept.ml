let browser =
  "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8"

let check name expected headers =
  Alcotest.(check bool) name expected (Ramen.Accept.prefers_markdown headers)

let prefers () =
  check "a browser" false [ browser ];
  check "markdown only" true [ "text/markdown" ];
  check "any type" false [ "*/*" ];
  check "no header" false [];
  check "html first" false [ "text/markdown;q=0.9, text/html" ];
  check "markdown first" true [ "text/html;q=0.5, text/markdown" ];
  check "as good as html" true [ "text/markdown, text/html" ];
  check "refused" false [ "text/markdown;q=0" ];
  check "over two headers" true [ "text/html;q=0.1"; "text/markdown" ]

let quality () =
  let q = Ramen.Accept.quality in
  Alcotest.(check int) "not named" 0 (q [ browser ] "text/markdown");
  Alcotest.(check int) "no q" 1000 (q [ browser ] "text/html");
  Alcotest.(check int) "q" 900 (q [ browser ] "application/xml");
  Alcotest.(check int) "case" 500 (q [ "Text/Markdown; q=0.5" ] "text/markdown");
  Alcotest.(check int)
    "best of two" 700
    (q [ "text/html;q=0.2, text/html;q=0.7" ] "text/html")

let suite =
  ( "accept",
    [
      Alcotest.test_case "prefers markdown" `Quick prefers;
      Alcotest.test_case "quality" `Quick quality;
    ] )
