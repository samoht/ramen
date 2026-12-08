(** XML sitemaps.

    The {{:https://www.sitemaps.org/protocol.html}sitemap protocol} lists the
    URLs a search engine should crawl. A sitemap holds at most 50,000 URLs; a
    site past that needs a sitemap index, which this module does not write. *)

type entry
(** The type for sitemap entries. *)

val entry : ?lastmod:Date.t -> string -> entry
(** [entry ?lastmod path] is the page at [path], last modified on [lastmod].
    [path] starts with ['/'] and is not percent-encoded: [/blog/tag/a b/] is
    written as [/blog/tag/a%20b/].

    @raise Invalid_argument if [path] does not start with ['/']. *)

val to_string : base:string -> entry list -> string
(** [to_string ~base entries] is the sitemap of [entries], whose URLs are [base]
    (for instance ["https://example.org"], trailing slashes ignored) followed by
    their path, in the order given. *)
