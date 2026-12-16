type entry = { title : string; url : string; description : string option }
type section = { name : string; entries : entry list }

let entry ?description ~title url = { title; url; description }
let section name entries = { name; entries }
let optional entries = section "Optional" entries

let one_line s =
  String.map (function '\n' | '\r' -> ' ' | c -> c) s |> String.trim

let escape s =
  let b = Buffer.create (String.length s) in
  String.iter
    (fun c ->
      (match c with '\\' | '[' | ']' -> Buffer.add_char b '\\' | _ -> ());
      Buffer.add_char b c)
    s;
  Buffer.contents b

let line e =
  let link = Printf.sprintf "- [%s](%s)" (escape (one_line e.title)) e.url in
  match e.description with None -> link | Some d -> link ^ ": " ^ one_line d

let to_string ?summary ?(details = []) ~title sections =
  let summary =
    match summary with None -> [] | Some s -> [ "> " ^ one_line s ]
  in
  let sections =
    List.filter_map
      (fun s ->
        match s.entries with
        | [] -> None
        | es ->
            Some
              ("## " ^ s.name ^ "\n\n" ^ String.concat "\n" (List.map line es)))
      sections
  in
  String.concat "\n\n"
    ((("# " ^ one_line title) :: summary) @ details @ sections)
  ^ "\n"
