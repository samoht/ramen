let to_string ?(disallow = []) ~sitemap () =
  let rules =
    match disallow with
    | [] -> [ "Allow: /" ]
    | paths -> List.map (fun p -> "Disallow: " ^ p) paths
  in
  String.concat "\n"
    (("User-agent: *" :: rules) @ [ ""; "Sitemap: " ^ sitemap; "" ])
