module String_map = Map.Make (String)

let endpoint = "https://api.indexnow.org/indexnow"

let key_path ~key =
  if key = "" || String.contains key '/' then
    invalid_arg (Printf.sprintf "Indexnow.key_path: %S is not a key" key);
  "/" ^ key ^ ".txt"

let manifest_path = "/indexnow-manifest.json"

type entry = { digest : string; lastmod : Date.t option }
type manifest = entry String_map.t

let date_jsont =
  Jsont.of_of_string ~kind:"date" ~enc:Date.to_string (fun s ->
      Result.map_error (fun (`Msg e) -> e) (Date.of_string s))

let entry_jsont =
  let open Jsont.Object in
  map ~kind:"entry" (fun digest lastmod -> { digest; lastmod })
  |> mem "digest" Jsont.string ~enc:(fun e -> e.digest)
  |> opt_mem "lastmod" date_jsont ~enc:(fun e -> e.lastmod)
  |> finish

let manifest_jsont = Jsont.Object.as_string_map entry_jsont

(* A page is dated when its digest changes. Without the previous manifest no
   change can be dated, so none is: a wrong lastmod costs the trust of every
   other one. *)
let manifest ?previous ~today pages =
  List.fold_left
    (fun acc (url, content) ->
      if String_map.mem url acc then
        invalid_arg (Printf.sprintf "Indexnow.manifest: %S is listed twice" url);
      let digest = Digest.to_hex (Digest.string content) in
      let lastmod =
        match previous with
        | None -> None
        | Some previous -> (
            match String_map.find_opt url previous with
            | Some e when e.digest = digest -> e.lastmod
            | _ -> Some today)
      in
      String_map.add url { digest; lastmod } acc)
    String_map.empty pages

let manifest_to_string m =
  match Jsont_bytesrw.encode_string manifest_jsont m with
  | Ok s -> s
  | Error e -> invalid_arg ("Indexnow.manifest_to_string: " ^ e)

let manifest_of_string s = Jsont_bytesrw.decode_string manifest_jsont s
let urls m = List.map fst (String_map.bindings m)
let size m = String_map.cardinal m
let lastmod m url = Option.bind (String_map.find_opt url m) (fun e -> e.lastmod)

let changed ~previous current =
  let changed =
    String_map.fold
      (fun url e acc ->
        match String_map.find_opt url previous with
        | Some p when p.digest = e.digest -> acc
        | _ -> url :: acc)
      current []
  in
  let removed =
    String_map.fold
      (fun url _ acc -> if String_map.mem url current then acc else url :: acc)
      previous []
  in
  List.sort String.compare (List.rev_append changed removed)

type submission = {
  host : string;
  key : string;
  key_location : string;
  url_list : string list;
}

let submission_jsont =
  let open Jsont.Object in
  map ~kind:"submission" (fun host key key_location url_list ->
      { host; key; key_location; url_list })
  |> mem "host" Jsont.string ~enc:(fun s -> s.host)
  |> mem "key" Jsont.string ~enc:(fun s -> s.key)
  |> mem "keyLocation" Jsont.string ~enc:(fun s -> s.key_location)
  |> mem "urlList" (Jsont.list Jsont.string) ~enc:(fun s -> s.url_list)
  |> finish

let body ~host ~key urls =
  let key_location = Printf.sprintf "https://%s%s" host (key_path ~key) in
  let s = { host; key; key_location; url_list = urls } in
  match Jsont_bytesrw.encode_string submission_jsont s with
  | Ok s -> s
  | Error e -> invalid_arg ("Indexnow.body: " ^ e)

type state =
  | Waiting
  | Sending
  | Unchanged
  | Submitted
  | Refused
  | Failed
  | No_manifest

type status = {
  started : string;
  pages : int option;
  previous : int option;
  state : state;
  updated : string;
  http : string option;
  error : string option;
  urls : string list;
}

let state_jsont =
  Jsont.enum ~kind:"state"
    [
      ("waiting", Waiting);
      ("sending", Sending);
      ("unchanged", Unchanged);
      ("submitted", Submitted);
      ("refused", Refused);
      ("failed", Failed);
      ("no-manifest", No_manifest);
    ]

let status_jsont =
  let open Jsont.Object in
  map ~kind:"status"
    (fun started pages previous state updated http error urls ->
      { started; pages; previous; state; updated; http; error; urls })
  |> mem "started" Jsont.string ~enc:(fun s -> s.started)
  |> opt_mem "pages" Jsont.int ~enc:(fun s -> s.pages)
  |> opt_mem "previous" Jsont.int ~enc:(fun s -> s.previous)
  |> mem "state" state_jsont ~enc:(fun s -> s.state)
  |> mem "updated" Jsont.string ~enc:(fun s -> s.updated)
  |> opt_mem "http" Jsont.string ~enc:(fun s -> s.http)
  |> opt_mem "error" Jsont.string ~enc:(fun s -> s.error)
  |> mem "urls" (Jsont.list Jsont.string) ~enc:(fun s -> s.urls)
  |> finish

let status_path = "/indexnow-status.json"

let status_to_string s =
  match Jsont_bytesrw.encode_string ~format:Jsont.Indent status_jsont s with
  | Ok s -> s
  | Error e -> invalid_arg ("Indexnow.status_to_string: " ^ e)

let status_of_string s = Jsont_bytesrw.decode_string status_jsont s
