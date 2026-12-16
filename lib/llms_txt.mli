(** [/llms.txt] files.

    The {{:https://llmstxt.org}llms.txt} file is a site's index for language
    models: its name, what it is, and a short list of the pages worth reading,
    each with what it says. It is Markdown: an [h1] title, an optional quote
    summarising the site, optional paragraphs, then one [h2] section per group
    of links. A section named [Optional] holds what a reader short of room can
    skip.

    Keep it short: a model reads it whole, so it names the pages that matter and
    links to listings for the rest. *)

type entry
(** The type for a link to a page. *)

val entry : ?description:string -> title:string -> string -> entry
(** [entry ?description ~title url] is the page at [url], called [title], that
    says [description]. *)

type section
(** The type for a group of links under a heading. *)

val section : string -> entry list -> section
(** [section name entries] is [entries] under the heading [name]. *)

val optional : entry list -> section
(** [optional entries] is [section "Optional" entries]: what a reader may skip.
*)

val to_string :
  ?summary:string ->
  ?details:string list ->
  title:string ->
  section list ->
  string
(** [to_string ?summary ?details ~title sections] is the llms.txt of the site
    [title], summarised by [summary], with the paragraphs [details], then
    [sections] in order. A section without entries is left out. A link's text is
    escaped by {!Html_to_markdown.escape}, as the text of a page is, so that a
    title cannot end the link or read as emphasis, and a line break in a
    description or the summary becomes a space. *)
