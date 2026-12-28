let date s =
  match Ramen.Date.of_string s with
  | Ok d -> d
  | Error (`Msg e) -> Alcotest.fail e

let feed items =
  Ramen.Feed.v ~title:"Example" ~link:"https://example.org"
    ~self:"https://example.org/feed.xml" items
  |> Ramen.Feed.to_rss

let item ?id ?authors ?(link = "https://example.org/blog/post.html")
    ?(day = "2026-12-02") ?(title = "A post") content =
  Ramen.Feed.item ?id ?authors ~title ~link ~date:(date day) content

let contains ~sub s =
  let n = String.length sub and m = String.length s in
  let rec go i = i + n <= m && (String.sub s i n = sub || go (i + 1)) in
  go 0

let check_contains msg ~sub s =
  if not (contains ~sub s) then Alcotest.failf "%s: %S not in@.%s" msg sub s

(* The item's description is the second one: the channel has the first. *)
let content_of ?link content =
  match
    Xml_check.texts ~element:"description" (feed [ item ?link content ])
  with
  | [ _; d ] -> d
  | ds -> Alcotest.failf "%d descriptions" (List.length ds)

let well_formed () =
  let rss =
    feed
      [
        item ~title:{|<b> & "quotes" 'too'|} ~authors:[ "A & B" ]
          {|<p>x]]>y</p><script>if (a < b && c) {}</script>|};
      ]
  in
  Xml_check.well_formed rss;
  Alcotest.(check (list string))
    "title"
    [ "Example"; {|<b> & "quotes" 'too'|} ]
    (Xml_check.texts ~element:"title" rss);
  Alcotest.(check (list string))
    "creator" [ "A & B" ]
    (Xml_check.texts ~element:"creator" rss)

(* A body that quotes "]]>" must not end its CDATA section early. Text is
   written with ">" escaped, but an attribute value keeps it. *)
let cdata () =
  let body = {|<a title="a]]>b]]]>c">x</a>|} in
  Alcotest.(check string) "content" body (content_of body)

let absolute_links () =
  let check ?link msg input expected =
    Alcotest.(check string) msg expected (content_of ?link input)
  in
  check "relative" {|<img src="images/a.png">|}
    {|<img src="https://example.org/blog/images/a.png">|};
  check "root-relative" {|<a href="/about/">x</a>|}
    {|<a href="https://example.org/about/">x</a>|};
  check "single quotes" {|<a href='/about/'>x</a>|}
    {|<a href="https://example.org/about/">x</a>|};
  check "absolute" {|<a href="https://other.org/y">x</a>|}
    {|<a href="https://other.org/y">x</a>|};
  check "scheme-relative" {|<img src="//cdn.org/a.png">|}
    {|<img src="//cdn.org/a.png">|};
  check "fragment" {|<a href="#notes">x</a>|}
    {|<a href="https://example.org/blog/post.html#notes">x</a>|};
  check "mailto" {|<a href="mailto:a@example.org">x</a>|}
    {|<a href="mailto:a@example.org">x</a>|};
  check "data attribute" {|<img data-src="a.png">|} {|<img data-src="a.png">|};
  check "text" {|<p>src="a.png"</p>|} {|<p>src="a.png"</p>|};
  check "code example" {|<pre><code>&lt;script src="a.js"&gt;</code></pre>|}
    {|<pre><code>&lt;script src="a.js"&gt;</code></pre>|};
  check ~link:"https://example.org/blog/post/" "directory link"
    {|<img src="a.png">|} {|<img src="https://example.org/blog/post/a.png">|};
  check ~link:"https://example.org" "link without a path" {|<img src="a.png">|}
    {|<img src="https://example.org/a.png">|};
  check ~link:"https://example.org/blog/?page=2" "link with a query"
    {|<a href="next">x</a>|} {|<a href="https://example.org/blog/next">x</a>|}

let frames_and_styles () =
  let check msg input expected =
    Alcotest.(check string) msg expected (content_of input)
  in
  check "youtube"
    {|<iframe src="https://www.youtube-nocookie.com/embed/abc" frameborder="0"></iframe>|}
    {|<p><a href="https://www.youtube.com/watch?v=abc">Watch the video</a></p>|};
  check "other frame" {|<iframe src="/demo/"></iframe>|}
    {|<p><a href="https://example.org/demo/">Watch the video</a></p>|};
  check "style"
    {|<div style="position: relative"><p style="color:red">x</p></div>|}
    {|<div><p>x</p></div>|}

let guid () =
  let rss = feed [ item "" ] in
  check_contains "default id" rss
    ~sub:{|<guid isPermaLink="true">https://example.org/blog/post.html</guid>|};
  let rss = feed [ item ~id:"https://example.org/blog/old.html" "" ] in
  check_contains "legacy id" rss
    ~sub:{|<guid isPermaLink="false">https://example.org/blog/old.html</guid>|}

let channel () =
  let rss =
    feed
      [
        item ~day:"2026-01-05" "";
        item ~day:"2026-03-01" "";
        item ~day:"2025-12-31" "";
      ]
  in
  Xml_check.well_formed rss;
  Alcotest.(check (list string))
    "newest item"
    [ "Sun, 01 Mar 2026 00:00:00 GMT" ]
    (Xml_check.texts ~element:"lastBuildDate" rss);
  Alcotest.(check (list string))
    "items in the order given"
    [
      "Mon, 05 Jan 2026 00:00:00 GMT";
      "Sun, 01 Mar 2026 00:00:00 GMT";
      "Wed, 31 Dec 2025 00:00:00 GMT";
    ]
    (Xml_check.texts ~element:"pubDate" rss);
  check_contains "self" rss
    ~sub:
      {|<atom:link href="https://example.org/feed.xml" rel="self" type="application/rss+xml"/>|};
  Alcotest.(check (list string))
    "no creator without authors" []
    (Xml_check.texts ~element:"creator" rss)

let empty () =
  let rss = feed [] in
  Xml_check.well_formed rss;
  Alcotest.(check (list string))
    "no lastBuildDate" []
    (Xml_check.texts ~element:"lastBuildDate" rss);
  Alcotest.(check (list string))
    "description defaults to the title" [ "Example" ]
    (Xml_check.texts ~element:"description" rss)

(* A control character makes the whole document invalid XML, as does malformed
   UTF-8: the first is dropped, the second read as a replacement character. *)
let invalid_chars () =
  let rss = feed [ item ~title:"a\x00b\x0Bc\td\xFFe" "<p>x\x01y</p>" ] in
  Xml_check.well_formed rss;
  Alcotest.(check (list string))
    "title"
    [ "Example"; "abc\td\u{FFFD}e" ]
    (Xml_check.texts ~element:"title" rss);
  Alcotest.(check string) "content" "<p>xy</p>" (content_of "<p>x\x01y</p>")

(* A summary is the description readers list, and the whole post goes in
   content:encoded. *)
let summary () =
  let rss =
    feed
      [
        Ramen.Feed.item ~summary:"A & short one." ~title:"A post"
          ~link:"https://example.org/blog/post.html" ~date:(date "2026-12-02")
          "<p>The whole post.</p>";
      ]
  in
  Xml_check.well_formed rss;
  Alcotest.(check (list string))
    "descriptions"
    [ "Example"; "A & short one." ]
    (Xml_check.texts ~element:"description" rss);
  Alcotest.(check (list string))
    "content"
    [ "<p>The whole post.</p>" ]
    (Xml_check.texts ~element:"encoded" rss)

let suite =
  ( "feed",
    [
      Alcotest.test_case "well-formed" `Quick well_formed;
      Alcotest.test_case "cdata" `Quick cdata;
      Alcotest.test_case "absolute links" `Quick absolute_links;
      Alcotest.test_case "frames and styles" `Quick frames_and_styles;
      Alcotest.test_case "guid" `Quick guid;
      Alcotest.test_case "channel" `Quick channel;
      Alcotest.test_case "empty" `Quick empty;
      Alcotest.test_case "invalid characters" `Quick invalid_chars;
      Alcotest.test_case "summary" `Quick summary;
    ] )
