open Soup

type rule =
  | No_language
  | Image_without_alt
  | Unnamed_link
  | Unnamed_button
  | Unlabelled_control
  | Untitled_frame
  | Duplicate_id
  | Dangling_reference of string
  | Hidden_focusable
  | Skipped_heading
  | Unnamed_drawing
  | Unknown_aria
  | Unknown_role
  | Main_landmark
  | Unnamed_navigation
  | Positive_tabindex
  | List_child

let pp_rule ppf = function
  | No_language -> Format.pp_print_string ppf "the document has no language"
  | Image_without_alt ->
      Format.pp_print_string ppf "an image has no alt attribute"
  | Unnamed_link -> Format.pp_print_string ppf "a link has no name"
  | Unnamed_button -> Format.pp_print_string ppf "a button has no name"
  | Unlabelled_control ->
      Format.pp_print_string ppf "a form control has no label"
  | Untitled_frame -> Format.pp_print_string ppf "a frame has no title"
  | Duplicate_id -> Format.pp_print_string ppf "an id is used twice"
  | Dangling_reference a -> Format.fprintf ppf "%s names a missing element" a
  | Hidden_focusable ->
      Format.pp_print_string ppf "a hidden element can take the focus"
  | Skipped_heading -> Format.pp_print_string ppf "a heading skips a level"
  | Unnamed_drawing ->
      Format.pp_print_string ppf "a drawing is neither hidden nor named"
  | Unknown_aria -> Format.pp_print_string ppf "an aria attribute is unknown"
  | Unknown_role -> Format.pp_print_string ppf "a role is unknown"
  | Main_landmark ->
      Format.pp_print_string ppf "the page does not have one main landmark"
  | Unnamed_navigation ->
      Format.pp_print_string ppf "one of several navigations has no name"
  | Positive_tabindex ->
      Format.pp_print_string ppf "tabindex puts an element out of order"
  | List_child ->
      Format.pp_print_string ppf "a list has a child that is not an item"

type error = { path : string; rule : rule; element : string }

let path e = e.path
let rule e = e.rule
let element e = e.element

let pp_error ppf e =
  Format.fprintf ppf "%s: %a: %s" e.path pp_rule e.rule e.element

let attr = attribute
let is_true a el = attr a el = Some "true"

let rec aria_hidden el =
  is_true "aria-hidden" el
  || match parent el with Some p -> aria_hidden p | None -> false

let by_id soup id = soup $? Printf.sprintf "[id=%S]" id

let ids soup a el =
  match attr a el with
  | None -> []
  | Some v ->
      String.split_on_char ' ' v
      |> List.filter (( <> ) "")
      |> List.map (fun id -> by_id soup id)

let rec name_of soup el =
  let referenced =
    ids soup "aria-labelledby" el
    |> List.filter_map (Option.map (text_of soup))
    |> String.concat " "
  in
  let pick l = List.find_opt (fun s -> String.trim s <> "") l in
  Option.value ~default:""
    (pick
       [
         referenced;
         Option.value (attr "aria-label" el) ~default:"";
         text_of soup el;
         Option.value (attr "title" el) ~default:"";
       ])
  |> String.trim

and text_of soup el =
  children el |> to_list
  |> List.map (fun n ->
      match Soup.element n with
      | None -> String.concat "" (texts n)
      | Some e when is_true "aria-hidden" e -> ""
      | Some e when name e = "img" -> Option.value (attr "alt" e) ~default:""
      | Some e when name e = "svg" -> (
          match (attr "aria-label" e, e $? "title") with
          | Some l, _ -> l
          | None, Some t -> String.concat "" (texts t)
          | None, None -> "")
      | Some e -> name_of soup e)
  |> String.concat " "

(* The start of the element, on one line, short enough to read in a report. *)
let describe el =
  let s = String.concat " " (String.split_on_char '\n' (to_string el)) in
  if String.length s > 160 then String.sub s 0 160 ^ "..." else s

let focusable =
  [
    "a[href]";
    "button";
    "input";
    "select";
    "textarea";
    "summary";
    "iframe";
    "[tabindex]";
  ]

(* WAI-ARIA 1.2's global and widget states and properties. *)
let known_aria =
  [
    "aria-activedescendant";
    "aria-atomic";
    "aria-autocomplete";
    "aria-busy";
    "aria-checked";
    "aria-colcount";
    "aria-colindex";
    "aria-colspan";
    "aria-controls";
    "aria-current";
    "aria-describedby";
    "aria-details";
    "aria-disabled";
    "aria-errormessage";
    "aria-expanded";
    "aria-flowto";
    "aria-haspopup";
    "aria-hidden";
    "aria-invalid";
    "aria-keyshortcuts";
    "aria-label";
    "aria-labelledby";
    "aria-level";
    "aria-live";
    "aria-modal";
    "aria-multiline";
    "aria-multiselectable";
    "aria-orientation";
    "aria-owns";
    "aria-placeholder";
    "aria-posinset";
    "aria-pressed";
    "aria-readonly";
    "aria-relevant";
    "aria-required";
    "aria-roledescription";
    "aria-rowcount";
    "aria-rowindex";
    "aria-rowspan";
    "aria-selected";
    "aria-setsize";
    "aria-sort";
    "aria-valuemax";
    "aria-valuemin";
    "aria-valuenow";
    "aria-valuetext";
  ]

(* WAI-ARIA 1.2's roles that are not abstract. *)
let known_roles =
  [
    "alert";
    "alertdialog";
    "application";
    "article";
    "banner";
    "blockquote";
    "button";
    "caption";
    "cell";
    "checkbox";
    "code";
    "columnheader";
    "combobox";
    "complementary";
    "contentinfo";
    "definition";
    "deletion";
    "dialog";
    "document";
    "emphasis";
    "feed";
    "figure";
    "form";
    "generic";
    "grid";
    "gridcell";
    "group";
    "heading";
    "img";
    "insertion";
    "link";
    "list";
    "listbox";
    "listitem";
    "log";
    "main";
    "marquee";
    "math";
    "menu";
    "menubar";
    "menuitem";
    "menuitemcheckbox";
    "menuitemradio";
    "meter";
    "navigation";
    "none";
    "note";
    "option";
    "paragraph";
    "presentation";
    "progressbar";
    "radio";
    "radiogroup";
    "region";
    "row";
    "rowgroup";
    "rowheader";
    "scrollbar";
    "search";
    "searchbox";
    "separator";
    "slider";
    "spinbutton";
    "status";
    "strong";
    "subscript";
    "superscript";
    "switch";
    "tab";
    "table";
    "tablist";
    "tabpanel";
    "term";
    "textbox";
    "time";
    "timer";
    "toolbar";
    "tooltip";
    "tree";
    "treegrid";
    "treeitem";
  ]

let rules soup =
  (* In document order, for a list of selectors. *)
  let all sels =
    match sels with
    | [ one ] -> soup $$ one |> to_list
    | _ ->
        List.filter
          (fun e -> List.exists (fun s -> matches_selector soup s e) sels)
          (soup $$ "*" |> to_list)
  in
  let exposed sels = List.filter (fun e -> not (aria_hidden e)) (all sels) in
  let unnamed sels =
    List.filter (fun e -> name_of soup e = "") (exposed sels)
  in
  let duplicated =
    let seen = Hashtbl.create 64 in
    List.filter
      (fun e ->
        let id = R.attribute "id" e in
        let dup = Hashtbl.mem seen id in
        Hashtbl.replace seen id ();
        dup)
      (all [ "[id]" ])
  in
  let dangling a =
    ( Dangling_reference a,
      List.filter
        (fun e -> List.exists Option.is_none (ids soup a e))
        (all [ Printf.sprintf "[%s]" a ]) )
  in
  let unlabelled =
    List.filter
      (fun e ->
        let typ = Option.value (attr "type" e) ~default:"text" in
        let labelled =
          (match attr "id" e with
            | Some id -> soup $? Printf.sprintf "label[for=%S]" id <> None
            | None -> false)
          || List.exists (fun p -> name p = "label") (ancestors e |> to_list)
          || name_of soup e <> ""
        in
        (not (List.mem typ [ "hidden"; "submit"; "button"; "image" ]))
        && not labelled)
      (exposed [ "input"; "select"; "textarea" ])
  in
  let skipped_levels =
    let level e = Char.code (name e).[1] - Char.code '0' in
    let _, bad =
      List.fold_left
        (fun (prev, bad) h ->
          let l = level h in
          (l, if l > prev + 1 then h :: bad else bad))
        (0, [])
        (exposed [ "h1"; "h2"; "h3"; "h4"; "h5"; "h6" ])
    in
    List.rev bad
  in
  let unknown_aria =
    List.filter
      (fun e ->
        fold_attributes
          (fun bad k _ ->
            bad
            || String.starts_with ~prefix:"aria-" k
               && not (List.mem k known_aria))
          false e)
      (all [ "*" ])
  in
  let navs = exposed [ "nav" ] in
  [
    (No_language, if all [ "html[lang]" ] = [] then all [ "html" ] else []);
    (Image_without_alt, all [ "img:not([alt])" ]);
    (Unnamed_link, unnamed [ "a[href]" ]);
    (Unnamed_button, unnamed [ "button"; "[role=button]" ]);
    (Unlabelled_control, unlabelled);
    (Untitled_frame, all [ "iframe:not([title])" ]);
    (Duplicate_id, duplicated);
    dangling "aria-labelledby";
    dangling "aria-describedby";
    dangling "aria-controls";
    ( Hidden_focusable,
      List.filter
        (fun e -> aria_hidden e && attr "tabindex" e <> Some "-1")
        (all focusable) );
    (Skipped_heading, skipped_levels);
    ( Unnamed_drawing,
      List.filter
        (fun e ->
          attr "aria-label" e = None
          && attr "aria-labelledby" e = None
          && e $? "title" = None
          && not (List.mem (attr "role" e) [ Some "presentation"; Some "none" ]))
        (exposed [ "svg" ]) );
    (Unknown_aria, unknown_aria);
    ( Unknown_role,
      List.filter
        (fun e ->
          (* A role attribute lists fallbacks; [doc-] roles are DPUB-ARIA's, as
             on a footnote. *)
          let known r =
            List.mem r known_roles || String.starts_with ~prefix:"doc-" r
          in
          not
            (List.exists known
               (String.split_on_char ' ' (R.attribute "role" e)
               |> List.filter (( <> ) ""))))
        (all [ "[role]" ]) );
    ( Main_landmark,
      match all [ "main" ] with [ _ ] -> [] | [] -> all [ "body" ] | l -> l );
    ( Unnamed_navigation,
      if List.length navs < 2 then []
      else
        List.filter
          (fun e ->
            attr "aria-label" e = None && attr "aria-labelledby" e = None)
          navs );
    ( Positive_tabindex,
      List.filter
        (fun e ->
          match int_of_string_opt (String.trim (R.attribute "tabindex" e)) with
          | Some n -> n > 0
          | None -> false)
        (all [ "[tabindex]" ]) );
    ( List_child,
      List.concat_map
        (fun l ->
          children l |> elements |> to_list
          |> List.filter (fun c ->
              attr "role" c <> Some "listitem"
              && name c <> "li"
              && not (aria_hidden c)))
        (all [ "[role=list]" ]) );
  ]

let accessibility ~path html =
  let soup = parse html in
  List.concat_map
    (fun (rule, elements) ->
      List.map (fun e -> { path; rule; element = describe e }) elements)
    (rules soup)
