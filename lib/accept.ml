(* The quality of [media] in one range of an Accept header, if the range names
   it. *)
let range media r =
  match List.map String.trim (String.split_on_char ';' r) with
  | m :: params when String.lowercase_ascii m = media ->
      let q =
        List.find_map
          (fun p ->
            match String.split_on_char '=' p with
            | [ q; v ] when String.trim q = "q" ->
                float_of_string_opt (String.trim v)
            | _ -> None)
          params
      in
      let q = Option.value q ~default:1. in
      Some (int_of_float (1000. *. Float.min 1. (Float.max 0. q)))
  | _ -> None

let quality headers media =
  List.concat_map (String.split_on_char ',') headers
  |> List.filter_map (range media)
  |> List.fold_left max 0

let prefers_markdown headers =
  let md = quality headers "text/markdown" in
  md > 0 && md >= quality headers "text/html"
