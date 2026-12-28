type item = {
  id : string option;
  summary : string option;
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

let without_fragment base =
  match String.index_opt base '#' with
  | Some i -> String.sub base 0 i
  | None -> base

let resolve ~base v =
  if
    v = "" || has_scheme v || (String.length v > 1 && v.[0] = '/' && v.[1] = '/')
  then v
  else
    let origin = String.sub base 0 (authority_end base) in
    if v.[0] = '#' then without_fragment base ^ v
    else if v.[0] = '/' then origin ^ v
    else if v.[0] = '?' then without_query base ^ v
    else
      let path = without_query base in
      let dir =
        match String.rindex_opt path '/' with
        | Some i when i >= String.length origin -> String.sub path 0 (i + 1)
        | _ -> origin ^ "/"
      in
      dir ^ v

(* -- Item content ------------------------------------------------------- *)

(* A feed reader drops iframes: link to the video instead, at its watch page for
   an embedded YouTube video. *)
let video_url src =
  let prefixes =
    [
      "https://www.youtube.com/embed/";
      "https://www.youtube-nocookie.com/embed/";
    ]
  in
  match
    List.find_opt (fun prefix -> String.starts_with ~prefix src) prefixes
  with
  | None -> src
  | Some prefix ->
      let id =
        String.sub src (String.length prefix)
          (String.length src - String.length prefix)
      in
      let id =
        match String.index_opt id '?' with
        | Some i -> String.sub id 0 i
        | None -> id
      in
      "https://www.youtube.com/watch?v=" ^ id

let video_link src =
  let p = (Markup.Ns.html, "p") and a = (Markup.Ns.html, "a") in
  [
    `Start_element (p, []);
    `Start_element (a, [ (("", "href"), video_url src) ]);
    `Text [ "Watch the video" ];
    `End_element;
    `End_element;
  ]

(* The HTML of an item as a feed reader needs it, which shows it away from the
   page: [href] and [src] made absolute against [base], iframes replaced by a
   link, and [style] attributes, which readers strip, removed. The content is
   parsed, so text that only looks like an attribute, as in a code example, is
   left alone. *)
let item_html ~base html =
  let attribute (((_, name) as key), value) =
    match name with
    | "style" -> None
    | "href" | "src" -> Some (key, resolve ~base value)
    | _ -> Some (key, value)
  in
  let rec skip_frame = function
    | `End_element :: rest -> rest
    | _ :: rest -> skip_frame rest
    | [] -> []
  in
  let rec go acc = function
    | [] -> List.rev acc
    | `Start_element ((_, "iframe"), attrs) :: rest ->
        let src = List.assoc_opt ("", "src") attrs in
        let link =
          match src with None -> [] | Some s -> video_link (resolve ~base s)
        in
        go (List.rev_append link acc) (skip_frame rest)
    | `Start_element (name, attrs) :: rest ->
        go (`Start_element (name, List.filter_map attribute attrs) :: acc) rest
    | s :: rest -> go (s :: acc) rest
  in
  Markup.string html
  |> Markup.parse_html ~context:(`Fragment "body")
  |> Markup.signals |> Markup.to_list |> go [] |> Markup.of_list
  |> Markup.write_html |> Markup.to_string

(* -- Values ------------------------------------------------------------- *)

let item ?id ?summary ?(authors = []) ?(categories = []) ~title ~link ~date
    content =
  { id; summary; authors; categories; title; link; date; content }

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
  let content = Xml.cdata (item_html ~base:i.link i.content) in
  (match i.summary with
  | None -> Printf.bprintf b "<description>%s</description>\n" content
  | Some s ->
      element b "description" s;
      Printf.bprintf b "<content:encoded>%s</content:encoded>\n" content);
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
     xmlns:content=\"http://purl.org/rss/1.0/modules/content/\" \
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
