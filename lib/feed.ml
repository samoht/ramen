type item = {
  id : string option;
  authors : string list;
  categories : string list;
  title : string;
  link : string;
  date : Date.t;
  content : string;
}

type t = {
  title : string;
  link : string;
  self : string;
  description : string option;
  language : string option;
  items : item list;
}

(* -- Resolving URLs against an item's link ------------------------------ *)

(* A URI scheme is a letter followed by letters, digits, '+', '-' or '.', then
   ':'. *)
let has_scheme v =
  let n = String.length v in
  let rec go i =
    i < n
    &&
    match v.[i] with
    | ':' -> i > 0
    | 'a' .. 'z' | 'A' .. 'Z' -> go (i + 1)
    | '0' .. '9' | '+' | '-' | '.' -> i > 0 && go (i + 1)
    | _ -> false
  in
  go 0

(* [base] is absolute: "scheme://authority/path?query". *)
let authority_end base =
  match String.index_opt base ':' with
  | Some i
    when i + 2 < String.length base && base.[i + 1] = '/' && base.[i + 2] = '/'
    ->
      let from = i + 3 in
      let stop c = c = '/' || c = '?' || c = '#' in
      let n = String.length base in
      let rec go j = if j >= n || stop base.[j] then j else go (j + 1) in
      go from
  | _ -> String.length base

let without_query base =
  let n = String.length base in
  let rec go j =
    if j >= n || base.[j] = '?' || base.[j] = '#' then j else go (j + 1)
  in
  String.sub base 0 (go 0)

let resolve ~base v =
  if
    v = ""
    || v.[0] = '#'
    || has_scheme v
    || (String.length v > 1 && v.[0] = '/' && v.[1] = '/')
  then v
  else
    let origin = String.sub base 0 (authority_end base) in
    if v.[0] = '/' then origin ^ v
    else if v.[0] = '?' then without_query base ^ v
    else
      let path = without_query base in
      let dir =
        match String.rindex_opt path '/' with
        | Some i when i >= String.length origin -> String.sub path 0 (i + 1)
        | _ -> origin ^ "/"
      in
      dir ^ v

let is_space = function ' ' | '\t' | '\n' | '\r' -> true | _ -> false

(* Rewrite the value of every [href] and [src] attribute. An attribute starts
   after white space, so [data-src] is left alone. *)
let absolutise ~base html =
  let n = String.length html in
  let b = Buffer.create (n + 64) in
  let attr_at i =
    List.find_opt
      (fun name ->
        let l = String.length name in
        i + l + 1 < n
        && String.sub html i l = name
        && html.[i + l] = '='
        && (html.[i + l + 1] = '"' || html.[i + l + 1] = '\''))
      [ "href"; "src" ]
  in
  let rec go i =
    if i < n then
      match if i > 0 && is_space html.[i - 1] then attr_at i else None with
      | None ->
          Buffer.add_char b html.[i];
          go (i + 1)
      | Some name -> (
          let quote = html.[i + String.length name + 1] in
          let start = i + String.length name + 2 in
          match String.index_from_opt html start quote with
          | None ->
              Buffer.add_string b (String.sub html i (n - i));
              go n
          | Some stop ->
              let value = String.sub html start (stop - start) in
              Buffer.add_string b name;
              Buffer.add_char b '=';
              Buffer.add_char b quote;
              Buffer.add_string b (resolve ~base value);
              Buffer.add_char b quote;
              go (stop + 1))
  in
  go 0;
  Buffer.contents b

(* -- Values ------------------------------------------------------------- *)

let item ?id ?(authors = []) ?(categories = []) ~title ~link ~date content =
  { id; authors; categories; title; link; date; content }

let v ?description ?language ~title ~link ~self items =
  { title; link; self; description; language; items }

(* -- Writing ------------------------------------------------------------ *)

let element b name value =
  Printf.bprintf b "<%s>%s</%s>\n" name (Xml.escape value) name

let add_item b (i : item) =
  Buffer.add_string b "<item>\n";
  element b "title" i.title;
  element b "link" i.link;
  let id, permalink =
    match i.id with None -> (i.link, true) | Some id -> (id, id = i.link)
  in
  Printf.bprintf b "<guid isPermaLink=\"%b\">%s</guid>\n" permalink
    (Xml.escape id);
  if i.authors <> [] then element b "dc:creator" (String.concat ", " i.authors);
  List.iter (element b "category") i.categories;
  element b "pubDate" (Date.to_rfc822 i.date);
  Printf.bprintf b "<description>%s</description>\n"
    (Xml.cdata (absolutise ~base:i.link i.content));
  Buffer.add_string b "</item>\n"

let newest items =
  List.fold_left
    (fun acc (i : item) ->
      match acc with
      | Some d when Date.compare d i.date >= 0 -> acc
      | _ -> Some i.date)
    None items

let to_rss t =
  let b = Buffer.create 4096 in
  Buffer.add_string b "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n";
  Buffer.add_string b
    "<rss version=\"2.0\" xmlns:atom=\"http://www.w3.org/2005/Atom\" \
     xmlns:dc=\"http://purl.org/dc/elements/1.1/\">\n";
  Buffer.add_string b "<channel>\n";
  element b "title" t.title;
  element b "link" t.link;
  element b "description" (Option.value t.description ~default:t.title);
  Option.iter (element b "language") t.language;
  Printf.bprintf b
    "<atom:link href=\"%s\" rel=\"self\" type=\"application/rss+xml\"/>\n"
    (Xml.escape t.self);
  Option.iter
    (fun d -> element b "lastBuildDate" (Date.to_rfc822 d))
    (newest t.items);
  List.iter (add_item b) t.items;
  Buffer.add_string b "</channel>\n</rss>\n";
  Buffer.contents b
