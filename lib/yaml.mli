(** The YAML that site metadata is written in.

    This is the subset of YAML that front matter and site data files use:

    - block mappings and block sequences, nested at any depth, including the
      compact [- key: value] form of a list of mappings;
    - flow sequences and flow mappings of scalars, on one or more lines, as in
      [[a, "b c"]] and [{kind: pdf, url: "a.pdf"}];
    - plain, single-quoted and double-quoted scalars, on one line or folded over
      several;
    - literal ([|]) and folded ([>]) block scalars, with the [-] and [+]
      chomping indicators;
    - comments, on their own line or after a value.

    Every scalar is a string: [2024], [true] and [2024-01-30] are the strings
    ["2024"], ["true"] and ["2024-01-30"], and the reader of a field decides
    what it means. An empty value is [`Null].

    Anything else is an error that names its line, never a guess: anchors and
    aliases, tags, nested flow collections, complex keys, several documents in
    one stream, a duplicate key, and a tab in indentation. *)

type t =
  [ `Null
  | `String of string
  | `A of t list  (** A sequence. *)
  | `O of (string * t) list  (** A mapping, in the order written. *) ]
(** The type for YAML values. *)

val of_string : ?line:int -> string -> (t, [ `Msg of string ]) result
(** [of_string s] is the value of the YAML document [s]. A document with no
    content is [`Null]. Error messages give a line number, counting the first
    line of [s] as [line] (defaults to [1]). *)

val equal : t -> t -> bool
(** [equal v w] is [true] iff [v] and [w] are the same value. *)

val pp : Format.formatter -> t -> unit
(** [pp] formats a value for debugging, in flow style. *)
