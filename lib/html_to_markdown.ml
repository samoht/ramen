open Soup

(* What a reader of the text never sees: scripts, drawings, form controls and
   the navigation around the content. *)
let skipped =
  [
    "script";
    "style";
    "svg";
    "noscript";
    "template";
    "form";
    "button";
    "input";
    "select";
    "textarea";
    "nav";
  ]

let headings = [ "h1"; "h2"; "h3"; "h4"; "h5"; "h6" ]

let block_names =
  headings
  @ [
      "address";
      "article";
      "aside";
      "blockquote";
      "details";
      "div";
      "figcaption";
      "figure";
      "footer";
      "header";
      "hr";
      "iframe";
      "li";
      "main";
      "ol";
      "p";
      "pre";
      "section";
      "summary";
      "table";
      "ul";
    ]

(* An element shown on small screens only repeats, in another layout, what the
   page shows on large ones. *)
let small_screens_only el =
  List.exists (String.ends_with ~suffix:":hidden") (classes el)

(* [data-nosnippet] marks what is the same on every page, such as the newsletter
   form under a post: search engines keep it out of their snippets, and it is
   not part of what the page says. *)
let hidden el =
  List.mem (name el) skipped
  || attribute "aria-hidden" el = Some "true"
  || has_attribute "hidden" el
  || has_attribute "data-nosnippet" el
  || small_screens_only el

let is_infix ~affix s =
  let n = String.length affix and m = String.length s in
  let rec go i = i + n <= m && (String.sub s i n = affix || go (i + 1)) in
  go 0

let drop n s =
  let n = min n (String.length s) in
  String.sub s n (String.length s - n)

let is_space = function ' ' | '\n' | '\t' | '\r' -> true | _ -> false

(* Runs of white space become one space, as a browser shows them. *)
let collapse s =
  let b = Buffer.create (String.length s) in
  let space = ref false in
  String.iter
    (fun c ->
      if is_space c then space := true
      else (
        if !space then Buffer.add_char b ' ';
        space := false;
        Buffer.add_char b c))
    s;
  if !space then Buffer.add_char b ' ';
  Buffer.contents b

(* Text that would read as Markdown syntax gets a backslash, by turndown's
   rules: the marks of emphasis, code and links anywhere, and what would start a
   block (a list item, a heading, a quote, a fence, a setext underline) at the
   start of the text. An underscore between two letters or digits is left alone,
   as in [js_of_ocaml]: CommonMark never reads it as emphasis, and a reader
   copying the name would copy the backslash. *)
let escape s =
  let n = String.length s in
  let b = Buffer.create (n + 8) in
  let alnum i =
    i >= 0 && i < n
    &&
    match s.[i] with
    | 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' -> true
    | _ -> false
  in
  String.iteri
    (fun i c ->
      (match c with
      | '_' when alnum (i - 1) && alnum (i + 1) -> ()
      | '\\' | '*' | '_' | '`' | '[' | ']' -> Buffer.add_char b '\\'
      | _ -> ());
      Buffer.add_char b c)
    s;
  let s = Buffer.contents b in
  let n = String.length s in
  let starts prefix = String.starts_with ~prefix s in
  let run c =
    let rec go i = if i < n && s.[i] = c then go (i + 1) else i in
    go 0
  in
  let digits =
    let rec go i =
      if i < n && s.[i] >= '0' && s.[i] <= '9' then go (i + 1) else i
    in
    go 0
  in
  let hashes = run '#' in
  if starts "-" || starts "+ " || starts "=" || starts ">" || starts "~~~" then
    "\\" ^ s
  else if hashes >= 1 && hashes <= 6 && hashes < n && s.[hashes] = ' ' then
    "\\" ^ s
  else if
    digits > 0 && digits + 1 < n && s.[digits] = '.' && s.[digits + 1] = ' '
  then String.sub s 0 digits ^ "\\" ^ String.sub s digits (n - digits)
  else s

(* Code is literal: its delimiter is a backtick, or two with a space inside when
   the code holds one. *)
let code s = if String.contains s '`' then "`` " ^ s ^ " ``" else "`" ^ s ^ "`"

let absolute ~base url =
  let n = String.length url in
  if n > 0 && url.[0] = '/' && not (n > 1 && url.[1] = '/') then base ^ url
  else url

let has names el =
  descendants el |> elements |> to_list
  |> List.exists (fun e -> List.mem (name e) names && not (hidden e))

(* A link is part of a sentence unless it wraps a heading, as a card does. *)
let is_block el =
  match name el with
  | "a" -> has headings el
  | n -> List.mem n block_names || has block_names el

let is_link el = name el = "a" && has_attribute "href" el

(* [nodes] are links and nothing else, as in a row of faces or of buttons: they
   read as a list, so commas go between them. *)
let only_links nodes =
  let links, others =
    List.partition
      (fun n -> match element n with Some e -> is_link e | None -> false)
      nodes
  in
  List.length links > 1
  && List.for_all
       (fun n ->
         match element n with
         | Some e -> hidden e
         | None -> String.trim (String.concat "" (texts n)) = "")
       others

(* An image is content when the text around it shows it, as in a post; the
   others are decoration. Inside a link, its description is the link's text. *)
let image ~base ~in_link el =
  let alt = Option.value (attribute "alt" el) ~default:"" in
  let shown =
    match parent el with
    | Some p -> List.mem (name p) [ "p"; "figure" ]
    | None -> false
  in
  match attribute "src" el with
  | _ when in_link -> escape alt
  | Some src when alt <> "" && shown ->
      Printf.sprintf "![%s](%s)" (escape alt) (absolute ~base src)
  | _ -> ""

let rec inline ~base ~in_link node =
  match element node with
  | None -> escape (collapse (String.concat "" (texts node)))
  | Some el when hidden el -> ""
  | Some el -> (
      (* What assistive technology reads for [el]: its label when it has one,
         and its content otherwise. A person's account stands for their name. *)
      let text ~in_link =
        match (attribute "data-handle" el, attribute "aria-label" el) with
        | Some h, _ -> escape ("@" ^ h)
        | None, Some l -> escape l
        | None, None -> (
            let t = inlines ~base ~in_link (children el |> to_list) in
            match (String.trim t, attribute "title" el) with
            | "", Some title -> escape title
            | _ -> t)
      in
      let wrap mark =
        match String.trim (text ~in_link) with "" -> "" | t -> mark ^ t ^ mark
      in
      match name el with
      | "br" -> " "
      | "strong" | "b" -> wrap "**"
      | "em" | "i" -> wrap "*"
      | "code" -> (
          match String.trim (collapse (String.concat "" (texts el))) with
          | "" -> ""
          | t -> code t)
      | "img" -> image ~base ~in_link el
      | "a" -> (
          let t = String.trim (text ~in_link:true) in
          match attribute "href" el with
          | Some href when t <> "" ->
              Printf.sprintf "[%s](%s)" t (absolute ~base href)
          | _ -> t)
      | _ -> text ~in_link)

and inlines ~base ~in_link nodes =
  let parts = List.map (inline ~base ~in_link) nodes in
  if only_links nodes then
    String.concat ", " (List.filter (fun p -> String.trim p <> "") parts)
  else String.concat "" parts

let paragraph ~base nodes =
  match String.trim (collapse (inlines ~base ~in_link:false nodes)) with
  | "" -> []
  | t -> [ t ]

let text ~base el =
  String.trim (collapse (inlines ~base ~in_link:false (children el |> to_list)))

let indent prefix s =
  String.split_on_char '\n' s
  |> List.map (fun l -> if l = "" then l else prefix ^ l)
  |> String.concat "\n"

(* The language of a code block: a [data-language] attribute, or a [language-…]
   class, on the block or on the [code] inside it. Highlighted code has neither,
   and names its language in the classes of its tokens, as in
   [ocaml-keyword]. *)
let language el =
  let of_element e =
    match attribute "data-language" e with
    | Some l -> Some l
    | None ->
        List.find_map
          (fun c ->
            let p = "language-" in
            if String.starts_with ~prefix:p c then
              Some
                (String.sub c (String.length p)
                   (String.length c - String.length p))
            else None)
          (classes e)
  in
  let of_tokens () =
    match el $? "span[class]" with
    | None -> ""
    | Some token -> (
        match
          List.filter_map
            (fun c ->
              String.index_opt c '-' |> Option.map (fun i -> String.sub c 0 i))
            (classes token)
        with
        | l :: _ -> l
        | [] -> "")
  in
  match (of_element el, Option.bind (el $? "code") of_element) with
  | Some l, _ | None, Some l -> l
  | None, None -> of_tokens ()

let fence el =
  let code = String.concat "" (texts el) in
  let ticks = if is_infix ~affix:"```" code then "````" else "```" in
  let code = if String.ends_with ~suffix:"\n" code then code else code ^ "\n" in
  Printf.sprintf "%s%s\n%s%s" ticks (language el) code ticks

let table ~base el =
  let cell c = String.concat "\\|" (String.split_on_char '|' (text ~base c)) in
  let rows =
    el $$ "tr" |> to_list
    |> List.map (fun tr ->
        children tr |> elements |> to_list
        |> List.filter (fun c -> List.mem (name c) [ "th"; "td" ])
        |> List.map cell)
    |> List.filter (fun r -> r <> [])
  in
  let line cells = "| " ^ String.concat " | " cells ^ " |" in
  match rows with
  | [] -> []
  | header :: rest ->
      let rule = line (List.map (fun _ -> "---") header) in
      [ String.concat "\n" (line header :: rule :: List.map line rest) ]

(* [link] is the address of an enclosing link that wraps blocks, such as a card:
   its first heading carries the link. *)
let rec block ~base ~link el =
  match name el with
  | ("h1" | "h2" | "h3" | "h4" | "h5" | "h6") as h -> (
      match text ~base el with
      | "" -> []
      | t ->
          let t =
            match !link with
            | Some href when not (is_infix ~affix:"](" t) ->
                link := None;
                Printf.sprintf "[%s](%s)" t href
            | _ -> t
          in
          let level = Char.code h.[1] - Char.code '0' in
          [ String.make level '#' ^ " " ^ t ])
  | "pre" -> [ fence el ]
  | "hr" -> [ "---" ]
  | "table" -> table ~base el
  | "iframe" -> (
      match attribute "src" el with
      | Some src ->
          let t =
            escape (Option.value (attribute "title" el) ~default:"Video")
          in
          [ Printf.sprintf "[%s](%s)" t (absolute ~base src) ]
      | None -> [])
  | "blockquote" -> (
      match String.concat "\n\n" (blocks ~base ~link el) with
      | "" -> []
      | quoted ->
          [
            String.split_on_char '\n' quoted
            |> List.map (fun l -> if l = "" then ">" else "> " ^ l)
            |> String.concat "\n";
          ])
  | ("ul" | "ol") as l -> (
      let item i li =
        let mark = if l = "ol" then Printf.sprintf "%d. " (i + 1) else "- " in
        let pad = String.make (String.length mark) ' ' in
        match blocks ~base ~link li with
        | [] -> None
        | bs ->
            let body = indent pad (String.concat "\n\n" bs) in
            Some (mark ^ drop (String.length pad) body)
      in
      let items =
        children el |> elements |> to_list
        |> List.filter (fun e -> name e = "li" && not (hidden e))
        |> List.mapi item |> List.filter_map Fun.id
      in
      match items with [] -> [] | is -> [ String.concat "\n" is ])
  | "a" ->
      link := Option.map (absolute ~base) (attribute "href" el);
      let bs = blocks ~base ~link el in
      link := None;
      bs
  | _ -> blocks ~base ~link el

(* The blocks of [el]: its block children in turn, with each run of inline
   content between them as one paragraph. *)
and blocks ~base ~link el =
  let flush run acc = List.rev_append (paragraph ~base (List.rev run)) acc in
  let run, acc =
    List.fold_left
      (fun (run, acc) n ->
        match element n with
        | Some e when hidden e -> (run, acc)
        | Some e when is_block e ->
            ([], List.rev_append (block ~base ~link e) (flush run acc))
        | _ -> (n :: run, acc))
      ([], [])
      (children el |> to_list)
  in
  List.rev (flush run acc)

let of_html ~base html =
  let soup = parse html in
  let content =
    match (soup $? "main", soup $? "body") with
    | Some root, _ | None, Some root -> blocks ~base ~link:(ref None) root
    | None, None -> paragraph ~base (children soup |> to_list)
  in
  String.concat "\n\n" content ^ "\n"
