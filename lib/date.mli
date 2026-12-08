(** Calendar days.

    Posts are dated by the day, as their front matter writes it ([2026-12-02]);
    feeds need the same day as an RFC 822 date. *)

type t
(** The type for a day of the proleptic Gregorian calendar, years 0 to 9999. *)

val v : int -> int -> int -> (t, [ `Msg of string ]) result
(** [v y m d] is the day [d] of month [m] of year [y], or an error if there is
    no such day. *)

val of_string : string -> (t, [ `Msg of string ]) result
(** [of_string s] is the day [s] writes as [YYYY-MM-DD], or an error if [s] is
    not of that form or names no day. *)

val to_string : t -> string
(** [to_string d] is [d] as [YYYY-MM-DD]. *)

val to_rfc822 : t -> string
(** [to_rfc822 d] is midnight UTC on [d] as RFC 822 writes it, for instance
    ["Wed, 02 Dec 2026 00:00:00 GMT"]. *)

val equal : t -> t -> bool
(** [equal d d'] is [true] iff [d] and [d'] are the same day. *)

val compare : t -> t -> int
(** [compare] orders days chronologically. *)

val pp : Format.formatter -> t -> unit
(** [pp] formats a day as {!to_string} does. *)
