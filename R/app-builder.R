# The app builder: at_app() returns a shiny.appobj built entirely from package
# code and explicit arguments, so it can be embedded, tested with
# shiny::testServer() or run by at_annotate(). No global option is used as an
# integration channel.
#
# Cross-module state lives in one reactiveValues object `rv`:
#   session, cursor, project      queue, current index, current image project
#   entry_id, revision            identity of the live project (app-state.R)
#   history, dirty                per-entry undo/redo stacks and unsaved flags
#   session_generation            queue replacement counter
#   load_project, save_callback   image loader and checkpoint writer
#   display_ready, display_error  canvas decode handshake
#   recovery_queue                previous queue kept after a folder load
#   store, hub, controlled        app-level store shared by tabs; attached hub
#   tool, active_layer, active_label, mask_type, overlap
#   undo, redo                    history of the current entry
#   saved, save_error, last_saved "saved" | "saving" | "unsaved" | "unavailable"
#   read_only                     edits disabled
#   view                          band view list(operation, bands, params) or NULL
#   probe, selection, viewport    last probed pixel, selected ROI ids, view bounds
#   overlay_on, overlay_alpha     mask overlay on the canvas
#   staged, last_commit           staged partner patch and last commit receipt
#   last_action                   last transition name
#   fit_bounds                    bounds requested by a controller
#   paste_forward, trigger_save, trigger_help   keyboard event relays

.annotate_pkgs <- c("shiny", "bslib", "htmlwidgets", "shinyjs")

.check_app_pkgs <- function(call = rlang::caller_env()) {
  missing_pkgs <- .annotate_pkgs[!vapply(.annotate_pkgs, requireNamespace, logical(1),
                                         quietly = TRUE)]
  if (length(missing_pkgs) > 0L) {
    .at_abort(
      c("The annotation app requires packages not currently installed.",
        "x" = "Missing: {.pkg {missing_pkgs}}.",
        "i" = "Install with {.code install.packages(c({paste0('\"', missing_pkgs, '\"', collapse = ', ')}))}."),
      class = "capability", code = "CAPABILITY_UNAVAILABLE", call = call
    )
  }
  invisible(TRUE)
}

# Normalise what to annotate into an annot_session. Without `out_dir`, each
# session gets its own temporary folder, so two launches in one R process never
# share (and overwrite) one `_session.rds`. A project or image is kept as the
# session's first entry (with its pixels), not re-read from its source.
.to_session <- function(x, labels, layers, out_dir, call = rlang::caller_env()) {
  od <- out_dir %||% .session_out_dir()
  if (inherits(x, "annot_session")) {
    return(x)
  }
  if (is.null(x)) {
    return(at_example_session(3, call = call))
  }
  if (inherits(x, "annot_project")) {
    .validate_project_structure(x)
    entry_id <- x$meta$entry_id %||% .new_identity_id("entry")
    x$meta$entry_id <- entry_id
    if (!grepl("^(?:/|[A-Za-z]:[/\\\\]|\\\\\\\\)", path.expand(od), perl = TRUE)) od <- file.path(getwd(), od)
    return(new_annot_session(.session_manifest(x$image$source, entry_id), list(x),
                             labels = labels, layer_spec = .normalize_layer_spec(layers, call = call),
                             out_dir = normalizePath(path.expand(od), mustWork = FALSE)))
  }
  if (inherits(x, "annot_image")) {
    p <- at_project(x)
    for (layer in .normalize_layer_spec(layers, call = call)) p <- at_add_layer(p, layer)
    if (!length(p$layers)) p <- at_add_layer(p, at_layer("annotations", labels = labels))
    return(.to_session(p, labels, layers, od, call = call))
  }
  if (is.character(x)) {
    if (length(x) == 1L && dir.exists(x)) {
      x <- as.character(.app_list_images(x, max_depth = 0L))
      if (length(x) == 0L) {
        cli::cli_abort("No supported images found in the directory.", call = call)
      }
    }
    return(at_session(x, labels = labels, layers = layers, out_dir = od, call = call))
  }
  cli::cli_abort(
    c("{.arg x} must be a session, project, image, file paths, a directory, or NULL.",
      "x" = "You supplied {.cls {class(x)[1]}}."),
    call = call
  )
}

# Keep plot and ROI colours separate from the interface palette.
.app_accent <- "#1565c0"

# Bootstrap 5 theme with local/system fonts only (no CDN).
.app_theme <- function() {
  bslib::bs_theme(
    version = 5,
    primary = .app_accent,
    base_font = bslib::font_collection(
      "Inter", "system-ui", "-apple-system", "Segoe UI", "Roboto", "sans-serif"),
    code_font = bslib::font_collection(
      "JetBrains Mono", "ui-monospace", "SFMono-Regular", "Menlo", "monospace"),
    heading_font = bslib::font_collection(
      "JetBrains Mono", "Inter", "system-ui")
  )
}

.app_www <- function() system.file("shiny", "hyperannotatR", "www", package = "hyperannotatR")

.app_ui <- function() {
  shiny::addResourcePath("hyperannotatR-www", .app_www())
  css_hash <- digest::digest(file = file.path(.app_www(), "custom.css"),
                             algo = "sha256")
  region <- function(title, ...) {
    htmltools::tagAppendAttributes(
      bslib::card(...), role = "region", `aria-label` = title
    )
  }
  annotate_page <- bslib::layout_columns(
    class = "at-workspace", col_widths = c(2, 7, 3),
    region(
      "Image queue",
      class = "at-queue",
      bslib::card_header("Queue"),
      mod_queue_ui("queue")
    ),
    region(
      "Drawing tools and image",
      bslib::card_header(class = "at-canvas-header", mod_session_ui("session")),
      mod_staging_ui("staging"),
      mod_canvas_ui("canvas")
    ),
    region(
      "Layer and label settings",
      bslib::card_header("Layers & labels"),
      mod_layers_ui("layers"),
      mod_dimensions_ui("dimensions"),
      mod_context_ui("context"),
      shiny::hr(),
      mod_view_ui("view"),
      shiny::hr(),
      mod_control_status_ui("control"),
      mod_help_ui("help")
    )
  )
  summary_page <- bslib::layout_columns(
    col_widths = c(6, 6),
    bslib::card(bslib::card_header("Mask"), mod_mask_ui("mask")),
    bslib::card(bslib::card_header("Spectra & ROIs"),
                mod_spectrum_ui("spectrum"), shiny::hr(), mod_region_ui("region"),
                shiny::hr(), mod_roitable_ui("roitable"))
  )
  bslib::page_navbar(
    id = "nav",
    window_title = "hyperannotatR",
    theme = .app_theme(),
    fillable = FALSE,
    selected = "Annotate",
    title = shiny::span(
      class = "at-brand",
      .cttir_brand_logo(height = 54, mode = "dark"),
      shiny::span("hyperannotatR", class = "at-brandname")
    ),
    header = shiny::tagList(
      shinyjs::useShinyjs(),
      shiny::tags$link(rel = "stylesheet", type = "text/css",
        href = paste0("hyperannotatR-www/custom.css?v=", substr(css_hash, 1, 12))),
      shiny::tags$style(shiny::HTML(.cttir_brand_text("hsi-app.css"))),
      shiny::tags$script(src = "hyperannotatR-www/keys.js")
    ),
    bslib::nav_panel("About", .page_about()),
    bslib::nav_panel("Workflow", .page_workflow()),
    bslib::nav_panel("Data", mod_data_ui("data")),
    bslib::nav_panel("Dashboard", mod_dashboard_ui("dashboard")),
    bslib::nav_panel("Rating grid", mod_grid_ui("grid")),
    bslib::nav_panel("Annotate", annotate_page),
    bslib::nav_panel("Summary", summary_page),
    bslib::nav_panel("Export", bslib::card(bslib::card_header("Export"), mod_export_ui("export"))),
    bslib::nav_panel("References", .page_references()),
    bslib::nav_panel("Impressum", .page_impressum()),
    bslib::nav_spacer(),
    bslib::nav_item(bslib::input_dark_mode(id = "dark_mode"))
  )
}

# The initial reactive state for a session. Identity, history and checkpoint
# fields are added by .state_init() (app-state.R).
.app_state <- function(sess, read_only = FALSE, view = NULL, store = NULL, generation = 0,
                       hub = NULL) {
  shiny::reactiveValues(
    session = sess, cursor = sess$cursor, project = NULL, store = store, hub = hub,
    grid = sess$meta$grid, hidden_dimensions = character(), layer_display = "all", trigger_flag = NULL,
    controlled = !is.null(hub), tool = "pan", active_layer = NULL, active_label = NULL,
    mask_type = "labelled", overlap = "last", undo = list(), redo = list(), saved = "saved",
    read_only = isTRUE(read_only), view = view, probe = NULL, selection = character(),
    viewport = NULL, overlay_on = FALSE, overlay_alpha = 0.5, staged = NULL,
    last_commit = NULL, last_action = NULL, last_saved = NULL,
    session_generation = generation, fit_bounds = NULL,
    paste_forward = NULL, trigger_save = NULL, trigger_help = NULL
  )
}

# A band view that applies to `img`, or NULL (natural colour) when it does
# not: a cube's band selection never carries over to an image without them.
.app_valid_view <- function(img, view) {
  if (is.null(view)) {
    return(NULL)
  }
  ok <- tryCatch({
    .check_band_view(img, view$operation, view$bands, view$params %||% list())
    TRUE
  }, error = function(e) FALSE)
  if (ok) view else NULL
}

# Open queue entry `i` of `session` (the app's image loader).
.app_load_project <- function(session, i) .materialize_project(session, i)

# Server factory: closes over the explicit session, options and control hub.
# Without a hub, one store per app object is shared by its Shiny sessions, so
# a reload or second tab starts from the latest in-memory state.
.app_server <- function(sess, read_only = FALSE, view = NULL, hub = NULL) {
  force(sess)
  force(read_only)
  force(view)
  force(hub)
  if (!is.null(hub)) hub$session <- .state_identify(hub$session)
  store <- if (is.null(hub)) .app_store(sess) else NULL
  if (!is.null(store)) store$mobile_tabs <- shiny::reactiveVal(0L)
  function(input, output, session) {
    # A mobile return replaces the shared checkpoint. Every other browser
    # must close first, including tabs with their own history and cursor.
    if (!is.null(store)) {
      store$mobile_tabs(shiny::isolate(store$mobile_tabs()) + 1L)
      session$onSessionEnded(function() {
        store$mobile_tabs(shiny::isolate(store$mobile_tabs()) - 1L)
      })
    }
    s0 <- if (!is.null(hub)) hub$session else store$session
    rv <- .app_state(s0, read_only = read_only || isTRUE(hub$read_only), view = view,
                     store = store, generation = if (is.null(store)) 0 else store$generation,
                     hub = hub)
    .state_init(rv, load_project = .app_load_project)

    if (.app_is_temp(s0$out_dir) && !isTRUE(shiny::isolate(rv$read_only))) {
      shiny::showNotification(
        paste("Annotations are saved under a temporary folder that R deletes when it exits:",
              s0$out_dir, "\u2014 pass out_dir to keep them."),
        type = "warning", duration = 15)
    }

    # The browser keeps the live identity for navigation shortcuts and
    # disables edit controls until the canvas reports a decoded image.
    shiny::observe({
      session$sendCustomMessage("annotatr-state", c(.state_stamp(rv), list(
        ready = isTRUE(rv$display_ready), error = rv$display_error)))
    })

    # Observe queue identity changes only; annotation/session writes must not
    # reload the canvas or restart a failed read/save.
    shiny::observeEvent(list(rv$cursor, rv$session_generation), {
      .state_load(rv)
    }, ignoreNULL = FALSE)

    shiny::observeEvent(input$key_next, {
      .state_navigate(rv, rv$cursor + 1L, .state_event(rv, input$key_next, keyboard = TRUE))
    })
    shiny::observeEvent(input$key_prev, {
      .state_navigate(rv, rv$cursor - 1L, .state_event(rv, input$key_prev, keyboard = TRUE))
    })
    shiny::observeEvent(input$key_tool, {
      event <- .state_event(rv, input$key_tool, keyboard = TRUE)
      shiny::req(event, event$payload %in% .canvas_tools)
      if (isTRUE(rv$read_only) && !event$payload %in% .read_only_tools) return()
      rv$tool <- event$payload
    })
    shiny::observeEvent(input$key_label, {
      event <- .state_event(rv, input$key_label, keyboard = TRUE)
      shiny::req(event, rv$active_layer, is.numeric(event$payload))
      labs <- rv$project$layers[[rv$active_layer]]$labels
      if (event$payload <= length(labs)) rv$active_label <- labs[event$payload]
    })
    shiny::observeEvent(input$key_flag, {
      shiny::req(.state_event(rv, input$key_flag, keyboard = TRUE))
      rv$trigger_flag <- Sys.time()
    })
    shiny::observeEvent(input$key_undo, {
      .state_undo(rv, event = .state_event(rv, input$key_undo, keyboard = TRUE))
    })
    shiny::observeEvent(input$key_redo, {
      .state_undo(rv, redo = TRUE, event = .state_event(rv, input$key_redo, keyboard = TRUE))
    })
    shiny::observeEvent(input$key_paste_forward, {
      event <- .state_event(rv, input$key_paste_forward, keyboard = TRUE)
      previous <- .previous_project(rv)
      shiny::req(event, previous)
      .state_mutate(rv, function(p) .copy_forward(previous, p), event, action = "paste_forward")
    })
    shiny::observeEvent(input$key_next_pending, {
      .state_navigate(rv, .state_pending(rv), .state_event(rv, input$key_next_pending, keyboard = TRUE))
    })
    shiny::observeEvent(input$key_export, {
      shiny::req(.state_event(rv, input$key_export, keyboard = TRUE))
      bslib::nav_select("nav", "Export", session = session)
    })
    # Shift+Enter: save the entry as complete, then advance; a failed save
    # neither completes nor advances.
    shiny::observeEvent(input$key_commit_advance, {
      .state_save(rv, complete = TRUE, advance = TRUE,
                  event = .state_event(rv, input$key_commit_advance, keyboard = TRUE))
    })
    shiny::observeEvent(input$key_delete, {
      event <- .state_event(rv, input$key_delete, keyboard = TRUE)
      shiny::req(event, rv$project)
      rt <- at_rois(rv$project)
      if (nrow(rt)) .state_mutate(rv, function(p) at_remove_roi(p, rt$roi_id[nrow(rt)]), event,
                                  action = "delete")
    })
    shiny::observeEvent(input$key_save, {
      .state_save(rv, event = .state_event(rv, input$key_save, keyboard = TRUE))
    })
    shiny::observeEvent(input$key_help, {
      event <- .state_event(rv, input$key_help, keyboard = TRUE)
      if (!is.null(event)) rv$trigger_help <- Sys.time()
    })

    mod_data_server("data", rv)
    mod_dashboard_server("dashboard", rv)
    mod_queue_server("queue", rv)
    mod_canvas_server("canvas", rv)
    mod_layers_server("layers", rv)
    mod_grid_server("grid", rv)
    mod_dimensions_server("dimensions", rv)
    mod_context_server("context", rv)
    .app_grid_watch(rv, session)
    mod_view_server("view", rv)
    mod_mask_server("mask", rv)
    mod_spectrum_server("spectrum", rv)
    mod_region_server("region", rv)
    mod_roitable_server("roitable", rv)
    mod_export_server("export", rv)
    mod_session_server("session", rv)
    mod_staging_server("staging", rv)
    mod_help_server("help", rv)
    mod_control_status_server("control", rv, hub)
    if (!is.null(hub)) {
      .control_app_attach(hub, rv, session)
    }
    # Values read by shinytest2 browser tests (only exposed in test mode).
    shiny::exportTestValues(
      cursor = rv$cursor,
      entry_id = rv$entry_id,
      revision = rv$revision,
      image = if (is.null(rv$project)) NA_character_ else basename(rv$project$image$source),
      n_rois = if (is.null(rv$project)) NA_integer_ else nrow(at_rois(rv$project)),
      annotation_status = .annotation_status(rv),
      view_operation = rv$view$operation %||% "natural",
      overlay_on = isTRUE(rv$overlay_on),
      probe = rv$probe,
      staged = !is.null(rv$staged),
      tool = rv$tool,
      saved = rv$saved
    )
    invisible(rv)
  }
}

#' Build the annotation app as a Shiny app object
#'
#' Construct the batch annotation application from explicit inputs, without
#' launching a browser or touching global options. The result can be run with
#' [shiny::runApp()], embedded in another Shiny application, or exercised in
#' tests; [at_annotate()] is a launcher around it.
#'
#' @param input What to annotate: an [annot_project], [annot_image], a
#'   character vector of image paths, a directory of images, or `NULL`.
#' @param session An [annot_session] to resume. Supply `input` or `session`,
#'   not both; with neither, the bundled example session is used.
#' @param control `"off"` (default; no control service) or an
#'   `at_control_handle` from [at_control_start()] whose session the app then
#'   displays and synchronises with.
#' @param labels,layers,out_dir Passed to [at_session()] when `input` is not a
#'   session.
#' @param read_only Logical; disable all annotation edits (view and inspect
#'   only).
#' @param view Optional initial band view, e.g.
#'   `list(operation = "rgb", bands = c(30, 20, 10))`.
#' @param ... Reserved; must be empty.
#' @param call The calling environment, for error reporting.
#'
#' @details
#' All Shiny sessions of one app object share its in-memory queue: reloading
#' the page or opening a second tab continues from the latest edits instead of
#' the session the app was built with. Edits are stored per queue entry; two
#' tabs editing the same image keep the last edit.
#'
#' Annotations autosave to the session's `out_dir` (unless the session was
#' created with `autosave = FALSE`); the app warns when that folder is inside
#' R's temporary directory, which is deleted when R exits. Before it first
#' replaces an existing `_session.rds` that holds another queue or more ROIs,
#' the app keeps a timestamped `_session-*.previous.rds` copy.
#'
#' The Data page reads folder and handoff paths on the machine running R. The
#' app is meant for local use. Set
#' `options(hyperannotatR.app_root = "/allowed/folder")` to restrict canonical
#' image paths and known ENVI/TIVITA companions to that folder. This is not an
#' operating-system sandbox: custom readers, external references and concurrent
#' filesystem changes need separate controls in a shared deployment.
#'
#' @return A `shiny.appobj`.
#' @family shiny
#' @seealso [at_annotate()], [at_control_start()]
#' @export
#' @examplesIf requireNamespace("shiny", quietly = TRUE) && requireNamespace("bslib", quietly = TRUE) && requireNamespace("shinyjs", quietly = TRUE) && requireNamespace("htmlwidgets", quietly = TRUE)
#' app <- at_app(input = at_example_path("cube"))
#' class(app)
#' if (interactive()) {
#'   shiny::runApp(app)
#' }
at_app <- function(input = NULL, session = NULL, control = "off", labels = character(),
                   layers = NULL, out_dir = NULL, read_only = FALSE, view = NULL, ...,
                   call = rlang::caller_env()) {
  rlang::check_dots_empty(call = call)
  .check_app_pkgs(call = call)
  .check_flag(read_only, call = call)
  hub <- NULL
  if (inherits(control, "at_control_handle")) {
    hub <- .control_hub(control, call = call)
    if (!is.null(input) || !is.null(session)) {
      .at_abort("With a control handle the session comes from the control service; omit {.arg input} and {.arg session}.",
                call = call)
    }
    sess <- hub$session
  } else {
    if (!identical(control, "off")) {
      .at_abort("{.arg control} must be {.val off} or a handle from {.fn at_control_start}.",
                call = call)
    }
    if (!is.null(input) && !is.null(session)) {
      .at_abort("Supply {.arg input} or {.arg session}, not both.", call = call)
    }
    if (!is.null(session)) {
      .check_class(session, "annot_session", call = call)
      sess <- session
    } else {
      sess <- .to_session(input, labels, layers, out_dir, call = call)
    }
  }
  if (!dir.exists(sess$out_dir)) {
    dir.create(sess$out_dir, recursive = TRUE)
  }
  if (!is.null(view) && !is.list(view)) {
    .at_abort("{.arg view} must be a list with {.field operation}, {.field bands} and {.field params}.",
              call = call)
  }
  shiny::shinyApp(
    ui = function(req) .app_ui(),
    server = .app_server(sess, read_only = read_only, view = view, hub = hub),
    onStart = function() shiny::addResourcePath("hyperannotatR-www", .app_www())
  )
}

#' Launch the batch annotation application
#'
#' A launcher around [at_app()]: it builds the app object from explicit
#' arguments and runs it. Nothing is exchanged through global options.
#'
#' @param x What to annotate: an [annot_session], [annot_project], [annot_image],
#'   a character vector of image paths, a directory of images, or `NULL` (opens
#'   the bundled example session).
#' @param labels Character vector of the global label vocabulary.
#' @param layers An [annot_layer], a list of them, or `NULL`. Applied as a
#'   template to every image.
#' @param out_dir Directory for autosave and exports. When `NULL`, a new
#'   folder inside R's temporary directory is used, which R deletes when it
#'   exits; a message says so at launch.
#' @param launch.browser Passed to [shiny::runApp()].
#' @param port Passed to [shiny::runApp()].
#' @param ... Passed to [at_app()] (`control`, `read_only`, `view`).
#' @param call The calling environment, for error reporting.
#'
#' @return Invisible `NULL`. Launches a Shiny application; called for side
#'   effects.
#' @family shiny
#' @seealso [at_app()]
#' @export
#' @examples
#' \donttest{
#' if (interactive()) {
#'   at_annotate(at_example_session(5))
#' }
#' }
at_annotate <- function(x = NULL, labels = character(), layers = NULL,
                        out_dir = NULL, launch.browser = TRUE, port = NULL, ...,
                        call = rlang::caller_env()) {
  .check_app_pkgs(call = call)
  dots <- list(...)
  if (inherits(dots$control, "at_control_handle")) {
    app <- at_app(control = dots$control, read_only = isTRUE(dots$read_only),
                  view = dots$view, call = call)
  } else {
    session <- .to_session(x, labels, layers, out_dir, call = call)
    if (.app_is_temp(session$out_dir) && !isTRUE(dots$read_only)) {
      cli::cli_inform(c(
        "!" = "Annotations will be saved under {.path {session$out_dir}}, inside R's temporary directory.",
        "i" = "R deletes it on exit; pass {.arg out_dir} to keep your work."
      ))
    }
    app <- at_app(session = session, read_only = isTRUE(dots$read_only), view = dots$view,
                  call = call)
  }
  shiny::runApp(app, launch.browser = launch.browser, port = port)
  invisible(NULL)
}
