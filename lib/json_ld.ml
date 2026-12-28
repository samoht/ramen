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

(* One step of a breadcrumb trail, at [position] from 1. *)
type list_item = { position : int; name : string; item : string }

type offering = {
  id : string;
  name : string;
  description : string;
  provider : ref;
  days : int option;
  price : (string * string) option;
}

type t =
  | Organization of entity
  | Person of entity
  | Article of article
  | Blog_posting of article
  | Breadcrumb_list of list_item list
  | Service of offering
  | Course of offering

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
  |> opt_mem "description" Jsont.string ~enc:(fun (a : article) ->
      a.description)
  |> mem "image" Jsont.string ~enc:(fun a -> a.image)
  |> opt_mem "datePublished" Jsont.string ~enc:(fun a -> a.date_published)
  |> opt_mem "dateModified" Jsont.string ~enc:(fun a -> a.date_modified)
  |> opt_mem "temporalCoverage" Jsont.string ~enc:(fun a -> a.temporal_coverage)
  |> mem "author" (Jsont.list ref_jsont) ~enc:(fun a -> a.author)
  |> mem "keywords" (Jsont.list Jsont.string) ~dec_absent:[]
       ~enc_omit:(( = ) []) ~enc:(fun a -> a.keywords)
  |> mem "publisher" ref_jsont ~enc:(fun a -> a.publisher)
  |> finish

let list_item_jsont =
  let open Jsont.Object in
  map ~kind:"ListItem" (fun _ position name item -> { position; name; item })
  |> mem "@type" Jsont.string ~enc:(fun _ -> "ListItem")
  |> mem "position" Jsont.int ~enc:(fun (i : list_item) -> i.position)
  |> mem "name" Jsont.string ~enc:(fun (i : list_item) -> i.name)
  |> mem "item" Jsont.string ~enc:(fun (i : list_item) -> i.item)
  |> finish

let breadcrumb_list_jsont =
  let open Jsont.Object in
  map ~kind:"BreadcrumbList" Fun.id
  |> mem "itemListElement" (Jsont.list list_item_jsont) ~enc:Fun.id
  |> finish

(* Search engines list a course as paid or free by [category]. *)
let price_jsont =
  let open Jsont.Object in
  map ~kind:"Offer" (fun _ price currency _ -> (price, currency))
  |> mem "@type" Jsont.string ~enc:(fun _ -> "Offer")
  |> mem "price" Jsont.string ~enc:fst
  |> mem "priceCurrency" Jsont.string ~enc:snd
  |> mem "category" Jsont.string ~enc:(fun (p, _) ->
      if Float.of_string_opt p = Some 0. then "Free" else "Paid")
  |> finish

let days_jsont =
  Jsont.map ~kind:"duration"
    ~dec:(fun s -> Scanf.sscanf s "P%dD%!" Fun.id)
    ~enc:(Printf.sprintf "P%dD") Jsont.string

let offering_jsont ~kind =
  let open Jsont.Object in
  map ~kind (fun id _ name description provider days price ->
      { id; name; description; provider; days; price })
  |> mem "@id" Jsont.string ~enc:(fun (o : offering) -> o.id)
  |> mem "url" Jsont.string ~enc:(fun (o : offering) -> o.id)
  |> mem "name" Jsont.string ~enc:(fun (o : offering) -> o.name)
  |> mem "description" Jsont.string ~enc:(fun o -> o.description)
  |> mem "provider" ref_jsont ~enc:(fun o -> o.provider)
  |> opt_mem "timeRequired" days_jsont ~enc:(fun o -> o.days)
  |> opt_mem "offers" price_jsont ~enc:(fun o -> o.price)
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
  let breadcrumb_list =
    Case.map "BreadcrumbList" breadcrumb_list_jsont ~dec:(fun l ->
        Breadcrumb_list l)
  in
  let service =
    Case.map "Service" (offering_jsont ~kind:"Service") ~dec:(fun o ->
        Service o)
  in
  let course =
    Case.map "Course" (offering_jsont ~kind:"Course") ~dec:(fun o -> Course o)
  in
  let enc_case = function
    | Organization o -> Case.value organization o
    | Person p -> Case.value person p
    | Article a -> Case.value article a
    | Blog_posting a -> Case.value blog_posting a
    | Breadcrumb_list l -> Case.value breadcrumb_list l
    | Service o -> Case.value service o
    | Course o -> Case.value course o
  in
  map ~kind:"node" Fun.id
  |> case_mem "@type" Jsont.string ~enc:Fun.id ~enc_case
       Case.
         [
           make organization;
           make person;
           make article;
           make blog_posting;
           make breadcrumb_list;
           make service;
           make course;
         ]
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
       ~date_published:(Post.date p) ~date_modified:(Post.lastmod p)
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

let breadcrumb_list trail =
  Breadcrumb_list
    (List.mapi (fun i (name, item) -> { position = i + 1; name; item }) trail)

let offering ?days ?price ~id ~name ~provider description =
  { id; name; description; provider = by_id provider; days; price }

let service ~id ~name ~provider description =
  Service (offering ~id ~name ~provider description)

let course ?days ?price ~id ~name ~provider description =
  Course (offering ?days ?price ~id ~name ~provider description)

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
