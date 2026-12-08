(** Blog posts.

    A post is the fields the three sites' posts share. Its metadata fields are:

    - [title] (required) and [date] (required, [YYYY-MM-DD]);
    - [slug]: the end of the post's {!slug}, which defaults to the title folded
      to lowercase ASCII letters and digits separated by dashes;
    - [author]: names separated by commas, [&] or a final [and], or a list;
    - [tags]: a list or a comma-separated string, lowercased;
    - [description], [image], [image-alt]: strings;
    - [draft]: a boolean, defaults to [false];
    - [link]: the original URL of a post published elsewhere first;
    - [updated]: the day the post's substance last changed, after [date].

    Every other field stays in {!meta}, for the site to read. *)

type t
(** The type for posts. *)

val v :
  ?slug:string ->
  ?authors:string list ->
  ?tags:string list ->
  ?description:string ->
  ?image:string ->
  ?image_alt:string ->
  ?draft:bool ->
  ?link:string ->
  ?updated:Date.t ->
  ?meta:Frontmatter.t ->
  title:string ->
  date:Date.t ->
  string ->
  t
(** [v ~title ~date body] is the post [title] of [date] whose Markdown is
    [body]; the optional arguments are the fields of the same name, [meta]
    (defaults to {!Frontmatter.empty}) the post's full metadata.

    @raise Invalid_argument if [updated] is not after [date]. *)

val of_frontmatter :
  body:string -> Frontmatter.t -> (t, [ `Msg of string ]) result
(** [of_frontmatter ~body m] is the post with metadata [m] and Markdown [body],
    or an error naming the first field that is missing or malformed. *)

val of_string : string -> (t, [ `Msg of string ]) result
(** [of_string s] is the post of the Markdown document [s] with its metadata
    header ({!Frontmatter.of_string}). *)

val title : t -> string
(** [title p] is the title of [p]. *)

val date : t -> Date.t
(** [date p] is the publication date of [p]. *)

val slug : t -> string
(** [slug p] is the date of [p] and its slug field, as in
    ["2026-12-02-cormack-unikernels"]. It names the post in URLs, which the site
    builds from it. *)

val authors : t -> string list
(** [authors p] are the names of the authors of [p]. *)

val tags : t -> string list
(** [tags p] are the tags of [p], lowercased, in the order written, without
    duplicates. *)

val description : t -> string option
(** [description p] is the description of [p], if given. *)

val image : t -> string option
(** [image p] is the cover image of [p], as written. *)

val image_alt : t -> string option
(** [image_alt p] is the text alternative of {!image}. *)

val draft : t -> bool
(** [draft p] is [true] iff [p] is a draft. *)

val link : t -> string option
(** [link p] is the original URL of [p], if it was published elsewhere first. *)

val updated : t -> Date.t option
(** [updated p] is the day the substance of [p] last changed, if it changed
    after {!date}. *)

val lastmod : t -> Date.t
(** [lastmod p] is {!updated}, or {!date} if [p] was never updated. *)

val meta : t -> Frontmatter.t
(** [meta p] is the full metadata of [p], site-specific fields included. *)

val body : t -> string
(** [body p] is the Markdown body of [p]. *)

val is_published : today:Date.t -> t -> bool
(** [is_published ~today p] is [true] iff [p] is not a draft and is dated
    [today] or earlier. *)

val compare : t -> t -> int
(** [compare] orders posts newest first, then by slug. *)
