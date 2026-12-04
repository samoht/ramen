type t = { y : int; m : int; d : int }

let error fmt = Printf.ksprintf (fun s -> Error (`Msg s)) fmt
let to_string { y; m; d } = Printf.sprintf "%04d-%02d-%02d" y m d

let v y m d =
  match Ptime.of_date (y, m, d) with
  | Some _ -> Ok { y; m; d }
  | None -> error "%04d-%02d-%02d is not a day" y m d

let of_string s =
  let digits i n =
    let rec go acc k =
      if k = n then Some acc
      else
        match s.[i + k] with
        | '0' .. '9' as c ->
            go ((acc * 10) + Char.code c - Char.code '0') (k + 1)
        | _ -> None
    in
    go 0 0
  in
  if String.length s <> 10 || s.[4] <> '-' || s.[7] <> '-' then
    error "%S is not a date of the form YYYY-MM-DD" s
  else
    match (digits 0 4, digits 5 2, digits 8 2) with
    | Some y, Some m, Some d -> v y m d
    | _ -> error "%S is not a date of the form YYYY-MM-DD" s

let weekday t =
  match Ptime.of_date (t.y, t.m, t.d) with
  | None -> assert false (* [t] was checked when it was made *)
  | Some p -> (
      match Ptime.weekday p with
      | `Mon -> "Mon"
      | `Tue -> "Tue"
      | `Wed -> "Wed"
      | `Thu -> "Thu"
      | `Fri -> "Fri"
      | `Sat -> "Sat"
      | `Sun -> "Sun")

let months =
  [|
    "Jan";
    "Feb";
    "Mar";
    "Apr";
    "May";
    "Jun";
    "Jul";
    "Aug";
    "Sep";
    "Oct";
    "Nov";
    "Dec";
  |]

let to_rfc822 t =
  Printf.sprintf "%s, %02d %s %04d 00:00:00 GMT" (weekday t) t.d
    months.(t.m - 1)
    t.y

let compare a b =
  match Int.compare a.y b.y with
  | 0 -> ( match Int.compare a.m b.m with 0 -> Int.compare a.d b.d | c -> c)
  | c -> c

let equal a b = compare a b = 0
let pp ppf t = Format.pp_print_string ppf (to_string t)
