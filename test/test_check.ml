module Check = Ramen.Check

let doc ?(lang = {| lang="en"|}) ?(main = true) body =
  let body = if main then "<main>" ^ body ^ "</main>" else body in
  Printf.sprintf
    {|<!DOCTYPE html><html%s><head><title>t</title></head><body>%s</body></html>|}
    lang body

let rule = Alcotest.testable Check.pp_rule ( = )

let contains ~affix s =
  let n = String.length affix in
  let rec go i =
    i + n <= String.length s && (String.sub s i n = affix || go (i + 1))
  in
  go 0

(* [html] breaks [expected] once, at the element that starts with [at]. *)
let broken expected ~at html =
  match Check.accessibility ~path:"/p/" html with
  | [ e ] ->
      Alcotest.(check rule) "rule" expected (Check.rule e);
      Alcotest.(check string) "path" "/p/" (Check.path e);
      if not (contains ~affix:at (Check.element e)) then
        Alcotest.failf "%a does not name %s" Check.pp_error e at
  | l ->
      Alcotest.failf "expected one error, got: %a"
        Format.(pp_print_list Check.pp_error)
        l

let clean html =
  match Check.accessibility ~path:"/p/" html with
  | [] -> ()
  | l -> Alcotest.failf "unexpected: %a" Format.(pp_print_list Check.pp_error) l

let case name f = Alcotest.test_case name `Quick f

let pair name r ~at ~bad ~good =
  case name (fun () ->
      broken r ~at bad;
      clean good)

let suite =
  ( "check",
    [
      pair "language" Check.No_language ~at:"<html" ~bad:(doc ~lang:"" "")
        ~good:(doc "");
      pair "image alt" Image_without_alt ~at:{|<img src="a.png"|}
        ~bad:(doc {|<img src="a.png">|})
        ~good:(doc {|<img src="a.png" alt="">|});
      pair "link name" Unnamed_link ~at:{|<a href="/x/"|}
        ~bad:(doc {|<a href="/x/"><img src="i.png" alt=""></a>|})
        ~good:(doc {|<a href="/x/"><img src="i.png" alt="X"></a>|});
      pair "link name from labelledby" Unnamed_link ~at:{|<a href="/y/"|}
        ~bad:
          (doc {|<span id="l"> </span><a href="/y/" aria-labelledby="l"></a>|})
        ~good:
          (doc {|<span id="l">Y</span><a href="/y/" aria-labelledby="l"></a>|});
      pair "button name" Unnamed_button ~at:"<button"
        ~bad:(doc {|<button><svg aria-hidden="true"></svg></button>|})
        ~good:
          (doc
             {|<button aria-label="Close"><svg aria-hidden="true"></svg></button>|});
      pair "role button name" Unnamed_button ~at:{|<div role="button"|}
        ~bad:(doc {|<div role="button"></div>|})
        ~good:(doc {|<div role="button" title="Open"></div>|});
      pair "control label" Unlabelled_control ~at:{|<input id="e"|}
        ~bad:(doc {|<input id="e" type="email">|})
        ~good:(doc {|<label for="e">Email</label><input id="e" type="email">|});
      pair "control in label" Unlabelled_control ~at:"<textarea"
        ~bad:(doc {|<textarea></textarea>|})
        ~good:(doc {|<label>Message <textarea></textarea></label>|});
      pair "frame title" Untitled_frame ~at:"<iframe"
        ~bad:(doc {|<iframe src="/v/"></iframe>|})
        ~good:(doc {|<iframe src="/v/" title="Video"></iframe>|});
      pair "duplicate id" Duplicate_id ~at:{|<p id="a">second|}
        ~bad:(doc {|<p id="a">first</p><p id="a">second</p>|})
        ~good:(doc {|<p id="a">first</p><p id="b">second</p>|});
      pair "describedby" (Dangling_reference "aria-describedby")
        ~at:{|<p aria-describedby="n"|}
        ~bad:(doc {|<p aria-describedby="n">x</p>|})
        ~good:(doc {|<p aria-describedby="n">x</p><p id="n">note</p>|});
      pair "controls" (Dangling_reference "aria-controls")
        ~at:{|<button aria-controls="m"|}
        ~bad:(doc {|<button aria-controls="m">Menu</button>|})
        ~good:(doc {|<button aria-controls="m">Menu</button><ul id="m"></ul>|});
      pair "labelledby" (Dangling_reference "aria-labelledby")
        ~at:{|<div role="dialog"|}
        ~bad:(doc {|<div role="dialog" aria-labelledby="h">x</div>|})
        ~good:
          (doc
             {|<div role="dialog" aria-labelledby="h"><h1 id="h">Done</h1></div>|});
      pair "hidden focusable" Hidden_focusable ~at:{|<a href="/z/"|}
        ~bad:(doc {|<div aria-hidden="true"><a href="/z/">Z</a></div>|})
        ~good:
          (doc
             {|<div aria-hidden="true"><a href="/z/" tabindex="-1">Z</a></div>|});
      pair "heading levels" Skipped_heading ~at:"<h3"
        ~bad:(doc "<h1>A</h1><h3>C</h3>")
        ~good:(doc "<h1>A</h1><h2>B</h2><h3>C</h3><h2>D</h2>");
      pair "drawing" Unnamed_drawing ~at:"<svg"
        ~bad:(doc {|<svg viewBox="0 0 1 1"></svg>|})
        ~good:
          (doc
             {|<svg aria-hidden="true"></svg><svg role="img" aria-label="Logo"></svg><svg><title>Chart</title></svg>|});
      pair "aria attribute" Unknown_aria ~at:{|<p aria-lable="x"|}
        ~bad:(doc {|<p aria-lable="x">x</p>|})
        ~good:(doc {|<p aria-live="polite">x</p>|});
      pair "role" Unknown_role ~at:{|<div role="buton"|}
        ~bad:(doc {|<div role="buton">x</div>|})
        ~good:
          (doc
             {|<div role="switch checkbox" aria-label="On">x</div><a href="#f" role="doc-noteref">1</a>|});
      pair "main landmark" Main_landmark ~at:"<body"
        ~bad:(doc ~main:false "<p>x</p>")
        ~good:(doc "<p>x</p>");
      case "two mains" (fun () ->
          match
            Check.accessibility ~path:"/p/"
              (doc ~main:false "<main>a</main><main>b</main>")
          with
          | [ a; b ] ->
              Alcotest.(check (list rule))
                "rules"
                [ Main_landmark; Main_landmark ]
                [ Check.rule a; Check.rule b ]
          | l -> Alcotest.failf "expected two errors, got %d" (List.length l));
      pair "navigation names" Unnamed_navigation ~at:"<nav>"
        ~bad:(doc {|<nav aria-label="Main"></nav><nav></nav>|})
        ~good:
          (doc {|<nav aria-label="Main"></nav><nav aria-label="Footer"></nav>|});
      pair "tabindex" Positive_tabindex ~at:{|<p tabindex="2"|}
        ~bad:(doc {|<p tabindex="2">x</p>|})
        ~good:(doc {|<p tabindex="0">x</p><p tabindex="-1">y</p>|});
      pair "list items" List_child ~at:"<span"
        ~bad:
          (doc
             {|<div role="list"><div role="listitem">a</div><span>b</span></div>|})
        ~good:
          (doc
             {|<div role="list"><div role="listitem">a</div><span aria-hidden="true">,</span></div>|});
      case "a clean page" (fun () ->
          clean
            {|<!DOCTYPE html>
<html lang="en">
<head><title>Home</title></head>
<body>
<a href="#content" class="sr-only">Skip to the content</a>
<header><nav aria-label="Main"><ul><li><a href="/">Home</a></li><li><a href="/blog/">Blog</a></li></ul>
<button type="button" aria-expanded="false" aria-controls="menu"><span class="sr-only">Open main menu</span><svg aria-hidden="true"></svg></button></nav>
<div id="menu" hidden><a href="/blog/">Blog</a></div></header>
<main id="content">
<h1>Welcome</h1>
<p>An <a href="/about/">about page</a> and a picture: <img src="/a.webp" alt="A harbour"></p>
<h2>Subscribe</h2>
<form><label for="email">Email address</label><input id="email" type="email"><button type="submit">Sign up</button></form>
<div role="dialog" aria-modal="true" aria-labelledby="done"><h2 id="done">Subscribed</h2></div>
</main>
<footer><nav aria-label="Footer"><a href="/feed.xml" aria-label="RSS feed"><svg aria-hidden="true"></svg></a></nav></footer>
</body>
</html>|});
    ] )
