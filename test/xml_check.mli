(** Reading back the XML the library writes. *)

val errors : string -> string list
(** [errors s] are the well-formedness errors of the XML document [s]. *)

val well_formed : string -> unit
(** [well_formed s] fails the current test if [s] is not well-formed. *)

val texts : element:string -> string -> string list
(** [texts ~element s] is the text content of each [element] of [s] (matched on
    its local name), in document order, CDATA sections and entities decoded. *)
