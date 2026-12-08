let escape s =
  let b = Buffer.create (String.length s) in
  String.iter
    (function
      | '&' -> Buffer.add_string b "&amp;"
      | '<' -> Buffer.add_string b "&lt;"
      | '>' -> Buffer.add_string b "&gt;"
      | '"' -> Buffer.add_string b "&quot;"
      | '\'' -> Buffer.add_string b "&apos;"
      | c -> Buffer.add_char b c)
    s;
  Buffer.contents b

let cdata s =
  let b = Buffer.create (String.length s + 12) in
  Buffer.add_string b "<![CDATA[";
  let n = String.length s in
  let rec go i =
    if i < n then
      if i + 2 < n && s.[i] = ']' && s.[i + 1] = ']' && s.[i + 2] = '>' then (
        (* "]]>" would end the section: close it after "]]" and open a new one
           for ">". *)
        Buffer.add_string b "]]]]><![CDATA[>";
        go (i + 3))
      else (
        Buffer.add_char b s.[i];
        go (i + 1))
  in
  go 0;
  Buffer.add_string b "]]>";
  Buffer.contents b
