(* The first position of [affix] in [s]. *)
let find affix s =
  let n = String.length affix and m = String.length s in
  let rec go i =
    if i + n > m then None
    else if String.sub s i n = affix then Some i
    else go (i + 1)
  in
  go 0

let contains affix s = Option.is_some (find affix s)

let index affix s =
  match find affix s with
  | Some i -> i
  | None -> Alcotest.failf "%S not in the script" affix

let all =
  Ramen.Tracker.
    [
      plausible ~domain:"example.org" ();
      hubspot "42";
      common_room "abc";
      google_analytics "G-1";
    ]

(* Each script is fetched after the load event, in the order given, and every
   queue is ready before it. *)
let test_order () =
  let s = Ramen.Tracker.script all in
  let srcs =
    [
      "'https://plausible.io/js/script.outbound-links.tagged-events.js'";
      "'https://js-eu1.hs-scripts.com/42.js'";
      "'https://cdn.cr-relay.com/v1/site/abc/signals.js'";
      "'https://www.googletagmanager.com/gtag/js?id=G-1'";
    ]
  in
  let listener = index "addEventListener('load'" s in
  let positions = List.map (fun src -> index ("load(" ^ src) s) srcs in
  List.iter
    (fun p -> if p < listener then Alcotest.fail "loaded before the page")
    positions;
  Alcotest.(check (list int)) "order" (List.sort compare positions) positions;
  List.iter
    (fun q -> if index q s > listener then Alcotest.failf "%s: late queue" q)
    [ "window.plausible ="; "function gtag()"; "window.signals =" ]

let test_attributes () =
  let s = Ramen.Tracker.script all in
  Alcotest.(check bool)
    "plausible domain" true
    (contains "{ 'data-domain': 'example.org' }" s);
  Alcotest.(check bool)
    "hubspot id" true
    (contains "{ 'id': 'hs-script-loader' }" s);
  Alcotest.(check bool) "ga config" true (contains "gtag('config', 'G-1');" s)

(* A value cannot end the string it is in or the script element. *)
let test_escape () =
  let s =
    Ramen.Tracker.script [ Ramen.Tracker.google_analytics "a'</script>\\" ]
  in
  Alcotest.(check bool) "no quote" false (contains "a'<" s);
  Alcotest.(check bool) "no close" false (contains "</" s);
  Alcotest.(check bool)
    "escaped" true
    (contains {|gtag('config', 'a\'\x3c/script>\\');|} s)

let test_none () =
  let s = Ramen.Tracker.script [] in
  Alcotest.(check bool) "no load" false (contains "    load(" s)

let suite =
  ( "tracker",
    [
      Alcotest.test_case "order" `Quick test_order;
      Alcotest.test_case "attributes" `Quick test_attributes;
      Alcotest.test_case "escape" `Quick test_escape;
      Alcotest.test_case "none" `Quick test_none;
    ] )
