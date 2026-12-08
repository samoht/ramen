(** Post metadata.

    Metadata is a YAML mapping. tarides.com and parsimoni.co write it as a
    header at the top of each Markdown file:

    {v
    ---
    title: "Camels all the way down"
    date: 2024-01-30
    tags: ocaml, multicore
    ---
    The body, in Markdown.
    v}

    gazagnaire.org keeps it as entries of one [blogs.yaml] list. Both reduce to
    the same {!t}, through {!of_string} and {!of_yaml}. The YAML is the subset
    that {!Yaml} reads, so every value is a string and the accessors below
    decide what it means.

    Field accessors return [Ok None] for a missing field, and an error naming
    the field when it is present with the wrong type: a malformed field is
    reported, never skipped. *)

type t
(** The type for metadata. *)

val empty : t
(** [empty] has no field. *)

val of_string : string -> (t * string, [ `Msg of string ]) result
(** [of_string s] is the metadata and the body of the document [s]. If the first
    line of [s] is [---], the metadata is the YAML up to the next [---] line and
    the body follows that line; otherwise the metadata is {!empty} and the body
    is [s]. It is an error if the header is not closed, is not valid YAML, or is
    not a mapping. *)

val of_yaml : Yaml.t -> (t, [ `Msg of string ]) result
(** [of_yaml v] is the mapping [v]. [`Null] is {!empty}; any other value that is
    not a mapping is an error. *)

val to_yaml : t -> Yaml.t
(** [to_yaml t] is [t] as a YAML mapping, for a site that decodes its own fields
    itself. *)

val keys : t -> string list
(** [keys t] are the field names of [t], in the order written. *)

val find : string -> t -> Yaml.t option
(** [find k t] is the value of the first field [k] of [t], if any. *)

val string : string -> t -> (string option, [ `Msg of string ]) result
(** [string k t] is the string value of [k]. A null value is [None]; a list or a
    mapping is an error. *)

val strings : string -> t -> (string list, [ `Msg of string ]) result
(** [strings k t] is the list of strings of [k], given either as a YAML list or
    as one comma-separated string ([tags: news, partnership]). Each is trimmed
    and empty ones are dropped. A missing or null value is [[]]. *)

val bool : string -> t -> (bool option, [ `Msg of string ]) result
(** [bool k t] is the boolean value of [k], written [true] or [false] (or
    capitalised: [True], [TRUE]). A null value is [None]; any other string is an
    error. *)

val date : string -> t -> (Date.t option, [ `Msg of string ]) result
(** [date k t] is the [YYYY-MM-DD] date value of [k]. A null value is [None]. *)
