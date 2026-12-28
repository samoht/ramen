(** RSS 2.0 feeds.

    A feed is a channel and its items, in the order given: which posts go into a
    feed, and how many, is the caller's choice. *)

(** {1:items Items} *)

type item
(** The type for feed items. *)

val item :
  ?id:string ->
  ?summary:string ->
  ?authors:string list ->
  ?categories:string list ->
  title:string ->
  link:string ->
  date:Date.t ->
  string ->
  item
(** [item ~title ~link ~date content] is the item for the page at the absolute
    URL [link], published on [date], whose HTML is [content]. A feed reader
    shows [content] away from the page, so it is rewritten for that: relative
    [href] and [src] attributes, fragments included, are made absolute against
    [link]; each [iframe], which readers drop, becomes a link to what it
    embedded (the watch page, for a YouTube video); and [style] attributes,
    which readers strip, are removed. [content] is parsed as HTML, so text that
    only looks like markup, as in a code example, is left as it is.

    [summary] is the text readers list the item with; when given, [content] goes
    in [content:encoded], which readers show when the item is opened, and
    otherwise in the [description] readers list.

    [id] (defaults to [link]) is the item's [guid]: readers recognise an item
    they have seen by it, so a site whose URLs changed passes the old one.
    [authors] (defaults to [[]]) are the names written as [dc:creator].
    [categories] (defaults to [[]]) are written as [category] elements. *)

(** {1:feeds Feeds} *)

type t
(** The type for feeds. *)

val v :
  ?description:string ->
  ?language:string ->
  title:string ->
  link:string ->
  self:string ->
  item list ->
  t
(** [v ~title ~link ~self items] is the feed [title] of the site at [link],
    itself served at the absolute URL [self], with [items]. [description]
    defaults to [title]. [language] (for instance ["en"]) is omitted when not
    given. *)

val to_rss : t -> string
(** [to_rss t] is [t] as an RSS 2.0 document. Its [lastBuildDate] is the date of
    the newest item, so the same feed is the same document whenever it is
    written; a feed with no item has none. *)
