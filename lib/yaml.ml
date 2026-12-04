type t = [ `Null | `String of string | `A of t list | `O of (string * t) list ]

exception Error of int * string

(* [i] is a 0-based line index. *)
let fail i fmt = Printf.ksprintf (fun s -> raise (Error (i, s))) fmt
let is_space c = c = ' ' || c = '\t'
let blank l = String.for_all is_space l

let comment l =
  let t = String.trim l in
  t <> "" && t.[0] = '#'

let significant l = not (blank l || comment l)

let ltrim s =
  let n = String.length s in
  let rec go k = if k < n && is_space s.[k] then go (k + 1) else k in
  let k = go 0 in
  String.sub s k (n - k)

let rtrim s =
  let rec go k = if k > 0 && is_space s.[k - 1] then go (k - 1) else k in
  String.sub s 0 (go (String.length s))

let from l col = String.sub l col (String.length l - col)

let spaces l =
  let n = String.length l in
  let rec go k = if k < n && l.[k] = ' ' then go (k + 1) else k in
  go 0

type st = { lines : string array; mutable pos : int }

let len st = Array.length st.lines

(* The indentation of a significant line. *)
let indent st i =
  let l = st.lines.(i) in
  let k = spaces l in
  if k < String.length l && l.[k] = '\t' then fail i "a tab in indentation";
  k

let rec next st i =
  if i >= len st then None
  else if significant st.lines.(i) then Some i
  else next st (i + 1)

let is_seq text =
  text = "-" || (String.length text >= 2 && text.[0] = '-' && text.[1] = ' ')

(* The text before a comment, without trailing blanks. *)
let cut_comment s =
  let n = String.length s in
  let rec go k =
    if k >= n then s
    else if s.[k] = '#' && (k = 0 || is_space s.[k - 1]) then String.sub s 0 k
    else go (k + 1)
  in
  rtrim (go 0)

let starts_scalar = function
  | '"' | '\'' | '[' | '{' | '|' | '>' | '&' | '*' | '!' | '%' | '@' | '`' | '#'
    ->
      true
  | _ -> false

(* [key text] is [Some (k, rest)] if [text] is [k: rest]. *)
let key text =
  let n = String.length text in
  if n = 0 || starts_scalar text.[0] || is_seq text then None
  else
    let rec go k =
      if k >= n then None
      else if text.[k] = '#' && k > 0 && is_space text.[k - 1] then None
      else if text.[k] = ':' && (k + 1 = n || is_space text.[k + 1]) then
        Some (rtrim (String.sub text 0 k), ltrim (from text (k + 1)))
      else go (k + 1)
    in
    go 0

let check_plain i s =
  let n = String.length s in
  let rec go k =
    if k >= n then ()
    else if s.[k] = ':' && (k + 1 = n || is_space s.[k + 1]) then
      fail i "a plain value cannot contain %S; quote it" ": "
    else go (k + 1)
  in
  go 0

(* Join the lines of a multi-line scalar: one line break is a space, [k] blank
   lines are [k] newlines. *)
let fold pieces =
  let b = Buffer.create 64 in
  List.iteri
    (fun idx (blanks, s) ->
      if idx > 0 then
        if blanks = 0 then Buffer.add_char b ' '
        else Buffer.add_string b (String.make blanks '\n');
      Buffer.add_string b s)
    pieces;
  Buffer.contents b

(* Lines [j..] that continue a scalar whose parent is at column [parent]. *)
let continues st ~parent j = j < len st && spaces st.lines.(j) > parent

let plain st ~parent i first =
  let text = cut_comment first in
  check_plain i text;
  let closed = String.length text < String.length (rtrim first) in
  let rec more j blanks acc =
    if closed || j >= len st then (j, acc)
    else
      let l = st.lines.(j) in
      if blank l then more (j + 1) (blanks + 1) acc
      else if comment l || not (continues st ~parent j) then (j, acc)
      else
        let t = String.trim l in
        let c = cut_comment t in
        check_plain j c;
        let acc = (blanks, c) :: acc in
        if String.length c < String.length t then (j + 1, acc)
        else more (j + 1) 0 acc
  in
  let j, acc = more (i + 1) 0 [ (0, text) ] in
  (* Trailing blank lines belong to no scalar. *)
  let last = ref (j - 1) in
  while !last > i && blank st.lines.(!last) do
    decr last
  done;
  st.pos <- !last + 1;
  `String (fold (List.rev acc))

let hex i s =
  match int_of_string_opt ("0x" ^ s) with
  | Some n -> n
  | None -> fail i "invalid escape \\%s" s

(* Decode a double-quoted segment [s.[a..b)]. *)
let decode_double i s a b =
  let buf = Buffer.create (b - a) in
  let rec go k =
    if k >= b then ()
    else if s.[k] <> '\\' then (
      Buffer.add_char buf s.[k];
      go (k + 1))
    else if k + 1 >= b then fail i "a backslash at the end of a string"
    else
      let c = s.[k + 1] in
      let simple ch =
        Buffer.add_char buf ch;
        go (k + 2)
      in
      let unicode width =
        if k + 2 + width > b then fail i "a truncated \\%c escape" c;
        let n = hex i (String.sub s (k + 2) width) in
        (match Uchar.of_int n with
        | u -> Buffer.add_utf_8_uchar buf u
        | exception Invalid_argument _ ->
            fail i "\\%c escape is not a character" c);
        go (k + 2 + width)
      in
      match c with
      | '"' | '\\' | '/' | ' ' -> simple c
      | '0' -> simple '\000'
      | 'a' -> simple '\007'
      | 'b' -> simple '\b'
      | 't' | '\t' -> simple '\t'
      | 'n' -> simple '\n'
      | 'v' -> simple '\011'
      | 'f' -> simple '\012'
      | 'r' -> simple '\r'
      | 'e' -> simple '\027'
      | 'x' -> unicode 2
      | 'u' -> unicode 4
      | 'U' -> unicode 8
      | _ -> fail i "unsupported escape \\%c" c
  in
  go a;
  Buffer.contents buf

let decode_single s a b =
  let buf = Buffer.create (b - a) in
  let rec go k =
    if k >= b then ()
    else if s.[k] = '\'' then (
      Buffer.add_char buf '\'';
      go (k + 2))
    else (
      Buffer.add_char buf s.[k];
      go (k + 1))
  in
  go a;
  Buffer.contents buf

(* The index of the closing quote of a string that starts before [a]. *)
let closing ~double s a =
  let n = String.length s in
  let rec go k =
    if k >= n then None
    else if double && s.[k] = '\\' then go (k + 2)
    else if s.[k] = if double then '"' else '\'' then
      if (not double) && k + 1 < n && s.[k + 1] = '\'' then go (k + 2)
      else Some k
    else go (k + 1)
  in
  go a

let decode ~double i s a b =
  if double then decode_double i s a b else decode_single s a b

let after_value i rest =
  let r = String.trim rest in
  if r <> "" && r.[0] <> '#' then fail i "unexpected %S after a value" r

let quoted st ~parent i first =
  let double = first.[0] = '"' in
  let buf = Buffer.create 64 in
  (* [glue] is how this line joins the previous one. *)
  let rec line j s a glue =
    Buffer.add_string buf glue;
    match closing ~double s a with
    | Some q ->
        Buffer.add_string buf (decode ~double j s a q);
        after_value j (from s (q + 1));
        st.pos <- j + 1
    | None ->
        let s' = rtrim s in
        let escaped_eol =
          double
          && String.length s' > a
          && s'.[String.length s' - 1] = '\\'
          &&
          let rec odd k c =
            if k >= a && s'.[k] = '\\' then odd (k - 1) (c + 1) else c mod 2 = 1
          in
          odd (String.length s' - 1) 0
        in
        let b =
          if escaped_eol then String.length s' - 1 else String.length s'
        in
        Buffer.add_string buf (decode ~double j s' a b);
        let rec skip k blanks =
          if k >= len st then fail i "the quoted string is not closed"
          else if blank st.lines.(k) then skip (k + 1) (blanks + 1)
          else if spaces st.lines.(k) < max parent 0 then
            fail k "the quoted string from line %d is not closed" (i + 1)
          else (k, blanks)
        in
        let k, blanks = skip (j + 1) 0 in
        let glue =
          if blanks > 0 then String.make blanks '\n'
          else if escaped_eol then ""
          else " "
        in
        line k (ltrim st.lines.(k)) 0 glue
  in
  line i first 1 "";
  `String (Buffer.contents buf)

(* A flow list of scalars, [[a, "b"]], or a flow mapping of scalars, [{k: v, k:
   "w"}], on one or more lines. *)
let flow st ~parent i first =
  let close = if first.[0] = '[' then ']' else '}' in
  let what = if close = ']' then "list" else "mapping" in
  let has_close s =
    let n = String.length s in
    let rec go k q =
      if k >= n then false
      else
        match (q, s.[k]) with
        | None, c when c = close -> true
        | None, (('"' | '\'') as c) -> go (k + 1) (Some c)
        | Some '"', '\\' -> go (k + 2) q
        | Some c, d when c = d -> go (k + 1) None
        | _ -> go (k + 1) q
    in
    go 0 None
  in
  let rec gather j s =
    if has_close s then (j, s)
    else
      match next st (j + 1) with
      | Some k when continues st ~parent k ->
          gather k (s ^ " " ^ String.trim st.lines.(k))
      | _ -> fail i "the %s is not closed" what
  in
  let j, s = gather i first in
  let n = String.length s in
  let rec skip k = if k < n && is_space s.[k] then skip (k + 1) else k in
  (* A scalar starting at [k], and the index after it. A plain scalar ends at a
     comma, at the closing bracket, or, for a key, at [": "]. *)
  let scalar ~is_key k =
    match s.[k] with
    | ('"' | '\'') as c -> (
        let double = c = '"' in
        match closing ~double s (k + 1) with
        | None -> fail i "the quoted string is not closed"
        | Some q -> (decode ~double i s (k + 1) q, q + 1))
    | '[' | '{' -> fail i "nested lists and mappings in a flow %s" what
    | ',' -> fail i "an empty item in a flow %s" what
    | _ ->
        let colon e =
          s.[e] = ':'
          && (e + 1 >= n
             || is_space s.[e + 1]
             || s.[e + 1] = ','
             || s.[e + 1] = close)
        in
        let rec stop e =
          if e >= n || s.[e] = ',' || s.[e] = close || (is_key && colon e) then
            e
          else stop (e + 1)
        in
        let e = stop k in
        let v = rtrim (String.sub s k (e - k)) in
        if starts_scalar v.[0] then fail i "unsupported item %S" v;
        check_plain i v;
        (v, e)
  in
  let rec items k acc =
    let k = skip k in
    if k >= n then fail i "the %s is not closed" what
    else if s.[k] = close then (List.rev acc, k + 1)
    else
      let item, k =
        if close = ']' then
          let v, k = scalar ~is_key:false k in
          (("", `String v), k)
        else
          let key, k = scalar ~is_key:true k in
          let k = skip k in
          if k >= n || s.[k] <> ':' then fail i "expected : after %S" key;
          let k = skip (k + 1) in
          if k < n && (s.[k] = ',' || s.[k] = close) then ((key, `Null), k)
          else
            let v, k = scalar ~is_key:false k in
            ((key, `String v), k)
      in
      if close = '}' && List.mem_assoc (fst item) acc then
        fail i "duplicate key %S" (fst item);
      let acc = item :: acc in
      let k = skip k in
      if k >= n then fail i "the %s is not closed" what
      else if s.[k] = ',' then items (k + 1) acc
      else if s.[k] = close then (List.rev acc, k + 1)
      else fail i "expected , or %c in a %s" close what
  in
  let l, k = items 1 [] in
  after_value j (from s k);
  st.pos <- j + 1;
  if close = ']' then `A (List.map snd l) else `O l

let block_scalar st ~parent i header =
  let literal = header.[0] = '|' in
  let rest = from header 1 in
  let chomp, rest =
    if rest <> "" && (rest.[0] = '-' || rest.[0] = '+') then
      (rest.[0], from rest 1)
    else (' ', rest)
  in
  if rest <> "" && rest.[0] >= '0' && rest.[0] <= '9' then
    fail i "indentation indicators are not supported";
  after_value i rest;
  (* The content indentation is that of the first non-blank line. *)
  let rec first j =
    if j < len st && blank st.lines.(j) then first (j + 1) else j
  in
  let f = first (i + 1) in
  let ci = if f < len st then spaces st.lines.(f) else 0 in
  let content =
    if f >= len st || ci <= parent then (
      st.pos <- i + 1;
      [])
    else
      let rec collect j acc =
        if j >= len st then (j, acc)
        else
          let l = st.lines.(j) in
          if blank l then
            collect (j + 1)
              ((if String.length l > ci then from l ci else "") :: acc)
          else if spaces l < ci then (j, acc)
          else collect (j + 1) (from l ci :: acc)
      in
      let j, acc = collect (i + 1) [] in
      st.pos <- j;
      List.rev acc
  in
  (* Split off trailing empty lines. *)
  let rec trailing n = function
    | "" :: rest -> trailing (n + 1) rest
    | l -> (n, List.rev l)
  in
  let t, body = trailing 0 (List.rev content) in
  let text =
    if literal then String.concat "\n" body
    else
      let more l = l <> "" && is_space l.[0] in
      let b = Buffer.create 64 in
      let rec go prev blanks = function
        | [] -> ()
        | "" :: rest -> go prev (blanks + 1) rest
        | l :: rest ->
            (match prev with
            | None -> Buffer.add_string b (String.make blanks '\n')
            | Some p ->
                if more p || more l then
                  Buffer.add_string b (String.make (blanks + 1) '\n')
                else if blanks = 0 then Buffer.add_char b ' '
                else Buffer.add_string b (String.make blanks '\n'));
            Buffer.add_string b l;
            go (Some l) 0 rest
      in
      go None 0 body;
      Buffer.contents b
  in
  let text =
    match (chomp, body) with
    | _, [] -> if chomp = '+' then String.make t '\n' else ""
    | '-', _ -> text
    | '+', _ -> text ^ "\n" ^ String.make t '\n'
    | _ -> text ^ "\n"
  in
  `String text

let scalar st ~parent i text =
  match text.[0] with
  | '"' | '\'' -> quoted st ~parent i text
  | '[' | '{' -> flow st ~parent i text
  | '|' | '>' -> block_scalar st ~parent i text
  | '&' | '*' -> fail i "anchors and aliases are not supported"
  | '!' -> fail i "tags are not supported"
  | '%' | '@' | '`' | ',' | ']' | '}' ->
      fail i "a plain value cannot start with %C; quote it" text.[0]
  | '?' when String.length text = 1 || is_space text.[1] ->
      fail i "complex keys are not supported"
  | '-' when is_seq text -> fail i "a list cannot start on the line of a key"
  | _ -> plain st ~parent i text

(* The node that starts on line [i] at column [col]. Scalar continuation lines
   are indented more than [parent]. *)
let rec block st ~parent i col =
  let text = from st.lines.(i) col in
  if is_seq text then seq st i col
  else
    match key text with
    | Some _ -> map st i col
    | None -> scalar st ~parent i text

(* The value of a key, or of a list item, with nothing after the indicator. Only
   a key's value can be a list at the key's own column. *)
and nested ?(key = false) st ~parent i =
  match next st (i + 1) with
  | None ->
      st.pos <- len st;
      `Null
  | Some j ->
      let ind = indent st j in
      if ind > parent then block st ~parent j ind
      else if key && ind = parent && is_seq (from st.lines.(j) ind) then
        seq st j ind
      else (
        st.pos <- j;
        `Null)

and map st i col =
  let rec loop i acc =
    let text = from st.lines.(i) col in
    match key text with
    | None -> fail i "expected a key"
    | Some (k, rest) -> (
        if k = "" then fail i "an empty key";
        if List.mem_assoc k acc then fail i "duplicate key %S" k;
        let v =
          if rest = "" || rest.[0] = '#' then nested ~key:true st ~parent:col i
          else scalar st ~parent:col i rest
        in
        let acc = (k, v) :: acc in
        let finish j =
          st.pos <- j;
          `O (List.rev acc)
        in
        match next st st.pos with
        | None -> finish (len st)
        | Some j ->
            let ind = indent st j in
            if ind > col then fail j "unexpected indentation"
            else if ind < col then finish j
            else if is_seq (from st.lines.(j) ind) then finish j
            else loop j acc)
  in
  loop i []

and seq st i col =
  let rec loop i acc =
    let l = st.lines.(i) in
    let n = String.length l in
    let rec skip k = if k < n && l.[k] = ' ' then skip (k + 1) else k in
    let k = skip (col + 1) in
    let v =
      if k >= n || l.[k] = '#' then nested st ~parent:col i
      else (
        st.lines.(i) <- String.make k ' ' ^ from l k;
        block st ~parent:col i k)
    in
    let acc = v :: acc in
    match next st st.pos with
    | None ->
        st.pos <- len st;
        `A (List.rev acc)
    | Some j ->
        let ind = indent st j in
        if ind > col then fail j "unexpected indentation"
        else if ind = col && is_seq (from st.lines.(j) ind) then loop j acc
        else (
          st.pos <- j;
          `A (List.rev acc))
  in
  loop i []

let lines s =
  String.split_on_char '\n' s
  |> List.map (fun l ->
      let n = String.length l in
      if n > 0 && l.[n - 1] = '\r' then String.sub l 0 (n - 1) else l)
  |> Array.of_list

let is_marker l =
  let m p =
    String.length l >= 3
    && String.sub l 0 3 = p
    && (String.length l = 3 || is_space l.[3])
  in
  m "---" || m "..."

let of_string ?(line = 1) s =
  let st = { lines = lines s; pos = 0 } in
  try
    Array.iteri
      (fun i l -> if is_marker l then fail i "several documents in one stream")
      st.lines;
    match next st 0 with
    | None -> Ok `Null
    | Some i -> (
        let v = block st ~parent:(-1) i (indent st i) in
        match next st st.pos with
        | None -> Ok v
        | Some j -> fail j "unexpected content")
  with Error (i, m) ->
    Error (`Msg (Printf.sprintf "line %d: %s" (i + line) m))

let rec equal (a : t) (b : t) =
  match (a, b) with
  | `Null, `Null -> true
  | `String a, `String b -> String.equal a b
  | `A a, `A b -> List.equal equal a b
  | `O a, `O b ->
      List.equal (fun (k, v) (k', v') -> String.equal k k' && equal v v') a b
  | _ -> false

let rec pp ppf = function
  | `Null -> Format.pp_print_string ppf "null"
  | `String s -> Format.fprintf ppf "%S" s
  | `A l ->
      Format.fprintf ppf "@[<hov 1>[%a]@]"
        (Format.pp_print_list
           ~pp_sep:(fun ppf () -> Format.fprintf ppf ",@ ")
           pp)
        l
  | `O l ->
      Format.fprintf ppf "@[<hov 1>{%a}@]"
        (Format.pp_print_list
           ~pp_sep:(fun ppf () -> Format.fprintf ppf ",@ ")
           (fun ppf (k, v) -> Format.fprintf ppf "@[<hov 2>%S:@ %a@]" k pp v))
        l
