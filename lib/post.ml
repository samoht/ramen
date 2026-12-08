type t = {
  title : string;
  date : Date.t;
  slug : string;
  authors : string list;
  tags : string list;
  description : string option;
  image : string option;
  image_alt : string option;
  draft : bool;
  link : string option;
  updated : Date.t option;
  meta : Frontmatter.t;
  body : string;
}

let ( let* ) = Result.bind

(* Runs of ASCII letters and digits, lowercased, joined by dashes. *)
let fold_title title =
  let b = Buffer.create (String.length title) in
  let pending = ref false in
  String.iter
    (fun c ->
      match Char.lowercase_ascii c with
      | ('a' .. 'z' | '0' .. '9') as c ->
          if !pending && Buffer.length b > 0 then Buffer.add_char b '-';
          pending := false;
          Buffer.add_char b c
      | _ -> pending := true)
    title;
  Buffer.contents b

let full_slug date slug =
  match slug with
  | "" -> Date.to_string date
  | s -> Date.to_string date ^ "-" ^ s

let normalise_tags tags =
  List.fold_left
    (fun acc t ->
      let t = String.lowercase_ascii t in
      if List.mem t acc then acc else t :: acc)
    [] tags
  |> List.rev

let v ?slug ?(authors = []) ?(tags = []) ?description ?image ?image_alt
    ?(draft = false) ?link ?updated ?(meta = Frontmatter.empty) ~title ~date
    body =
  (match updated with
  | Some u when Date.compare u date <= 0 ->
      invalid_arg
        (Printf.sprintf "Post.v: updated %s is not after date %s"
           (Date.to_string u) (Date.to_string date))
  | _ -> ());
  let slug = match slug with Some s -> s | None -> fold_title title in
  {
    title;
    date;
    slug = full_slug date slug;
    authors;
    tags = normalise_tags tags;
    description;
    image;
    image_alt;
    draft;
    link;
    updated;
    meta;
    body;
  }

(* "A, B & C and D": the last " and " separates the last name; the rest is
   separated by commas or ampersands. *)
let split_authors s =
  let last_and =
    let sep = " and " in
    let n = String.length s and m = String.length sep in
    let rec go i =
      if i < 0 then None
      else if String.sub s i m = sep then Some i
      else go (i - 1)
    in
    if n < m then None else go (n - m)
  in
  let head, last =
    match last_and with
    | None -> (s, [])
    | Some i ->
        (String.sub s 0 i, [ String.sub s (i + 5) (String.length s - i - 5) ])
  in
  let fields =
    String.split_on_char ',' head |> List.concat_map (String.split_on_char '&')
  in
  List.filter_map
    (fun s -> match String.trim s with "" -> None | s -> Some s)
    (fields @ last)

let authors_of_meta m =
  match Frontmatter.find "author" m with
  | Some (`String s) -> Ok (split_authors s)
  | _ -> Frontmatter.strings "author" m

let required k = function
  | Some v -> Ok v
  | None -> Error (`Msg (k ^ ": missing"))

let of_frontmatter ~body m =
  let* title = Frontmatter.string "title" m in
  let* title = required "title" title in
  let* date = Frontmatter.date "date" m in
  let* date = required "date" date in
  let* slug = Frontmatter.string "slug" m in
  let* authors = authors_of_meta m in
  let* tags = Frontmatter.strings "tags" m in
  let* description = Frontmatter.string "description" m in
  let* image = Frontmatter.string "image" m in
  let* image_alt = Frontmatter.string "image-alt" m in
  let* draft = Frontmatter.bool "draft" m in
  let* link = Frontmatter.string "link" m in
  let* updated = Frontmatter.date "updated" m in
  let* () =
    match updated with
    | Some u when Date.compare u date <= 0 ->
        Error
          (`Msg
             (Printf.sprintf "updated: %s is not after date %s"
                (Date.to_string u) (Date.to_string date)))
    | _ -> Ok ()
  in
  Ok
    (v ?slug ~authors ~tags ?description ?image ?image_alt ?draft ?link ?updated
       ~meta:m ~title ~date body)

let of_string s =
  let* m, body = Frontmatter.of_string s in
  of_frontmatter ~body m

let title t = t.title
let date t = t.date
let slug t = t.slug
let authors t = t.authors
let tags t = t.tags
let description t = t.description
let image t = t.image
let image_alt t = t.image_alt
let draft t = t.draft
let link t = t.link
let updated t = t.updated
let lastmod t = Option.value t.updated ~default:t.date
let meta t = t.meta
let body t = t.body
let is_published ~today t = (not t.draft) && Date.compare t.date today <= 0

let compare a b =
  match Date.compare b.date a.date with
  | 0 -> String.compare a.slug b.slug
  | c -> c
