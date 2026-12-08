(* Ramen.Yaml returns every scalar as text; the yaml library resolves some to
   booleans, numbers and null. Those count as equal when the text is one the
   library would have resolved to that value. *)
let rec same (a : Ramen.Yaml.t) (b : Yaml.value) =
  match (a, b) with
  | `Null, `Null -> true
  | `String s, `Null -> List.mem s [ "null"; "Null"; "NULL"; "~" ]
  | `String s, `String t -> String.equal s t
  | `String s, `Bool b ->
      List.mem (String.lowercase_ascii s)
        (if b then [ "true"; "yes"; "on" ] else [ "false"; "no"; "off" ])
  | `String s, `Float f -> (
      match float_of_string_opt s with
      | Some g -> Float.equal f g
      | None -> false)
  | `A l, `A m -> List.length l = List.length m && List.for_all2 same l m
  | `O l, `O m ->
      List.length l = List.length m
      && List.for_all2 (fun (k, v) (k', v') -> k = k' && same v v') l m
  | _ -> false

let header s =
  match String.split_on_char '\n' s with
  | first :: rest when String.trim first = "---" ->
      let rec go acc = function
        | [] -> None
        | l :: _ when String.trim l = "---" ->
            Some (String.concat "\n" (List.rev acc))
        | l :: ls -> go (l :: acc) ls
      in
      go [] rest
  | _ -> None

let read file = In_channel.with_open_bin file In_channel.input_all

let () =
  let files = List.tl (Array.to_list Sys.argv) in
  let bad = ref 0 and n = ref 0 in
  List.iter
    (fun file ->
      let text =
        if Filename.check_suffix file ".md" then header (read file)
        else Some (read file)
      in
      match text with
      | None -> ()
      | Some text -> (
          incr n;
          match (Ramen.Yaml.of_string text, Yaml.of_string text) with
          | Ok a, Ok b when same a b -> ()
          | Ok a, Ok b ->
              incr bad;
              Fmt.pr "%s: different values@.  ramen: %a@.  yaml:  %a@." file
                Ramen.Yaml.pp a Yaml.pp b
          | Error (`Msg e), Ok _ ->
              incr bad;
              Fmt.pr "%s: ramen rejects it: %s@." file e
          | Ok _, Error (`Msg e) ->
              Fmt.pr "%s: only yaml rejects it: %s@." file e
          | Error (`Msg e), Error (`Msg f) ->
              Fmt.pr "%s: both reject it: %s / %s@." file e f))
    files;
  Fmt.pr "%d documents, %d differ@." !n !bad;
  if !bad > 0 then exit 1
