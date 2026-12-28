(* XML 1.0 allows tab, line feed, carriage return and the code points from
   U+0020 but the surrogates, U+FFFE and U+FFFF. *)
let allowed u =
  let c = Uchar.to_int u in
  c = 0x9 || c = 0xA || c = 0xD
  || (c >= 0x20 && c <= 0xD7FF)
  || (c >= 0xE000 && c <= 0xFFFD)
  || c >= 0x10000

(* Each character of [s] XML allows, in order; a malformed byte reads as
   U+FFFD. *)
let iter f s =
  let rec go i =
    if i < String.length s then (
      let d = String.get_utf_8_uchar s i in
      let u = Uchar.utf_decode_uchar d in
      if allowed u then f u;
      go (i + Uchar.utf_decode_length d))
  in
  go 0

let escape s =
  let b = Buffer.create (String.length s) in
  iter
    (fun u ->
      match Uchar.to_int u with
      | 0x26 -> Buffer.add_string b "&amp;"
      | 0x3C -> Buffer.add_string b "&lt;"
      | 0x3E -> Buffer.add_string b "&gt;"
      | 0x22 -> Buffer.add_string b "&quot;"
      | 0x27 -> Buffer.add_string b "&apos;"
      | _ -> Buffer.add_utf_8_uchar b u)
    s;
  Buffer.contents b

let cdata s =
  let b = Buffer.create (String.length s + 12) in
  Buffer.add_string b "<![CDATA[";
  let pending = ref 0 in
  iter
    (fun u ->
      (* "]]>" would end the section: close it after "]]" and open a new one for
         ">". *)
      if Uchar.to_int u = 0x3E && !pending >= 2 then
        Buffer.add_string b "]]><![CDATA[>"
      else Buffer.add_utf_8_uchar b u;
      pending := if Uchar.to_int u = 0x5D then !pending + 1 else 0)
    s;
  Buffer.add_string b "]]>";
  Buffer.contents b
