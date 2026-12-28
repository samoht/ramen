(** Writing XML text.

    Characters XML does not allow, such as most control characters, are dropped,
    and a malformed UTF-8 byte is written as U+FFFD: one of either makes the
    whole document fail to parse. *)

val escape : string -> string
(** [escape s] is [s] with the five XML special characters replaced by entities,
    safe as element content and as an attribute value. *)

val cdata : string -> string
(** [cdata s] is a CDATA section holding [s], split where [s] contains [\]\]>],
    which would end it. *)
