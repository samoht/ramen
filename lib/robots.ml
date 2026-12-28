type signal = { search : bool; ai_input : bool; ai_train : bool }

let ai_crawlers =
  [
    "OAI-SearchBot";
    "ChatGPT-User";
    "GPTBot";
    "Claude-SearchBot";
    "Claude-User";
    "ClaudeBot";
    "PerplexityBot";
    "Perplexity-User";
    "Google-Extended";
    "Applebot-Extended";
  ]

let signal_line s =
  let yes b = if b then "yes" else "no" in
  Printf.sprintf "Content-Signal: search=%s, ai-input=%s, ai-train=%s"
    (yes s.search) (yes s.ai_input) (yes s.ai_train)

let to_string ?(disallow = []) ?signal ?(named = []) ~sitemap () =
  let rules =
    Option.to_list (Option.map signal_line signal)
    @
    match disallow with
    | [] -> [ "Allow: /" ]
    | paths -> List.map (fun p -> "Disallow: " ^ p) paths
  in
  let group agents =
    List.map (fun a -> "User-agent: " ^ a) agents @ rules @ [ "" ]
  in
  let named = match named with [] -> [] | agents -> group agents in
  String.concat "\n" (group [ "*" ] @ named @ [ "Sitemap: " ^ sitemap; "" ])
