(** Pages as Markdown, for readers that are programs.

    A site serves the Markdown version of each page next to its HTML, for the
    assistants and search tools that read pages rather than show them. The
    Markdown is derived from the HTML, so the two versions say the same thing.
*)

val of_html : base:string -> string -> string
(** [of_html ~base html] is the content of the [main] element of the page [html]
    as Markdown, or of the [body] (or the whole document) when it has none.
    Headings, paragraphs, lists, tables, quotes and code blocks are kept;
    scripts, drawings, forms, navigation, what is hidden from assistive
    technology, what is marked [data-nosnippet] and what is shown on small
    screens only are left out. A link without text takes its label, a link that
    carries [data-handle], such as one to a person's account, reads as
    [@handle], a link that wraps a heading, as a card does, puts its address on
    that heading, and a link that starts with [/] is made absolute with [base],
    as in [https://example.org]. *)
