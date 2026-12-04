(** Writing XML text. *)

val escape : string -> string
(** [escape s] is [s] with the five XML special characters replaced by entities,
    safe as element content and as an attribute value. *)

val cdata : string -> string
(** [cdata s] is a CDATA section holding [s], split where [s] contains [\]\]>],
    which would end it. *)
