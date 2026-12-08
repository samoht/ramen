(* A node mentioned by another one: a person by name, or a node of the graph by
   its [@id]. *)
type ref = {
  typ : string option;
  id : string option;
  name : string option;
  url : string option;
}

(* An organization or a person: [image] is the logo of the one and the photo of
   the other. *)
type entity = {
  id : string;
  name : string;
  url : string;
  image : string option;
  same_as : string list;
}

type article = {
  id : string;
  url : string;
  headline : string;
  description : string option;
  image : string;
  date_published : string option;
  date_modified : string option;
  temporal_coverage : string option;
  author : ref list;
  keywords : string list;
  publisher : ref;
}

type t =
  | Organization of entity
  | Person of entity
  | Article of article
  | Blog_posting of article

let ref_jsont =
  let open Jsont.Object in
  map ~kind:"ref" (fun typ id name url -> { typ; id; name; url })
  |> opt_mem "@type" Jsont.string ~enc:(fun (r : ref) -> r.typ)
  |> opt_mem "@id" Jsont.string ~enc:(fun (r : ref) -> r.id)
  |> opt_mem "name" Jsont.string ~enc:(fun (r : ref) -> r.name)
  |> opt_mem "url" Jsont.string ~enc:(fun (r : ref) -> r.url)
  |> finish

let entity_jsont ~kind ~image =
  let open Jsont.Object in
  map ~kind (fun id name url image same_as -> { id; name; url; image; same_as })
  |> mem "@id" Jsont.string ~enc:(fun (e : entity) -> e.id)
  |> mem "name" Jsont.string ~enc:(fun (e : entity) -> e.name)
  |> mem "url" Jsont.string ~enc:(fun (e : entity) -> e.url)
  |> opt_mem image Jsont.string ~enc:(fun (e : entity) -> e.image)
  |> mem "sameAs" (Jsont.list Jsont.string) ~dec_absent:[] ~enc_omit:(( = ) [])
       ~enc:(fun e -> e.same_as)
  |> finish

let article_jsont =
  let open Jsont.Object in
  map ~kind:"Article"
    (fun
      id
      _
      url
      headline
      description
      image
      date_published
      date_modified
      temporal_coverage
      author
      keywords
      publisher
    ->
      {
        id;
        url;
        headline;
        description;
        image;
        date_published;
        date_modified;
        temporal_coverage;
        author;
        keywords;
        publisher;
      })
  |> mem "@id" Jsont.string ~enc:(fun (a : article) -> a.id)
  |> mem "mainEntityOfPage" Jsont.string ~enc:(fun (a : article) -> a.url)
  |> mem "url" Jsont.string ~enc:(fun (a : article) -> a.url)
  |> mem "headline" Jsont.string ~enc:(fun a -> a.headline)
  |> opt_mem "description" Jsont.string ~enc:(fun a -> a.description)
  |> mem "image" Jsont.string ~enc:(fun a -> a.image)
  |> opt_mem "datePublished" Jsont.string ~enc:(fun a -> a.date_published)
  |> opt_mem "dateModified" Jsont.string ~enc:(fun a -> a.date_modified)
  |> opt_mem "temporalCoverage" Jsont.string ~enc:(fun a -> a.temporal_coverage)
  |> mem "author" (Jsont.list ref_jsont) ~enc:(fun a -> a.author)
  |> mem "keywords" (Jsont.list Jsont.string) ~dec_absent:[]
       ~enc_omit:(( = ) []) ~enc:(fun a -> a.keywords)
  |> mem "publisher" ref_jsont ~enc:(fun a -> a.publisher)
  |> finish

let node_jsont =
  let open Jsont.Object in
  let organization =
    Case.map "Organization" (entity_jsont ~kind:"Organization" ~image:"logo")
      ~dec:(fun o -> Organization o)
  in
  let person =
    Case.map "Person" (entity_jsont ~kind:"Person" ~image:"image")
      ~dec:(fun p -> Person p)
  in
  let article = Case.map "Article" article_jsont ~dec:(fun a -> Article a) in
  let blog_posting =
    Case.map "BlogPosting" article_jsont ~dec:(fun a -> Blog_posting a)
  in
  let enc_case = function
    | Organization o -> Case.value organization o
    | Person p -> Case.value person p
    | Article a -> Case.value article a
    | Blog_posting a -> Case.value blog_posting a
  in
  map ~kind:"node" Fun.id
  |> case_mem "@type" Jsont.string ~enc:Fun.id ~enc_case
       Case.[ make organization; make person; make article; make blog_posting ]
  |> finish

let graph_jsont =
  let open Jsont.Object in
  map ~kind:"graph" (fun _ graph -> graph)
  |> mem "@context" Jsont.string ~enc:(fun _ -> "https://schema.org")
  |> mem "@graph" (Jsont.list node_jsont) ~enc:Fun.id
  |> finish

let organization ?logo ?(same_as = []) ~id ~name ~url () =
  Organization { id; name; url; image = logo; same_as }

let person ?image ?(same_as = []) ~id ~name ~url () =
  Person { id; name; url; image; same_as }

let by_id id = { typ = None; id = Some id; name = None; url = None }

(* Search engines drop a longer headline; cut on a word when one ends past the
   middle. *)
let headline title =
  if String.length title <= 110 then title
  else
    let cut = String.sub title 0 110 in
    match String.rindex_opt cut ' ' with
    | Some i when i > 60 -> String.sub cut 0 i
    | _ -> cut

let article_node ?description ?date_published ?date_modified ?temporal_coverage
    ?(keywords = []) ~author ~url ~publisher ~title ~image () =
  {
    id = url ^ "#article";
    url;
    headline = headline title;
    description;
    image;
    date_published = Option.map Date.to_string date_published;
    date_modified = Option.map Date.to_string date_modified;
    temporal_coverage;
    author;
    keywords;
    publisher = by_id publisher;
  }

let blog_posting ?(author_url = fun _ -> None) ~url ~publisher ~image p =
  let author =
    match Post.authors p with
    | [] -> [ by_id publisher ]
    | names ->
        List.map
          (fun name ->
            {
              typ = Some "Person";
              id = None;
              name = Some name;
              url = author_url name;
            })
          names
  in
  Blog_posting
    (article_node ?description:(Post.description p)
       ~date_published:(Post.date p) ?date_modified:(Post.updated p)
       ~keywords:(Post.tags p) ~author ~url ~publisher ~title:(Post.title p)
       ~image ())

let article ?date_published ?temporal_coverage ~url ~publisher ~headline
    ~description ~image () =
  let temporal_coverage =
    Option.map
      (fun (start, stop) ->
        Date.to_string start ^ "/"
        ^ match stop with Some d -> Date.to_string d | None -> "..")
      temporal_coverage
  in
  Article
    (article_node ~description ?date_published ?temporal_coverage
       ~author:[ by_id publisher ]
       ~url ~publisher ~title:headline ~image ())

(* Inside a <script>, a literal "</script>" would end the element early. These
   three characters only occur inside JSON strings, where the escape means the
   same character. *)
let script_safe s =
  let buf = Buffer.create (String.length s) in
  String.iter
    (function
      | '<' -> Buffer.add_string buf "\\u003c"
      | '>' -> Buffer.add_string buf "\\u003e"
      | '&' -> Buffer.add_string buf "\\u0026"
      | c -> Buffer.add_char buf c)
    s;
  Buffer.contents buf

let to_string nodes =
  match Jsont_bytesrw.encode_string graph_jsont nodes with
  | Ok s -> script_safe s
  | Error e -> invalid_arg ("Json_ld.to_string: " ^ e)
