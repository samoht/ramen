type entry = { path : string; lastmod : Date.t option }

let entry ?lastmod path =
  if String.length path = 0 || path.[0] <> '/' then
    invalid_arg
      (Printf.sprintf "Sitemap.entry: %S does not start with '/'" path);
  { path; lastmod }

(* RFC 3986 unreserved characters stay; '/' separates segments; every other
   byte, '%' included, is percent-encoded. *)
let encode_path path =
  let b = Buffer.create (String.length path) in
  String.iter
    (function
      | ('A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '-' | '_' | '.' | '~' | '/') as
        c ->
          Buffer.add_char b c
      | c -> Printf.bprintf b "%%%02X" (Char.code c))
    path;
  Buffer.contents b

let strip_trailing_slashes s =
  let rec go n = if n > 0 && s.[n - 1] = '/' then go (n - 1) else n in
  String.sub s 0 (go (String.length s))

let to_string ~base entries =
  let base = strip_trailing_slashes base in
  let b = Buffer.create 4096 in
  Buffer.add_string b "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n";
  Buffer.add_string b
    "<urlset xmlns=\"http://www.sitemaps.org/schemas/sitemap/0.9\">\n";
  List.iter
    (fun { path; lastmod } ->
      Printf.bprintf b "<url><loc>%s</loc>"
        (Xml.escape (base ^ encode_path path));
      Option.iter
        (fun d -> Printf.bprintf b "<lastmod>%s</lastmod>" (Date.to_string d))
        lastmod;
      Buffer.add_string b "</url>\n")
    entries;
  Buffer.add_string b "</urlset>\n";
  Buffer.contents b
