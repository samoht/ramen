(** Content negotiation on the [Accept] header.

    A page that has a Markdown version answers in either format at its own
    address: in Markdown to a request that prefers it, as an assistant fetching
    a page does, and in HTML otherwise, as to a browser. Such a response sends
    [Vary: Accept], so that a cache keeps the two apart, and the Markdown one
    also sends [Link: <url>; rel="canonical"] with the page's URL, so that a
    search engine indexes the page and not its copy. *)

val quality : string list -> string -> int
(** [quality headers media] is the quality, from [0] to [1000], that the
    [Accept] header values [headers] give the media type [media] (lowercase,
    such as ["text/html"]), and [0] when they do not name it. A range without a
    [q] parameter has quality [1000]; wildcards such as [*/*] name no type. *)

val prefers_markdown : string list -> bool
(** [prefers_markdown headers] is [true] iff the [Accept] header values
    [headers] name [text/markdown] with a nonzero quality, at least that of
    [text/html]. *)
