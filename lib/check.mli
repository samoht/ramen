(** Checks over rendered pages.

    What a crawler or a reader with assistive technology meets on a page, found
    by a test rather than by the next audit. Each check is a pure function of
    the page's HTML. *)

(** {1 Accessibility} *)

(** The type for the accessibility rules a page can break. *)
type rule =
  | No_language  (** The [<html>] element has no [lang]. *)
  | Image_without_alt  (** An [<img>] has no [alt], not even an empty one. *)
  | Unnamed_link  (** A link gives assistive technology no name. *)
  | Unnamed_button  (** A button gives assistive technology no name. *)
  | Unlabelled_control  (** A form control has no label and no other name. *)
  | Untitled_frame  (** An [<iframe>] has no [title]. *)
  | Duplicate_id  (** An [id] is used twice. *)
  | Dangling_reference of string
      (** [aria-labelledby], [aria-describedby] or [aria-controls], the
          attribute given, names an [id] the page does not have. *)
  | Hidden_focusable
      (** An element hidden from assistive technology can take the focus. *)
  | Skipped_heading  (** A heading is more than one level below the last. *)
  | Unnamed_drawing  (** An [<svg>] is neither hidden nor named. *)
  | Unknown_aria  (** An [aria-] attribute is not a known one. *)
  | Unknown_role  (** A [role] is not a known one. *)
  | Main_landmark  (** The page does not have exactly one [<main>]. *)
  | Unnamed_navigation  (** One of several [<nav>] elements has no name. *)
  | Positive_tabindex
      (** A [tabindex] over 0 takes an element out of the reading order. *)
  | List_child  (** A [role="list"] has a child that is not an item. *)

val pp_rule : Format.formatter -> rule -> unit
(** [pp_rule] formats a rule as a sentence, such as ["a link has no name"]. *)

type error
(** The type for a rule a page breaks, at one of its elements. *)

val path : error -> string
(** [path e] is the path of the page, as given to {!accessibility}. *)

val rule : error -> rule
(** [rule e] is the rule broken. *)

val element : error -> string
(** [element e] is the start of the offending element, as one line of HTML. *)

val pp_error : Format.formatter -> error -> unit
(** [pp_error] formats an error as [path: rule: element]. *)

val accessibility : path:string -> string -> error list
(** [accessibility ~path html] is every rule the page [html], served at [path],
    breaks, once per element that breaks it, in the order of {!rule} and then of
    the document. The name of an element is what assistive technology reads:
    what [aria-labelledby] points at, else [aria-label], else the text and image
    descriptions it contains that are not hidden, else its [title]. An element
    is hidden when it or one of its ancestors has [aria-hidden="true"]. *)
