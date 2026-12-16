(** IndexNow submissions of the pages that changed since the last deployment.

    {{:https://www.indexnow.org/documentation}IndexNow} tells Bing, Yandex,
    Seznam and the other participating engines which URLs to recrawl, instead of
    waiting for them to find out. Only changed pages are to be submitted, and
    neither a server nor a static directory keeps state between deployments. So
    each deployment serves a {!manifest} of its pages' digests, and the next one
    compares itself with the live manifest, fetched before it replaces the live
    site.

    The manifest also dates each page's last change, which the sitemap can give
    as its [lastmod]: Google takes no IndexNow submission, but reads a [lastmod]
    it finds accurate.

    Fetching the live manifest and posting the submission are I/O, left to the
    site. *)

val endpoint : string
(** [endpoint] is the URL submissions are posted to. *)

val key_path : key:string -> string
(** [key_path ~key] is the path the key file is served at, [/<key>.txt]. Its
    content is [key] itself: an engine checks ownership by fetching it back. The
    key is public by design.

    @raise Invalid_argument if [key] is empty or contains ['/']. *)

val manifest_path : string
(** [manifest_path] is the path the manifest is served at,
    [/indexnow-manifest.json]. *)

(** {1 Manifests} *)

type manifest
(** The type for the digest of every indexable page, by URL, with the day it
    last changed when that is known. *)

val manifest :
  ?previous:manifest -> today:Date.t -> (string * string) list -> manifest
(** [manifest ?previous ~today pages] digests each [(url, content)] of [pages].
    A page keeps its date from [previous] while its digest is the same, and is
    dated [today] when it is new or differs. Without [previous] no page is
    dated: a wrong [lastmod] costs the trust of every other one.

    [content] is what the site counts as the page, and must not depend on the
    deployment. tarides.com passes the title, the description and the [<main>]
    element: the whole document would carry the stylesheet's digest URL, and a
    change to the header or footer every page shares would date and resubmit
    every page.

    @raise Invalid_argument if a URL is listed twice. *)

val manifest_to_string : manifest -> string
(** [manifest_to_string m] is [m] as JSON: an object from each URL to
    [{"digest": ..., "lastmod": "YYYY-MM-DD"}], [lastmod] absent when unknown.
*)

val manifest_of_string : string -> (manifest, string) result
(** [manifest_of_string s] is the JSON manifest [s], or an error if [s] is not
    one, such as an error page served in its place. *)

val urls : manifest -> string list
(** [urls m] is every URL of [m], in increasing order. *)

val size : manifest -> int
(** [size m] is the number of pages of [m]. *)

val lastmod : manifest -> string -> Date.t option
(** [lastmod m url] is the day the page at [url] last changed, if [m] knows. *)

val changed : previous:manifest -> manifest -> string list
(** [changed ~previous m] is the URLs of [m] that are new or whose digest
    differs from [previous], and those of [previous] that [m] no longer has:
    IndexNow takes a removed page, which now answers 404, as a change. They are
    in increasing order. *)

(** {1 Submissions} *)

val body : host:string -> key:string -> string list -> string
(** [body ~host ~key urls] is the JSON submission of [urls] for [host], whose
    key file is at [https://<host>/<key>.txt].

    @raise Invalid_argument as {!key_path} does. *)

(** {1 Status}

    What a deployment did with IndexNow, for the site to serve as JSON so that a
    submission can be checked without the server's log. *)

val status_path : string
(** [status_path] is the path the status is served at, [/indexnow-status.json].
*)

(** The type for where the submission of a deployment stands. *)
type state =
  | Waiting  (** No request for the production host has arrived yet. *)
  | Sending  (** The submission is being posted. *)
  | Unchanged  (** No page changed since the previous deployment. *)
  | Submitted  (** The engines accepted the submission. *)
  | Refused  (** The engines answered with an error status. *)
  | Failed  (** The submission could not be posted. *)
  | No_manifest  (** The deployment has no manifest: nothing to submit. *)

type status = {
  started : string;  (** When the server started, as RFC 3339. *)
  pages : int option;  (** The pages of this deployment's manifest. *)
  previous : int option;
      (** The pages of the previous deployment's manifest; absent when it could
          not be read, and then every page is submitted. *)
  state : state;
  updated : string;  (** When [state] last changed, as RFC 3339. *)
  http : string option;  (** The status code the engines answered. *)
  error : string option;  (** Why the submission could not be posted. *)
  urls : string list;  (** The URLs submitted. *)
}
(** The type for the status of a deployment's submission. Ramen reads no clock:
    the server gives the times. *)

val status_to_string : status -> string
(** [status_to_string s] is [s] as indented JSON, the state as one of
    ["waiting"], ["sending"], ["unchanged"], ["submitted"], ["refused"],
    ["failed"] or ["no-manifest"], and the absent options left out. *)

val status_of_string : string -> (status, string) result
(** [status_of_string s] is the JSON status [s]. *)
