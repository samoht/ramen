type t = { queue : string option; src : string; attrs : (string * string) list }

(* A JavaScript string literal. "<" is escaped so that no value can close the
   enclosing script element. *)
let js s =
  let b = Buffer.create (String.length s + 2) in
  Buffer.add_char b '\'';
  String.iter
    (function
      | '\'' -> Buffer.add_string b "\\'"
      | '\\' -> Buffer.add_string b "\\\\"
      | '\n' -> Buffer.add_string b "\\n"
      | '\r' -> Buffer.add_string b "\\r"
      | '<' -> Buffer.add_string b "\\x3c"
      | c -> Buffer.add_char b c)
    s;
  Buffer.add_char b '\'';
  Buffer.contents b

let plausible
    ?(script = "https://plausible.io/js/script.outbound-links.tagged-events.js")
    ~domain () =
  {
    queue =
      Some
        "window.plausible = window.plausible || function() { \
         (window.plausible.q = window.plausible.q || []).push(arguments) };";
    src = script;
    attrs = [ ("data-domain", domain) ];
  }

let google_analytics id =
  {
    queue =
      Some
        (Printf.sprintf
           "window.dataLayer = window.dataLayer || [];\n\
           \  function gtag(){dataLayer.push(arguments);}\n\
           \  gtag('js', new Date());\n\
           \  gtag('config', %s);"
           (js id));
    src = "https://www.googletagmanager.com/gtag/js?id=" ^ id;
    attrs = [];
  }

let hubspot ?(region = "js-eu1") portal =
  {
    queue = None;
    src = Printf.sprintf "https://%s.hs-scripts.com/%s.js" region portal;
    attrs = [ ("id", "hs-script-loader") ];
  }

let common_room site =
  {
    queue =
      Some
        "if (typeof window.signals === 'undefined') {\n\
        \    window.signals = Object.assign([], ['page', 'identify', \
         'form'].reduce(function (acc, method) {\n\
        \      acc[method] = function () { signals.push([method, arguments]); \
         return signals; };\n\
        \      return acc;\n\
        \    }, {}));\n\
        \  }";
    src = Printf.sprintf "https://cdn.cr-relay.com/v1/site/%s/signals.js" site;
    attrs = [];
  }

let load t =
  let attrs =
    match t.attrs with
    | [] -> "{}"
    | attrs ->
        List.map (fun (k, v) -> Printf.sprintf "%s: %s" (js k) (js v)) attrs
        |> String.concat ", " |> Printf.sprintf "{ %s }"
  in
  Printf.sprintf "    load(%s, %s);" (js t.src) attrs

let script ts =
  let queues = List.filter_map (fun t -> Option.map (( ^ ) "  ") t.queue) ts in
  String.concat "\n"
    (("" :: queues)
    @ [
        "  window.addEventListener('load', function () {";
        "    function load(src, attrs) {";
        "      var s = document.createElement('script');";
        "      s.src = src;";
        "      s.async = true;";
        "      for (var k in attrs) s.setAttribute(k, attrs[k]);";
        "      document.head.appendChild(s);";
        "    }";
      ]
    @ List.map load ts @ [ "  });"; "" ])
