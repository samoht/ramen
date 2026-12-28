(** robots.txt files.

    The {{:https://www.rfc-editor.org/rfc/rfc9309}robots exclusion protocol}
    tells crawlers which paths not to fetch. A
    {{:https://contentsignals.org}content signal} says what the content may be
    used for once fetched. *)

type signal = {
  search : bool;  (** Building a search index and linking to it. *)
  ai_input : bool;  (** Feeding an AI answer, such as a quote in a reply. *)
  ai_train : bool;  (** Training or fine-tuning a model. *)
}
(** The type for content signals. *)

val ai_crawlers : string list
(** [ai_crawlers] are the user agents of the crawlers behind AI search, AI
    assistants and AI training, as their operators document them. *)

val to_string :
  ?disallow:string list ->
  ?signal:signal ->
  ?named:string list ->
  sitemap:string ->
  unit ->
  string
(** [to_string ?disallow ?signal ?named ~sitemap ()] is the robots.txt that lets
    every crawler fetch every path except those starting with one of [disallow]
    (defaults to [[]]), and points at the sitemap at the absolute URL [sitemap].
    [signal] is the content signal of every group (defaults to none). [named]
    (defaults to [[]]) are user agents, such as {!ai_crawlers}, given a group of
    their own with the same rules, which a later change to the [*] group leaves
    alone. *)
