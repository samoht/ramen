let errors s =
  let errors = ref [] in
  let report (line, col) e =
    errors :=
      Printf.sprintf "%d:%d: %s" line col (Markup.Error.to_string e) :: !errors
  in
  Markup.string s |> Markup.parse_xml ~report |> Markup.signals |> Markup.drain;
  List.rev !errors

let well_formed s = Alcotest.(check (list string)) "XML errors" [] (errors s)

let texts ~element s =
  let _, acc =
    Markup.string s |> Markup.parse_xml |> Markup.signals
    |> Markup.fold
         (fun (depth, acc) signal ->
           match signal with
           | `Start_element ((_, name), _) when name = element ->
               (depth + 1, "" :: acc)
           | `Start_element _ when depth > 0 -> (depth + 1, acc)
           | `End_element when depth > 0 -> (depth - 1, acc)
           | `Text t when depth > 0 -> (
               match acc with
               | cur :: rest -> (depth, (cur ^ String.concat "" t) :: rest)
               | [] -> (depth, acc))
           | _ -> (depth, acc))
         (0, [])
  in
  List.rev acc
