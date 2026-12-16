open Ramen.Llms_txt

let page =
  entry ~title:"About" ~description:"Who we are."
    "https://example.org/about/index.md"

let post = entry ~title:"Hello" "https://example.org/blog/hello/index.md"

let shape () =
  Alcotest.(check string)
    "llms.txt"
    "# Example\n\n\
     > A site.\n\n\
     Each page has a Markdown version.\n\n\
     ## Pages\n\n\
     - [About](https://example.org/about/index.md): Who we are.\n\n\
     ## Optional\n\n\
     - [Hello](https://example.org/blog/hello/index.md)\n"
    (to_string ~summary:"A site."
       ~details:[ "Each page has a Markdown version." ]
       ~title:"Example"
       [ section "Pages" [ page ]; optional [ post ] ])

let empty_section () =
  Alcotest.(check string)
    "no empty heading"
    "# Example\n\n\
     ## Pages\n\n\
     - [Hello](https://example.org/blog/hello/index.md)\n"
    (to_string ~title:"Example"
       [ section "Empty" []; section "Pages" [ post ] ])

let escaping () =
  let e =
    entry ~title:"Arrays [and] *lists*" ~description:"Two\nlines."
      "https://example.org/a/"
  in
  Alcotest.(check string)
    "escaped"
    "# Example\n\n\
     ## Pages\n\n\
     - [Arrays \\[and\\] \\*lists\\*](https://example.org/a/): Two lines.\n"
    (to_string ~title:"Example" [ section "Pages" [ e ] ])

let suite =
  ( "llms_txt",
    [
      Alcotest.test_case "shape" `Quick shape;
      Alcotest.test_case "empty section" `Quick empty_section;
      Alcotest.test_case "escaping" `Quick escaping;
    ] )
