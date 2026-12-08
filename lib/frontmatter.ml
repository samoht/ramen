type t = (string * Yaml.t) list

let empty = []
let error fmt = Printf.ksprintf (fun s -> Error (`Msg s)) fmt
let ( let* ) = Result.bind

let of_yaml = function
  | `O fields -> Ok fields
  | `Null -> Ok empty
  | _ -> error "metadata is not a mapping"

let to_yaml t = `O t

(* A delimiter line is "---", possibly followed by blanks or a '\r'. *)
let is_delimiter s i j =
  let rec blank k =
    k >= j || match s.[k] with ' ' | '\t' | '\r' -> blank (k + 1) | _ -> false
  in
  j - i >= 3
  && s.[i] = '-'
  && s.[i + 1] = '-'
  && s.[i + 2] = '-'
  && blank (i + 3)

let line_end s i =
  match String.index_from_opt s i '\n' with
  | Some j -> j
  | None -> String.length s

let of_string s =
  let n = String.length s in
  let first = line_end s 0 in
  if not (is_delimiter s 0 first) then Ok (empty, s)
  else
    let rec closing i =
      if i >= n then None
      else
        let j = line_end s i in
        if is_delimiter s i j then Some (i, j) else closing (j + 1)
    in
    let start = first + 1 in
    match closing start with
    | None -> error "the metadata header starting with --- is not closed"
    | Some (i, j) ->
        let header = String.sub s start (i - start) in
        let body = if j >= n then "" else String.sub s (j + 1) (n - j - 1) in
        let* yaml =
          match Yaml.of_string ~line:2 header with
          | Ok v -> Ok v
          | Error (`Msg e) ->
              error "the metadata header is not valid YAML: %s" e
        in
        let* t = of_yaml yaml in
        Ok (t, body)

let keys t = List.map fst t
let find k t = List.assoc_opt k t

let kind = function
  | `Null -> "null"
  | `String _ -> "a string"
  | `A _ -> "a list"
  | `O _ -> "a mapping"

let expected k what v = error "%s: expected %s, got %s" k what (kind v)

let string k t =
  match find k t with
  | None | Some `Null -> Ok None
  | Some (`String s) -> Ok (Some s)
  | Some v -> expected k "a string" v

let non_empty l =
  List.filter_map
    (fun s -> match String.trim s with "" -> None | s -> Some s)
    l

let strings k t =
  match find k t with
  | None | Some `Null -> Ok []
  | Some (`String s) -> Ok (non_empty (String.split_on_char ',' s))
  | Some (`A l) ->
      let rec go acc = function
        | [] -> Ok (non_empty (List.rev acc))
        | `String s :: rest -> go (s :: acc) rest
        | v :: _ -> expected k "a list of strings" v
      in
      go [] l
  | Some v -> expected k "a list or a comma-separated string" v

let bool k t =
  match find k t with
  | None | Some `Null -> Ok None
  | Some (`String ("true" | "True" | "TRUE")) -> Ok (Some true)
  | Some (`String ("false" | "False" | "FALSE")) -> Ok (Some false)
  | Some (`String s) -> error "%s: expected true or false, got %S" k s
  | Some v -> expected k "true or false" v

let date k t =
  let* s = string k t in
  match s with
  | None -> Ok None
  | Some s -> (
      match Date.of_string s with
      | Ok d -> Ok (Some d)
      | Error (`Msg e) -> error "%s: %s" k e)
