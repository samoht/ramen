(** JSON-LD structured data.

    The {{:https://schema.org}schema.org} nodes a page describes itself with,
    written as one [@graph] for a [<script type="application/ld+json">] element.
    Each node kind is a typed record with its own codec, so a node cannot lose a
    field or misspell a key; a node kind a site needs is added here. *)

type t
(** The type for nodes of the graph. *)

val organization :
  ?logo:string ->
  ?same_as:string list ->
  id:string ->
  name:string ->
  url:string ->
  unit ->
  t
(** [organization ~id ~name ~url ()] is the organization [name] whose home page
    is [url] and whose node is named [id] (for instance
    ["https://example.org/#organization"]). [logo] is the URL of its logo and
    [same_as] the URLs of its accounts elsewhere. *)

val person :
  ?image:string ->
  ?same_as:string list ->
  id:string ->
  name:string ->
  url:string ->
  unit ->
  t
(** [person ~id ~name ~url ()] is the person [name], as {!organization}; [image]
    is the URL of a photo. *)

val blog_posting :
  ?author_url:(string -> string option) ->
  url:string ->
  publisher:string ->
  image:string ->
  Post.t ->
  t
(** [blog_posting ~url ~publisher ~image p] is the post [p] served at [url],
    published by the node named [publisher], with the cover image [image]:
    [datePublished] is {!Post.date}, [dateModified] {!Post.lastmod}, [keywords]
    {!Post.tags}. Each of {!Post.authors} is a person whose URL is
    [author_url name] (defaults to none); a post without authors is credited to
    [publisher]. The headline is the title, cut on a word to 110 characters, the
    most search engines keep. *)

val article :
  ?date_published:Date.t ->
  ?temporal_coverage:Date.t * Date.t option ->
  url:string ->
  publisher:string ->
  headline:string ->
  description:string ->
  image:string ->
  unit ->
  t
(** [article ~url ~publisher ~headline ~description ~image ()] is a page that
    reads as an article but is not a post, such as a case study, credited to
    [publisher]. No date is claimed unless given: [temporal_coverage] is the
    span of the work, open-ended when its end is [None]. *)

val breadcrumb_list : (string * string) list -> t
(** [breadcrumb_list trail] is the trail of [(name, url)] steps from the home
    page down to the page it is on, which search engines show in place of the
    page's URL. *)

val service : id:string -> name:string -> provider:string -> string -> t
(** [service ~id ~name ~provider description] is the service [name] described at
    the URL [id], such as the section of a page, provided by the node named
    [provider]. *)

val course :
  ?days:int ->
  ?price:string * string ->
  id:string ->
  name:string ->
  provider:string ->
  string ->
  t
(** [course ~id ~name ~provider description] is the course [name], as
    {!service}. [days] is how many days it takes and [price] its
    [(amount, currency)], such as [("2400", "EUR")]: a price of [0] lists it as
    free. *)

val to_string : t list -> string
(** [to_string nodes] is the graph of [nodes], with [<], [>] and [&] escaped so
    that it can be the content of a [<script>] element. *)
