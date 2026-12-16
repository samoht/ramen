module I = Ramen.Indexnow

let date s =
  match Ramen.Date.of_string s with
  | Ok d -> d
  | Error (`Msg e) -> Alcotest.fail e

let day = Alcotest.testable Ramen.Date.pp Ramen.Date.equal
let site = "https://example.org"

let pages =
  List.map (fun p -> (site ^ p, "content of " ^ p)) [ "/"; "/a/"; "/b/" ]

let edit url pages =
  List.map (fun (u, c) -> if u = url then (u, c ^ " edited") else (u, c)) pages

let round_trip m =
  match I.manifest_of_string (I.manifest_to_string m) with
  | Ok m -> m
  | Error e -> Alcotest.failf "manifest round trip: %s" e

(* tarides.com serves this shape: a site moving onto ramen keeps comparing with
   the manifest its live deployment serves. *)
let wire () =
  let json =
    {|{"https://example.org/":{"digest":"a3c8"},
       "https://example.org/a/":{"digest":"0f1e","lastmod":"2026-12-16"}}|}
  in
  match I.manifest_of_string json with
  | Error e -> Alcotest.failf "tarides.com manifest: %s" e
  | Ok m ->
      Alcotest.(check (list string))
        "urls"
        [ site ^ "/"; site ^ "/a/" ]
        (I.urls m);
      Alcotest.(check (option day)) "undated" None (I.lastmod m (site ^ "/"));
      Alcotest.(check (option day))
        "dated"
        (Some (date "2026-12-16"))
        (I.lastmod m (site ^ "/a/"));
      Alcotest.(check int) "size" 2 (I.size m);
      Alcotest.(check (list string))
        "same after a round trip" []
        (I.changed ~previous:m (round_trip m))

let changed () =
  let today = date "2026-01-01" in
  let before = I.manifest ~today pages in
  let previous = round_trip before in
  Alcotest.(check (list string)) "unchanged" [] (I.changed ~previous before);
  Alcotest.(check (list string))
    "edited"
    [ site ^ "/a/" ]
    (I.changed ~previous (I.manifest ~today (edit (site ^ "/a/") pages)));
  Alcotest.(check (list string))
    "new"
    [ site ^ "/c/" ]
    (I.changed ~previous (I.manifest ~today (pages @ [ (site ^ "/c/", "c") ])));
  (* A page gone since the previous deployment now answers 404, which IndexNow
     takes as a change. *)
  Alcotest.(check (list string))
    "removed"
    [ site ^ "/b/" ]
    (I.changed ~previous
       (I.manifest ~today (List.filteri (fun i _ -> i < 2) pages)));
  (* The live site may serve an error page in place of its manifest. *)
  (match I.manifest_of_string "<html>Bad gateway</html>" with
  | Ok _ -> Alcotest.fail "an error page parsed as a manifest"
  | Error _ -> ());
  match I.manifest ~today [ ("u", "x"); ("u", "y") ] with
  | _ -> Alcotest.fail "a URL listed twice"
  | exception Invalid_argument _ -> ()

(* A page is dated by the deployment that changed it, and keeps that date while
   it stays the same. Without the previous manifest no date is known, and none
   is made up. *)
let dating () =
  let a = site ^ "/a/" and b = site ^ "/b/" in
  let first = I.manifest ~today:(date "2026-01-01") pages in
  Alcotest.(check (option day)) "undated" None (I.lastmod first a);
  let second = I.manifest ~previous:first ~today:(date "2026-01-02") pages in
  Alcotest.(check (option day))
    "unchanged stays undated" None (I.lastmod second a);
  let edited = edit a pages in
  let third = I.manifest ~previous:second ~today:(date "2026-01-03") edited in
  Alcotest.(check (option day))
    "edited"
    (Some (date "2026-01-03"))
    (I.lastmod third a);
  Alcotest.(check (option day)) "other" None (I.lastmod third b);
  let fourth =
    I.manifest ~previous:(round_trip third) ~today:(date "2026-01-04") edited
  in
  Alcotest.(check (option day))
    "kept across a round trip"
    (Some (date "2026-01-03"))
    (I.lastmod fourth a);
  let fifth =
    I.manifest ~previous:fourth ~today:(date "2026-01-05")
      (edited @ [ (site ^ "/c/", "c") ])
  in
  Alcotest.(check (option day))
    "new page"
    (Some (date "2026-01-05"))
    (I.lastmod fifth (site ^ "/c/"));
  Alcotest.(check (option day))
    "unknown url" None
    (I.lastmod fifth "https://x/")

(* The submission is read by the engines only: check it parses and points at the
   key file. *)
let body () =
  let key = "0123abcd" in
  Alcotest.(check string) "key path" "/0123abcd.txt" (I.key_path ~key);
  let jsont =
    let open Jsont.Object in
    map (fun host key location urls -> (host, key, location, urls))
    |> mem "host" Jsont.string ~enc:(fun (h, _, _, _) -> h)
    |> mem "key" Jsont.string ~enc:(fun (_, k, _, _) -> k)
    |> mem "keyLocation" Jsont.string ~enc:(fun (_, _, l, _) -> l)
    |> mem "urlList" (Jsont.list Jsont.string) ~enc:(fun (_, _, _, u) -> u)
    |> finish
  in
  let urls = [ site ^ "/"; site ^ "/a/" ] in
  (match
     Jsont_bytesrw.decode_string jsont (I.body ~host:"example.org" ~key urls)
   with
  | Error e -> Alcotest.failf "submission: %s" e
  | Ok (host, key', location, urls') ->
      Alcotest.(check string) "host" "example.org" host;
      Alcotest.(check string) "key" key key';
      Alcotest.(check string)
        "key location" "https://example.org/0123abcd.txt" location;
      Alcotest.(check (list string)) "urls" urls urls');
  match I.key_path ~key:"a/b" with
  | _ -> Alcotest.fail "a key with a slash"
  | exception Invalid_argument _ -> ()

(* The status is read by people and scripts checking a deployment: it survives
   its JSON round trip, names its state in words, and leaves out what is not
   known yet. *)
let status () =
  let s =
    {
      I.started = "2026-12-16T17:00:00Z";
      pages = Some 3;
      previous = None;
      state = Submitted;
      updated = "2026-12-16T17:00:05Z";
      http = Some "200";
      error = None;
      urls = [ site ^ "/" ];
    }
  in
  let json = I.status_to_string s in
  let has affix =
    let n = String.length affix and m = String.length json in
    let rec go i = i + n <= m && (String.sub json i n = affix || go (i + 1)) in
    go 0
  in
  Alcotest.(check bool) "state in words" true (has {|"submitted"|});
  Alcotest.(check bool) "unknown previous left out" false (has {|"previous"|});
  (match I.status_of_string json with
  | Error e -> Alcotest.failf "status round trip: %s" e
  | Ok s' -> Alcotest.(check bool) "round trip" true (s = s'));
  match
    I.status_of_string
      {|{"started":"x","state":"lost","updated":"x","urls":[]}|}
  with
  | Ok _ -> Alcotest.fail "an unknown state parsed"
  | Error _ -> ()

let suite =
  ( "indexnow",
    [
      Alcotest.test_case "wire format" `Quick wire;
      Alcotest.test_case "changed" `Quick changed;
      Alcotest.test_case "dating" `Quick dating;
      Alcotest.test_case "body" `Quick body;
      Alcotest.test_case "status" `Quick status;
    ] )
