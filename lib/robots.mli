(** robots.txt files.

    The {{:https://www.rfc-editor.org/rfc/rfc9309}robots exclusion protocol}
    tells crawlers which paths not to fetch. *)

val to_string : ?disallow:string list -> sitemap:string -> unit -> string
(** [to_string ?disallow ~sitemap ()] is the robots.txt that lets every crawler
    fetch every path except those starting with one of [disallow] (defaults to
    [[]]), and points at the sitemap at the absolute URL [sitemap]. *)
