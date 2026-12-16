let base = "https://example.org"
let md html = Ramen.Html_to_markdown.of_html ~base ("<main>" ^ html ^ "</main>")
let check name expected html = Alcotest.(check string) name expected (md html)

let test_blocks () =
  check "heading and paragraph" "# Title\n\nSome *text* in **bold**.\n"
    "<h1>Title</h1><p>Some <em>text</em>\n in <strong>bold</strong>.</p>";
  check "list" "- one\n- two\n\n1. first\n2. second\n"
    "<ul><li>one</li><li>two</li></ul><ol><li>first</li><li>second</li></ol>";
  check "quote" "> a line\n>\n> another\n"
    "<blockquote><p>a line</p><p>another</p></blockquote>";
  check "table" "| a | b |\n| --- | --- |\n| 1 | 2 |\n"
    "<table><tr><th>a</th><th>b</th></tr><tr><td>1</td><td>2</td></tr></table>";
  check "loose text between blocks" "before\n\ninside\n\nafter\n"
    "<div>before<p>inside</p>after</div>"

let test_code () =
  check "language from the tokens" "```ocaml\nlet x = 1\n```\n"
    "<pre><code><span class='ocaml-keyword'>let</span> x = 1</code></pre>";
  check "language from an attribute" "```sh\nls\n```\n"
    "<pre data-language=\"sh\">ls</pre>";
  check "inline" "Call `f x` here.\n" "<p>Call <code>f x</code> here.</p>"

let test_links () =
  check "relative links are made absolute"
    "[here](https://example.org/a/) and [there](https://other.org/)\n"
    "<p><a href=\"/a/\">here</a> and <a \
     href=\"https://other.org/\">there</a></p>";
  check "a link without text takes its label" "[Ada](https://example.org/ada)\n"
    "<p><a href=\"/ada\" aria-label=\"Ada\"><img src=\"/a.png\" \
     alt=\"\"></a></p>";
  check "a person's account stands for their name"
    "[@ada](https://github.com/ada)\n"
    "<p><a href=\"https://github.com/ada\" data-handle=\"ada\" \
     aria-label=\"Ada Lovelace\"><img src=\"/a.png\" alt=\"\"></a></p>";
  check "a row of links reads as a list"
    "[A](https://example.org/a), [B](https://example.org/b)\n"
    "<div><a href=\"/a\">A</a><a href=\"/b\">B</a></div>";
  check "a card's heading carries its link"
    "### [Post](https://example.org/p/)\n\nSummary\n"
    "<a href=\"/p/\"><h3>Post</h3><p>Summary</p></a>"

let test_left_out () =
  check "scripts, navigation and forms" "kept\n"
    "<nav>menu</nav><script>x()</script><p>kept</p><form><input></form>";
  check "hidden from assistive technology" "kept\n"
    "<p><span aria-hidden=\"true\">&gt;</span>kept</p>";
  check "the same on every page" "kept\n"
    "<p>kept</p><div data-nosnippet><p>Subscribe</p></div>";
  check "shown on small screens only" "kept\n"
    "<p>kept</p><div class=\"sm:hidden\"><p>kept</p></div>";
  check "decoration" "text\n"
    "<div><img src=\"/a.png\" alt=\"A drawing\"></div><p>text</p>";
  check "an image the text shows" "![A chart](https://example.org/c.png)\n"
    "<p><img src=\"/c.png\" alt=\"A chart\"></p>"

let whole_document () =
  Alcotest.(check string)
    "no main: the body" "text\n"
    (Ramen.Html_to_markdown.of_html ~base "<body><p>text</p></body>");
  Alcotest.(check string)
    "main only" "content\n"
    (Ramen.Html_to_markdown.of_html ~base
       "<body><header><p>site</p></header><main><p>content</p></main></body>")

(* Text that reads as Markdown syntax is escaped, as turndown does, so that the
   Markdown says what the page shows; code is kept as it is. *)
let test_escape () =
  check "emphasis, links and code marks"
    "a \\*b\\* \\_c\\_ \\[x\\] \\`y\\` \\\\\n" "<p>a *b* _c_ [x] `y` \\</p>";
  check "an underscore inside a name" "js_of_ocaml and io_uring\n"
    "<p>js_of_ocaml and io_uring</p>";
  check "what would start a block" "1\\. not a list\n\n\\# not a heading\n"
    "<p>1. not a list</p><p># not a heading</p>";
  check "a quote, a rule and a list item" "\\> a\n\n\\- b\n\n\\+ c\n\n\\=d\n"
    "<p>&gt; a</p><p>- b</p><p>+ c</p><p>=d</p>";
  check "link text and image descriptions"
    "[\\[1\\]](https://example.org/n)\n\n\
     ![a \\[b\\]](https://example.org/c.png)\n"
    "<p><a href=\"/n\">[1]</a></p><p><img src=\"/c.png\" alt=\"a [b]\"></p>";
  check "code is kept" "Call `a_b*c` and `` x`y ``.\n"
    "<p>Call <code>a_b*c</code> and <code>x`y</code>.</p>";
  Alcotest.(check string)
    "escape" "\\[a\\] \\_b"
    (Ramen.Html_to_markdown.escape "[a] _b")

let suite =
  ( "html_to_markdown",
    [
      Alcotest.test_case "blocks" `Quick test_blocks;
      Alcotest.test_case "code" `Quick test_code;
      Alcotest.test_case "links" `Quick test_links;
      Alcotest.test_case "left out" `Quick test_left_out;
      Alcotest.test_case "escape" `Quick test_escape;
      Alcotest.test_case "whole document" `Quick whole_document;
    ] )
