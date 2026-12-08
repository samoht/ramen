module Y = Ramen.Yaml

let value = Alcotest.testable Y.pp Y.equal

let parses name s expected =
  match Y.of_string s with
  | Ok v -> Alcotest.check value name expected v
  | Error (`Msg e) -> Alcotest.failf "%s: %s" name e

let fails name s =
  match Y.of_string s with
  | Ok v -> Alcotest.failf "%s: parsed as %a" name Y.pp v
  | Error (`Msg _) -> ()

let s x = `String x

let mappings () =
  parses "empty" "" `Null;
  parses "only comments" "# a\n\n  # b\n" `Null;
  parses "flat" "a: 1\nb: two words\n"
    (`O [ ("a", s "1"); ("b", s "two words") ]);
  parses "nested" "a:\n  b:\n    c: x\n  d: y\ne: z\n"
    (`O [ ("a", `O [ ("b", `O [ ("c", s "x") ]); ("d", s "y") ]); ("e", s "z") ]);
  parses "empty value" "a:\nb: x\n" (`O [ ("a", `Null); ("b", s "x") ]);
  parses "key with spaces and dashes" "image-alt: x\nseo title: y\n"
    (`O [ ("image-alt", s "x"); ("seo title", s "y") ]);
  parses "CRLF" "a: x\r\nb: y\r\n" (`O [ ("a", s "x"); ("b", s "y") ]);
  parses "url value" "link: https://example.org/a#b\n"
    (`O [ ("link", s "https://example.org/a#b") ])

let sequences () =
  parses "indented list" "tags:\n  - a\n  - b\n"
    (`O [ ("tags", `A [ s "a"; s "b" ]) ]);
  parses "list at the key's column" "tags:\n- a\n- b\nnext: c\n"
    (`O [ ("tags", `A [ s "a"; s "b" ]); ("next", s "c") ]);
  parses "list of mappings" "- name: A\n  title: T\n- name: B\n"
    (`A [ `O [ ("name", s "A"); ("title", s "T") ]; `O [ ("name", s "B") ] ]);
  parses "nested list" "- - a\n  - b\n- c\n" (`A [ `A [ s "a"; s "b" ]; s "c" ]);
  parses "empty item" "-\n- a\n" (`A [ `Null; s "a" ]);
  parses "item on the next line" "-\n  a: b\n" (`A [ `O [ ("a", s "b") ] ])

let flow () =
  parses "flow list" "tags: [unikernels, ocaml, space]\n"
    (`O [ ("tags", `A [ s "unikernels"; s "ocaml"; s "space" ]) ]);
  parses "quoted items" "l: [a, \" b \", 'c,d', \"\"]\n"
    (`O [ ("l", `A [ s "a"; s " b "; s "c,d"; s "" ]) ]);
  parses "empty and trailing comma" "a: []\nb: [x,]\n"
    (`O [ ("a", `A []); ("b", `A [ s "x" ]) ]);
  parses "over two lines" "l: [a,\n  b]\n" (`O [ ("l", `A [ s "a"; s "b" ]) ]);
  parses "flow mapping" "- {kind: pdf, url: \"pub/a.pdf\", note:}\n"
    (`A [ `O [ ("kind", s "pdf"); ("url", s "pub/a.pdf"); ("note", `Null) ] ]);
  parses "url in a flow mapping" "m: {url: https://a.org/b}\n"
    (`O [ ("m", `O [ ("url", s "https://a.org/b") ]) ])

let plain () =
  parses "comment after a value" "image: a.jpg # the index image\n"
    (`O [ ("image", s "a.jpg") ]);
  parses "hash inside a word" "lang: C#\n" (`O [ ("lang", s "C#") ]);
  parses "folded over lines" "d: one\n  two\n\n  three\nnext: x\n"
    (`O [ ("d", s "one two\nthree"); ("next", s "x") ]);
  parses "starting on the next line" "d:\n  one\n  two\n"
    (`O [ ("d", s "one two") ]);
  parses "list item over lines" "- one\n  two\n" (`A [ s "one two" ])

let quoted () =
  parses "double" "t: \"Colons: quoted # not a comment\"\n"
    (`O [ ("t", s "Colons: quoted # not a comment") ]);
  parses "escapes" "t: \"a \\\"b\\\" \\\\ \\n \\u00e9 \\x41\"\n"
    (`O [ ("t", s "a \"b\" \\ \n \xc3\xa9 A") ]);
  parses "single" "t: 'it''s: fine'\n" (`O [ ("t", s "it's: fine") ]);
  parses "folded double" "t: \"one\n  two  \n\n  three\"\n"
    (`O [ ("t", s "one two\nthree") ]);
  parses "folded single" "t: 'one\n   two'\n" (`O [ ("t", s "one two") ]);
  parses "escaped line break" "t: \"one\\\n  two\"\n" (`O [ ("t", s "onetwo") ]);
  parses "comment after" "t: \"x\" # c\n" (`O [ ("t", s "x") ]);
  parses "continued at the key's column" "t: \"one\ntwo\"\nn: x\n"
    (`O [ ("t", s "one two"); ("n", s "x") ])

let block_scalars () =
  parses "literal" "s: |\n  one\n    two\n\n  three\nnext: x\n"
    (`O [ ("s", s "one\n  two\n\nthree\n"); ("next", s "x") ]);
  parses "literal strip" "s: |-\n  one\n  two\n" (`O [ ("s", s "one\ntwo") ]);
  parses "literal keep" "s: |+\n  one\n\n\nn: x\n"
    (`O [ ("s", s "one\n\n\n"); ("n", s "x") ]);
  parses "folded" "s: >\n  one\n  two\n\n  three\n"
    (`O [ ("s", s "one two\nthree\n") ]);
  parses "folded strip" "s: >-\n  one\n  two\n" (`O [ ("s", s "one two") ]);
  parses "folded keeps more-indented lines" "s: >\n  a\n    b\n  c\n"
    (`O [ ("s", s "a\n  b\nc\n") ]);
  parses "empty" "s: |\nn: x\n" (`O [ ("s", s ""); ("n", s "x") ]);
  parses "comment lines are content" "s: |\n  # not a comment\n"
    (`O [ ("s", s "# not a comment\n") ])

let errors () =
  fails "anchor" "a: &x 1\n";
  fails "alias" "a: *x\n";
  fails "tag" "a: !!str 1\n";
  fails "nested flow" "a: [[b]]\n";
  fails "list in a flow mapping" "a: {b: [c]}\n";
  fails "duplicate key in a flow mapping" "a: {b: 1, b: 2}\n";
  fails "quoted continued left of its key" "a:\n  b: \"c\nd\"\n";
  fails "complex key" "? a\n";
  fails "two documents" "a: 1\n---\nb: 2\n";
  fails "duplicate key" "a: 1\na: 2\n";
  fails "tab indentation" "a:\n\tb: c\n";
  fails "colon in a plain value" "a: b: c\n";
  fails "unclosed quote" "a: \"b\nc: d\n";
  fails "unclosed list" "a: [b\n";
  fails "unexpected indentation" "a: b\n  c: d\n";
  fails "text after a quote" "a: \"b\" c\n";
  fails "indentation indicator" "a: |2\n  b\n";
  fails "list on the key's line" "a: - b\n"

let line_numbers () =
  match Y.of_string ~line:10 "a: 1\nb: &x 2\n" with
  | Ok _ -> Alcotest.fail "no error"
  | Error (`Msg e) ->
      Alcotest.(check bool)
        (Printf.sprintf "%S names line 11" e)
        true
        (String.length e >= 8 && String.sub e 0 8 = "line 11:")

let suite =
  ( "yaml",
    [
      Alcotest.test_case "mappings" `Quick mappings;
      Alcotest.test_case "sequences" `Quick sequences;
      Alcotest.test_case "flow lists" `Quick flow;
      Alcotest.test_case "plain scalars" `Quick plain;
      Alcotest.test_case "quoted scalars" `Quick quoted;
      Alcotest.test_case "block scalars" `Quick block_scalars;
      Alcotest.test_case "errors" `Quick errors;
      Alcotest.test_case "line numbers" `Quick line_numbers;
    ] )
