let date s =
  match Ramen.Date.of_string s with
  | Ok d -> d
  | Error (`Msg e) -> Alcotest.fail e

let is_error s =
  match Ramen.Date.of_string s with
  | Ok d -> Alcotest.failf "%S parsed as %a" s Ramen.Date.pp d
  | Error _ -> ()

let roundtrip () =
  List.iter
    (fun s -> Alcotest.(check string) s s (Ramen.Date.to_string (date s)))
    [ "2026-12-02"; "2024-02-29"; "0001-01-01"; "9999-12-31" ]

let rejects () =
  List.iter is_error
    [
      "";
      "2026-12-2";
      "2026/12/02";
      "2026-13-01";
      "2025-02-29";
      "2026-12-02T00:00:00Z";
      " 2026-12-02";
      "2026-1a-02";
    ]

(* Weekdays checked against date(1). *)
let rfc822 () =
  List.iter
    (fun (s, expected) ->
      Alcotest.(check string) s expected (Ramen.Date.to_rfc822 (date s)))
    [
      ("2026-12-02", "Wed, 02 Dec 2026 00:00:00 GMT");
      ("2024-02-29", "Thu, 29 Feb 2024 00:00:00 GMT");
      ("2000-01-01", "Sat, 01 Jan 2000 00:00:00 GMT");
    ]

let order () =
  let sorted =
    List.sort Ramen.Date.compare
      (List.map date [ "2026-01-02"; "2025-12-31"; "2026-01-01" ])
  in
  Alcotest.(check (list string))
    "chronological"
    [ "2025-12-31"; "2026-01-01"; "2026-01-02" ]
    (List.map Ramen.Date.to_string sorted);
  Alcotest.(check bool)
    "equal" true
    (Ramen.Date.equal (date "2026-01-01") (date "2026-01-01"))

let suite =
  ( "date",
    [
      Alcotest.test_case "roundtrip" `Quick roundtrip;
      Alcotest.test_case "rejects" `Quick rejects;
      Alcotest.test_case "rfc822" `Quick rfc822;
      Alcotest.test_case "order" `Quick order;
    ] )
