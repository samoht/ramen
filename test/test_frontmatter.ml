module F = Ramen.Frontmatter

let ok = function Ok v -> v | Error (`Msg e) -> Alcotest.fail e

let is_error msg = function
  | Ok _ -> Alcotest.failf "%s: no error" msg
  | Error (`Msg _) -> ()

let split () =
  let m, body = ok (F.of_string "---\ntitle: A\n---\nBody\n---\nmore\n") in
  Alcotest.(check (list string)) "keys" [ "title" ] (F.keys m);
  Alcotest.(check string) "body" "Body\n---\nmore\n" body

let no_header () =
  let m, body = ok (F.of_string "# Title\n\n---\n") in
  Alcotest.(check (list string)) "no keys" [] (F.keys m);
  Alcotest.(check string) "body" "# Title\n\n---\n" body;
  let m, body = ok (F.of_string "") in
  Alcotest.(check (list string)) "empty: no keys" [] (F.keys m);
  Alcotest.(check string) "empty: body" "" body

let delimiters () =
  let m, body = ok (F.of_string "--- \r\ntitle: A\r\n---\r\nBody") in
  Alcotest.(check (option string)) "CRLF" (Some "A") (ok (F.string "title" m));
  Alcotest.(check string) "body" "Body" body;
  let m, body = ok (F.of_string "---\n---\n") in
  Alcotest.(check (list string)) "empty header" [] (F.keys m);
  Alcotest.(check string) "empty body" "" body;
  let _, body = ok (F.of_string "---\ntitle: A\n---") in
  Alcotest.(check string) "no newline after the header" "" body

let errors () =
  is_error "unclosed" (F.of_string "---\ntitle: A\n");
  is_error "only a delimiter" (F.of_string "---");
  is_error "invalid YAML" (F.of_string "---\ntitle: [a\n---\n");
  is_error "not a mapping" (F.of_string "---\n- a\n- b\n---\n");
  is_error "a string as metadata" (F.of_yaml (`String "1"))

let fields () =
  let m, _ =
    ok
      (F.of_string
         "---\n\
          title: \"Colons: quoted\"\n\
          date: 2024-01-30\n\
          tags: news, partnership,\n\
          list: [a, \" b \", \"\"]\n\
          draft: true\n\
          year: 2024\n\
          nothing:\n\
          ---\n")
  in
  Alcotest.(check (option string))
    "string" (Some "Colons: quoted")
    (ok (F.string "title" m));
  Alcotest.(check (option string)) "missing" None (ok (F.string "absent" m));
  Alcotest.(check (option string)) "null" None (ok (F.string "nothing" m));
  Alcotest.(check (option string))
    "unquoted date" (Some "2024-01-30")
    (Option.map Ramen.Date.to_string (ok (F.date "date" m)));
  Alcotest.(check (list string))
    "comma-separated" [ "news"; "partnership" ]
    (ok (F.strings "tags" m));
  Alcotest.(check (list string)) "list" [ "a"; "b" ] (ok (F.strings "list" m));
  Alcotest.(check (list string)) "missing list" [] (ok (F.strings "absent" m));
  Alcotest.(check (option bool)) "bool" (Some true) (ok (F.bool "draft" m));
  Alcotest.(check (option string))
    "a number is a string" (Some "2024")
    (ok (F.string "year" m));
  is_error "string as a bool" (F.bool "title" m);
  is_error "malformed date" (F.date "title" m);
  is_error "list as a string" (F.string "list" m);
  is_error "list as a bool" (F.bool "list" m)

let error_names_field () =
  let m, _ = ok (F.of_string "---\nyear: [2024]\n---\n") in
  match F.string "year" m with
  | Ok _ -> Alcotest.fail "no error"
  | Error (`Msg e) ->
      Alcotest.(check bool)
        (Printf.sprintf "%S names the field" e)
        true
        (String.length e >= 5 && String.sub e 0 5 = "year:")

(* gazagnaire.org keeps metadata as entries of a YAML list. *)
let of_yaml () =
  let entry =
    `O
      [
        ("title", `String "Chaos engineering as a library");
        ("date", `String "2026-11-23");
        ("tags", `A [ `String "ocaml" ]);
      ]
  in
  let m = ok (F.of_yaml entry) in
  Alcotest.(check (list string)) "keys" [ "title"; "date"; "tags" ] (F.keys m);
  Alcotest.(check bool) "to_yaml" true (F.to_yaml m = entry);
  Alcotest.(check (list string)) "null" [] (F.keys (ok (F.of_yaml `Null)))

let suite =
  ( "frontmatter",
    [
      Alcotest.test_case "split" `Quick split;
      Alcotest.test_case "no header" `Quick no_header;
      Alcotest.test_case "delimiters" `Quick delimiters;
      Alcotest.test_case "errors" `Quick errors;
      Alcotest.test_case "fields" `Quick fields;
      Alcotest.test_case "error names the field" `Quick error_names_field;
      Alcotest.test_case "of_yaml" `Quick of_yaml;
    ] )
