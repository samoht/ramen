(** Third-party analytics, loaded without holding the page.

    Each tracker's command queue is set up as soon as the page is parsed, so
    calls made early, such as an event sent from a form handler, are kept; the
    tracker scripts themselves are fetched once the page's [load] event has
    fired. Loaded with the page, they hold its load event for hundreds of
    milliseconds. *)

type t
(** The type for trackers. *)

val plausible : ?script:string -> domain:string -> unit -> t
(** [plausible ?script ~domain ()] is {{:https://plausible.io}Plausible},
    counting [domain]. [script] is the script's URL; defaults to the one that
    also tracks outbound links and tagged events. Pages call
    [plausible(name, options)] to send an event. *)

val google_analytics : string -> t
(** [google_analytics id] is Google Analytics 4 with measurement ID [id], such
    as ["G-XXXXXXXXXX"]. Pages call [gtag(...)]. *)

val hubspot : ?region:string -> string -> t
(** [hubspot ?region portal] is the HubSpot tracking code of [portal]. [region]
    is the data centre's script host prefix; defaults to ["js-eu1"]. *)

val common_room : string -> t
(** [common_room site] is Common Room's signals script for site ID [site]. Pages
    call [signals.page()], [signals.identify(...)] or [signals.form(...)]. *)

val script : t list -> string
(** [script ts] is the JavaScript, to put in an inline [<script>] element, that
    sets up the queues of [ts] and loads them after the page, in the order of
    [ts]. *)
