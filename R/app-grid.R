# App parts for rating grids: the "Rating grid" page (define, version, upload,
# download and import the grid), the clinical context panel and the
# structured feedback form shown when an image is flagged.
#
# Options read by the app:
# * `hyperannotatR.rater`: the rater's name, recorded with grid versions,
#   feedback and context reveals (default: environment variable
#   `HYPERANNOTATR_RATER`).
# * `hyperannotatR.grid_dir`: a folder shared by several app instances; grid
#   versions saved by any instance are picked up by all of them.

.app_rater <- function() {
  r <- getOption("hyperannotatR.rater", default = Sys.getenv("HYPERANNOTATR_RATER", ""))
  if (.is_string(r) && nzchar(r)) r else NA_character_
}

.app_grid_dir <- function() {
  d <- getOption("hyperannotatR.grid_dir", default = NULL)
  if (.is_string(d) && nzchar(d)) d else NULL
}

# Set a session-level meta field in this tab and in the shared store, so a
# save from any tab keeps it.
.app_set_meta <- function(rv, key, value) {
  s <- rv$session
  s$meta[key] <- list(value)
  rv$session <- s
  st <- .app_live_store(rv)
  if (!is.null(st)) st$session$meta[key] <- list(value)
  invisible(NULL)
}

# Make `grid` the grid of the running session: session template, every stored
# project, and the open project (as one undoable edit). Saves when autosave is on.
.app_apply_grid <- function(rv, grid) {
  rv$session <- at_session_grid(rv$session, grid)
  st <- .app_live_store(rv)
  if (!is.null(st)) st$session <- at_session_grid(st$session, grid)
  rv$grid <- grid
  if (!is.null(rv$project)) {
    # Not a drawing edit: applied whether or not the image is on screen yet,
    # and undoable like one.
    project <- .grid_apply_project(rv$project, rv$session$layer_spec)
    if (!identical(project$layers, rv$project$layers)) {
      .state_history(rv, c(rv$undo, list(list(layers = rv$project$layers))), list())
      .state_changed(rv, project, action = "grid")
    }
    if (!(rv$active_layer %||% "") %in% names(rv$project$layers)) {
      rv$active_layer <- names(rv$project$layers)[1]
    }
    lab <- rv$project$layers[[rv$active_layer]]$labels
    if (!(rv$active_label %||% "") %in% lab) rv$active_label <- .first_label(lab)
  }
  if (!isTRUE(rv$read_only)) {
    rv$dirty[[rv$entry_id %||% "grid"]] <- TRUE
    if (isTRUE(rv$session$autosave) && is.function(rv$save_callback)) .state_save(rv)
  }
  invisible(TRUE)
}

# ---- Rating grid page ------------------------------------------------------------

mod_grid_ui <- function(id) {
  ns <- shiny::NS(id)
  bslib::layout_columns(
    col_widths = c(8, 4),
    bslib::card(
      bslib::card_header(shiny::uiOutput(ns("title"), inline = TRUE)),
      shiny::div(class = "at-progress", role = "note",
        "Object of interest: outline with name tag, drawn first. Clinical findings: filled areas. Technical aspects: hatched with a dashed outline, on top.",
        "Changes apply after \u201cSave as new version\u201d, for every rater."),
      shiny::uiOutput(ns("editor")),
      shiny::hr(),
      shiny::h5("Add layer"),
      shiny::div(class = "at-add-row",
        shiny::textInput(ns("new_layer"), "Layer name", placeholder = "e.g. Technical aspects"),
        shiny::selectInput(ns("new_kind"), "Dimension",
                           choices = c("clinical (filled)" = "clinical", "technical (hatched)" = "technical",
                                       "object of interest (outline)" = "object")),
        shiny::selectInput(ns("new_catalogue"), "Labels from catalogue",
                           choices = c("none (add labels below)" = "",
                                       stats::setNames(names(.grid_catalogues),
                                                       vapply(.grid_catalogues, `[[`, "", "title")))),
        shiny::actionButton(ns("add_layer"), "+ Layer")),
      shiny::h5("Add label"),
      shiny::div(class = "at-add-row",
        shiny::uiOutput(ns("label_layer"), inline = TRUE),
        shiny::textInput(ns("new_label"), "Label", placeholder = "e.g. grade 2a"),
        shiny::tags$div(class = "form-group shiny-input-container",
          shiny::tags$label("Colour", `for` = ns("new_colour")),
          shiny::tags$input(id = ns("new_colour"), type = "color", value = "#E8875A",
                            class = "form-control form-control-color",
                            onchange = sprintf("Shiny.setInputValue('%s', this.value)", ns("new_colour")))),
        shiny::actionButton(ns("add_label"), "+ Label")),
      shiny::hr(),
      shiny::h5("Clinical context"),
      shiny::checkboxInput(ns("context_enabled"), "Raters may reveal clinical context per image (logged)"),
      shiny::textInput(ns("context_title"), "Clinical context heading"),
      shiny::uiOutput(ns("context_items")),
      shiny::div(class = "at-add-row",
        shiny::actionButton(ns("save"), "Save as new version", class = "btn-primary"),
        shiny::actionButton(ns("discard"), "Discard changes"),
        shiny::actionButton(ns("template"), "Start from burn template")),
      shiny::uiOutput(ns("status"))
    ),
    bslib::card(
      bslib::card_header("Exchange"),
      shiny::h5("Download"),
      shiny::div(class = "at-add-row",
        shiny::downloadButton(ns("dl_json"), "JSON"),
        shiny::downloadButton(ns("dl_xlsx"), "XLSX")),
      shiny::h5("Upload a grid"),
      shiny::fileInput(ns("upload"), NULL, accept = c(".json", ".xlsx")),
      shiny::h5("Import labels from another tool"),
      shiny::selectInput(ns("import_format"), "Format", choices = c(
        "Detect" = "auto", "COCO categories (JSON)" = "coco",
        "Label Studio configuration (XML)" = "labelstudio", "CVAT labels (JSON)" = "cvat")),
      shiny::textInput(ns("import_technical"), "Layers to treat as technical (comma separated)"),
      shiny::fileInput(ns("import"), NULL, accept = c(".json", ".xml")),
      shiny::div(class = "at-progress", role = "note",
        "Uploads and imports replace the draft; nothing changes until you save a new version."),
      shiny::hr(),
      shiny::h5("Feedback form"),
      shiny::uiOutput(ns("feedback"))
    )
  )
}

mod_grid_server <- function(id, rv) {
  shiny::moduleServer(id, function(input, output, session) {
    .state_init(rv)
    draft <- shiny::reactiveVal(shiny::isolate(rv$session$meta$grid) %||% at_grid())
    dirty <- shiny::reactiveVal(FALSE)
    set_draft <- function(g) {
      draft(g)
      dirty(TRUE)
      shiny::updateCheckboxInput(session, "context_enabled", value = isTRUE(g$context$enabled))
      shiny::updateTextInput(session, "context_title", value = g$context$title)
    }
    shiny::observe({
      g <- shiny::isolate(draft())
      shiny::updateCheckboxInput(session, "context_enabled", value = isTRUE(g$context$enabled))
      shiny::updateTextInput(session, "context_title", value = g$context$title)
    })
    # A grid saved elsewhere replaces an unchanged draft.
    shiny::observeEvent(rv$grid, {
      if (!isTRUE(dirty()) && !is.null(rv$grid)) {
        draft(rv$grid)
        shiny::updateCheckboxInput(session, "context_enabled", value = isTRUE(rv$grid$context$enabled))
        shiny::updateTextInput(session, "context_title", value = rv$grid$context$title)
      }
    })
    editable <- shiny::reactive(!isTRUE(rv$read_only))

    output$title <- shiny::renderUI({
      cur <- rv$grid
      shiny::span(
        sprintf("Rating grid \u2014 %s", draft()$name),
        if (!is.null(cur)) shiny::span(class = "badge bg-secondary",
          sprintf("in use: version %d%s%s", cur$version,
                  if (!is.null(cur$modified_by)) paste0(" by ", cur$modified_by) else "",
                  if (!is.null(cur$modified_at)) paste0(", ", sub("T", " ", substr(cur$modified_at, 1, 16))) else ""))
        else shiny::span(class = "badge bg-warning", "no grid in use"),
        if (isTRUE(dirty())) shiny::span(class = "badge bg-info", "unsaved changes"))
    })

    output$editor <- shiny::renderUI({
      g <- draft()
      if (!length(g$layers)) return(shiny::p("No layers yet."))
      cards <- lapply(seq_along(g$layers), function(i) {
        l <- g$layers[[i]]
        chips <- lapply(seq_along(l$labels), function(j) {
          shiny::span(class = "at-grid-chip",
            shiny::span(class = paste("at-grid-swatch", switch(l$kind, technical = "at-grid-hatched",
                                                               object = "at-grid-outline", "")),
                        style = sprintf("--sw:%s", l$colours[[j]])),
            l$labels[[j]],
            shiny::tags$button(type = "button", class = "btn btn-link btn-sm at-grid-x",
              title = "Remove label", `aria-label` = paste("Remove label", l$labels[[j]]),
              onclick = sprintf("Shiny.setInputValue('%s', {layer: %d, label: %d}, {priority: 'event'})",
                                session$ns("remove_label"), i, j), "\u00d7"))
        })
        shiny::div(class = paste("at-grid-layer", paste0("at-grid-", l$kind)),
          shiny::div(class = "at-grid-layer-head",
            shiny::strong(l$name), " ",
            shiny::span(class = "badge bg-light text-dark",
                        switch(l$kind, technical = "technical \u00b7 hatched",
                               object = "object of interest \u00b7 outline", "clinical \u00b7 filled")),
            shiny::tags$button(type = "button", class = "btn btn-link btn-sm",
              onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'})", session$ns("move_up"), i),
              title = "Move up", `aria-label` = paste("Move layer up:", l$name), "\u2191"),
            shiny::tags$button(type = "button", class = "btn btn-link btn-sm",
              onclick = sprintf("Shiny.setInputValue('%s', %d, {priority: 'event'})", session$ns("remove_layer"), i),
              title = "Remove layer", `aria-label` = paste("Remove layer", l$name), "Remove layer")),
          shiny::div(class = "at-grid-chips", if (length(chips)) chips else shiny::em("no labels")))
      })
      shiny::tagList(cards, shiny::tags$details(class = "at-grid-preview",
        shiny::tags$summary("Preview as table"), shiny::tableOutput(session$ns("table"))))
    })
    output$table <- shiny::renderTable(as.data.frame(at_grid_table(draft()))[, c("layer", "layer_kind", "label", "code", "colour", "style")])
    output$label_layer <- shiny::renderUI({
      shiny::selectInput(session$ns("label_layer_sel"), "Layer", choices = names(draft()$layers),
                         selected = shiny::isolate(input$label_layer_sel))
    })
    # Context items: those configured in the draft plus those with data in
    # this session. Each gets a "show" switch, a label and a confirmation flag.
    ctx_ids <- shiny::reactive({
      conf <- vapply(draft()$context$items %||% list(), `[[`, "", "id")
      data <- names(rv$session$meta$context %||% list())
      if (is.character(rv$session$meta$context)) data <- "context"
      unique(c(conf, data))
    })
    output$context_items <- shiny::renderUI({
      ids <- ctx_ids()
      if (!length(ids)) {
        return(shiny::div(class = "at-progress", role = "note",
                          "This session has no clinical context data."))
      }
      unconfigured <- is.null(draft()$context$items)
      items <- draft()$context$items %||% list()
      conf <- stats::setNames(items, vapply(items, `[[`, "", "id"))
      shiny::tags$table(class = "table table-sm at-context-config",
        shiny::tags$thead(shiny::tags$tr(shiny::tags$th("Offer"), shiny::tags$th("Item"),
          shiny::tags$th("Button label"), shiny::tags$th("Confirm before showing"))),
        shiny::tags$tbody(lapply(seq_along(ids), function(k) {
          id <- ids[k]; it <- conf[[id]]
          shiny::tags$tr(
            shiny::tags$td(shiny::checkboxInput(session$ns(paste0("ctx_on_", k)), NULL,
                                                value = !is.null(it) || unconfigured)),
            shiny::tags$td(shiny::code(id)),
            shiny::tags$td(shiny::textInput(session$ns(paste0("ctx_label_", k)), NULL,
                                            value = it$label %||% id)),
            shiny::tags$td(shiny::checkboxInput(session$ns(paste0("ctx_confirm_", k)), NULL,
                                                value = isTRUE(it$confirm))))
        })))
    })
    # The draft with the context items as currently set in the table.
    with_context <- function(g = draft()) {
      ids <- shiny::isolate(ctx_ids())
      if (!length(ids)) return(g)
      items <- list()
      for (k in seq_along(ids)) {
        on <- shiny::isolate(input[[paste0("ctx_on_", k)]])
        if (is.null(on)) return(g)
        if (isTRUE(on)) {
          items[[length(items) + 1L]] <- at_grid_context_item(
            ids[k], shiny::isolate(input[[paste0("ctx_label_", k)]]) %||% ids[k],
            isTRUE(shiny::isolate(input[[paste0("ctx_confirm_", k)]])))
        }
      }
      g$context$items <- items
      g
    }
    output$feedback <- shiny::renderUI({
      fb <- draft()$feedback
      shiny::tags$ol(lapply(fb, function(q) shiny::tags$li(
        q$text, if (isTRUE(q$multiple)) " (several)" else "", ": ",
        shiny::tags$small(paste(q$options, collapse = " \u00b7 ")))),
        shiny::tags$li("Note (free text)"))
    })

    guard <- function() {
      if (!editable()) {
        shiny::showNotification("Read-only session: the grid cannot be changed.", type = "warning")
        return(FALSE)
      }
      TRUE
    }
    rebuild <- function(layers, g = draft()) {
      tryCatch(set_draft(at_grid(layers, name = g$name, version = g$version, feedback = g$feedback,
                                 context_enabled = isTRUE(g$context$enabled), context_title = g$context$title,
                                 context_items = g$context$items, modified_by = g$modified_by, modified_at = g$modified_at)),
               error = function(e) shiny::showNotification(.app_error_text(e), type = "error"))
    }
    shiny::observeEvent(input$add_layer, {
      shiny::req(guard())
      nm <- trimws(input$new_layer %||% "")
      if (!nzchar(nm)) return()
      if (nm %in% names(draft()$layers)) {
        shiny::showNotification("A layer of that name exists.", type = "warning")
        return()
      }
      cat <- input$new_catalogue %||% ""
      labs <- if (nzchar(cat)) at_grid_catalogue(cat) else character()
      layer <- at_grid_layer(nm, labs, kind = input$new_kind %||% "clinical")
      # Object layers come first, as the region the other layers lie in.
      layers <- unname(draft()$layers)
      rebuild(if (identical(layer$kind, "object")) c(list(layer), layers) else c(layers, list(layer)))
      shiny::updateTextInput(session, "new_layer", value = "")
    })
    shiny::observeEvent(input$add_label, {
      shiny::req(guard())
      ln <- input$label_layer_sel
      lab <- trimws(input$new_label %||% "")
      shiny::req(ln %in% names(draft()$layers))
      if (!nzchar(lab)) return()
      layers <- unname(draft()$layers)
      i <- match(ln, names(draft()$layers))
      l <- layers[[i]]
      if (lab %in% l$labels) return()
      col <- input$new_colour %||% NA_character_
      layers[[i]] <- tryCatch(at_grid_layer(l$name, c(l$labels, lab), kind = l$kind, within = l$within,
                                            colours = c(l$colours, stats::setNames(col, lab))),
                              error = function(e) {
                                shiny::showNotification(.app_error_text(e), type = "error"); NULL })
      shiny::req(layers[[i]])
      rebuild(layers)
      shiny::updateTextInput(session, "new_label", value = "")
    })
    shiny::observeEvent(input$remove_label, {
      shiny::req(guard())
      i <- as.integer(input$remove_label$layer); j <- as.integer(input$remove_label$label)
      layers <- unname(draft()$layers)
      shiny::req(i >= 1L, i <= length(layers), j >= 1L, j <= length(layers[[i]]$labels))
      l <- layers[[i]]
      layers[[i]] <- at_grid_layer(l$name, l$labels[-j], kind = l$kind, within = l$within,
                                   colours = l$colours[-j])
      rebuild(layers)
    })
    shiny::observeEvent(input$remove_layer, {
      shiny::req(guard())
      i <- as.integer(input$remove_layer)
      layers <- unname(draft()$layers)
      shiny::req(i >= 1L, i <= length(layers))
      rebuild(layers[-i])
    })
    shiny::observeEvent(input$move_up, {
      shiny::req(guard())
      i <- as.integer(input$move_up)
      layers <- unname(draft()$layers)
      shiny::req(i >= 2L, i <= length(layers))
      layers[c(i - 1L, i)] <- layers[c(i, i - 1L)]
      rebuild(layers)
    })
    shiny::observeEvent(list(input$context_enabled, input$context_title), {
      g <- draft()
      en <- isTRUE(input$context_enabled); ti <- input$context_title %||% g$context$title
      if (!nzchar(ti)) ti <- g$context$title
      if (identical(en, isTRUE(g$context$enabled)) && identical(ti, g$context$title)) return()
      g$context$enabled <- en
      g$context$title <- ti
      draft(g); dirty(TRUE)
    }, ignoreInit = TRUE)
    shiny::observeEvent(input$discard, {
      draft(rv$grid %||% at_grid()); dirty(FALSE)
      g <- draft()
      shiny::updateCheckboxInput(session, "context_enabled", value = isTRUE(g$context$enabled))
      shiny::updateTextInput(session, "context_title", value = g$context$title)
    })
    shiny::observeEvent(input$template, {
      shiny::req(guard())
      g <- at_grid_burn()
      g$version <- draft()$version
      set_draft(g)
    })
    shiny::observeEvent(input$save, {
      shiny::req(guard())
      g <- with_context()
      dir <- .app_grid_dir()
      newest <- if (!is.null(dir)) tryCatch(at_grid_dir_load(dir), error = function(e) NULL) else NULL
      base <- max(rv$grid$version %||% 0L, newest$version %||% 0L)
      g$version <- as.integer(base + 1L)
      g$modified_by <- if (is.na(.app_rater())) NULL else .app_rater()
      g$modified_at <- .grid_time(Sys.time())
      ok <- tryCatch({
        if (!is.null(dir)) at_grid_dir_save(dir, g)
        TRUE
      }, error = function(e) {
        shiny::showNotification(paste("Grid not saved:", .app_error_text(e)), type = "error", duration = NULL)
        FALSE
      })
      shiny::req(ok)
      .app_apply_grid(rv, g)
      draft(g); dirty(FALSE)
      shiny::showNotification(sprintf("Rating grid version %d saved and in use.", g$version), type = "message")
    })
    output$status <- shiny::renderUI({
      d <- .app_grid_dir()
      shiny::div(class = "at-progress", role = "note",
        if (is.null(d)) "Grid versions are stored with this session."
        else "Grid versions are shared with every rater of this study and logged with name and time.")
    })

    stem <- function() sprintf("rating-grid-v%d", draft()$version)
    output$dl_json <- shiny::downloadHandler(
      filename = function() paste0(stem(), ".json"),
      content = function(file) at_grid_write(with_context(), file, format = "json"))
    output$dl_xlsx <- shiny::downloadHandler(
      filename = function() paste0(stem(), ".xlsx"),
      content = function(file) at_grid_write(with_context(), file, format = "xlsx"))

    shiny::observeEvent(input$upload, {
      shiny::req(guard())
      f <- input$upload
      ext <- tolower(tools::file_ext(f$name))
      g <- tryCatch(at_grid_read(f$datapath, format = ext), error = function(e) {
        shiny::showNotification(paste("Upload refused:", .app_error_text(e)), type = "error"); NULL })
      shiny::req(g)
      g$version <- draft()$version
      set_draft(g)
      shiny::showNotification("Grid loaded into the draft; save it as a new version to use it.")
    })
    shiny::observeEvent(input$import, {
      shiny::req(guard())
      tech <- trimws(strsplit(input$import_technical %||% "", ",", fixed = TRUE)[[1]])
      g <- tryCatch(at_grid_import(input$import$datapath, format = input$import_format %||% "auto",
                                   technical = tech[nzchar(tech)], name = draft()$name),
                    error = function(e) {
                      shiny::showNotification(paste("Import failed:", .app_error_text(e)), type = "error"); NULL })
      shiny::req(g)
      cur <- draft()
      g$version <- cur$version
      g$feedback <- cur$feedback
      g$context <- cur$context
      set_draft(g)
      shiny::showNotification(sprintf("Imported %d layer(s); save as a new version to use them.",
                                      length(g$layers)))
    })
  })
}

# Pick up grid versions saved by other app instances sharing the grid folder.
.app_grid_watch <- function(rv, session) {
  dir <- .app_grid_dir()
  if (is.null(dir)) return(invisible(NULL))
  newest <- shiny::reactivePoll(10000, session,
    checkFunc = function() {
      f <- list.files(dir, pattern = "^grid-v[0-9]+\\.json$", full.names = TRUE)
      if (length(f)) paste(max(basename(f)), max(file.mtime(f))) else ""
    },
    valueFunc = function() tryCatch(at_grid_dir_load(dir), error = function(e) NULL))
  shiny::observe({
    g <- newest()
    shiny::req(g)
    cur <- shiny::isolate(rv$grid)
    if (is.null(cur) || g$version > cur$version) {
      shiny::isolate(.app_apply_grid(rv, g))
      if (!is.null(cur)) {
        .app_notify(sprintf("Rating grid version %d is now in use.", g$version), type = "message")
      }
    }
  })
  invisible(NULL)
}

# ---- Annotate: dimension visibility -----------------------------------------------

mod_dimensions_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::radioButtons(ns("mode"), "Show annotations of",
      choices = c("all layers" = "all", "the current layer only" = "active",
                  "the current and the previous layer" = "previous")),
    shiny::uiOutput(ns("dims")))
}

# The project as the canvas shows it (display options only). The active
# layer is read only when the display depends on it, so switching layers does
# not redraw the canvas when every layer is shown.
.app_display_project <- function(rv) {
  mode <- rv$layer_display %||% "all"
  .display_project(rv$project, rv$hidden_dimensions, mode,
                   if (identical(mode, "all")) NULL else rv$active_layer)
}

mod_dimensions_server <- function(id, rv) {
  shiny::moduleServer(id, function(input, output, session) {
    .state_init(rv)
    output$dims <- shiny::renderUI({
      shiny::req(rv$grid)
      kinds <- unique(vapply(rv$grid$layers, `[[`, "", "kind"))
      if (!length(kinds)) return(NULL)
      shiny::checkboxGroupInput(session$ns("shown"), "Show",
        choices = stats::setNames(kinds, unname(c(object = "object of interest (outline)",
                                                  clinical = "clinical findings (filled)",
                                                  technical = "technical aspects (hatched)")[kinds])),
        selected = setdiff(kinds, shiny::isolate(rv$hidden_dimensions)), inline = TRUE)
    })
    shiny::observeEvent(input$mode, {
      if (input$mode %in% c("all", "active", "previous")) rv$layer_display <- input$mode
    })
    shiny::observeEvent(input$shown, {
      kinds <- unique(vapply(rv$grid$layers, `[[`, "", "kind"))
      rv$hidden_dimensions <- setdiff(kinds, input$shown)
    }, ignoreNULL = FALSE, ignoreInit = TRUE)
  })
}

# ---- Annotate: clinical context ------------------------------------------------------

mod_context_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::uiOutput(ns("panel"))
}

mod_context_server <- function(id, rv) {
  shiny::moduleServer(id, function(input, output, session) {
    .state_init(rv)
    # Items revealed on the current image (reset when the image changes).
    shown <- shiny::reactiveVal(character())
    pending <- shiny::reactiveVal(NULL)
    shiny::observeEvent(rv$entry_id, shown(character()), ignoreNULL = FALSE)
    offered <- shiny::reactive(.context_offered(rv$session, rv$cursor, rv$grid))
    output$panel <- shiny::renderUI({
      g <- rv$grid
      shiny::req(g, isTRUE(g$context$enabled))
      items <- offered()
      open <- shown()
      btn <- function(input_id, id, text, cls) shiny::tags$button(
        type = "button", class = paste("btn btn-sm", cls),
        onclick = sprintf("Shiny.setInputValue('%s', '%s', {priority: 'event'})",
                          session$ns(input_id), id), text)
      shiny::div(class = "at-context",
        shiny::h5(g$context$title),
        if (!length(items)) shiny::div(class = "at-progress", "No clinical context for this image.")
        else shiny::tagList(
          shiny::div(class = "at-progress", role = "note",
                     "Hidden by default. Each item you reveal is recorded with your name and the time."),
          lapply(items, function(it) {
            if (it$id %in% open) {
              shiny::div(class = "at-context-item",
                shiny::div(class = "at-context-label", it$label),
                shiny::div(class = "at-context-text", it$text),
                btn("hide", it$id, "Hide", "btn-outline-secondary"))
            } else {
              shiny::div(class = "at-context-item",
                btn("reveal", it$id, paste("Show", it$label),
                    if (it$confirm) "btn-outline-danger" else "btn-outline-primary"),
                if (it$confirm) shiny::span(class = "at-progress", " (asks for confirmation)"))
            }
          })))
    })
    do_reveal <- function(id) {
      items <- offered()
      it <- Filter(function(x) identical(x$id, id), items)
      shiny::req(length(it) == 1L, rv$entry_id)
      if (!isTRUE(rv$read_only)) {
        log <- .session_log_context(rv$session, rv$cursor, rater = .app_rater(), item = id)
        .app_set_meta(rv, "context_log", log$meta$context_log)
        rv$dirty[[rv$entry_id]] <- TRUE
        if (isTRUE(rv$session$autosave) && is.function(rv$save_callback)) .state_save(rv)
      }
      shown(union(shown(), id))
    }
    shiny::observeEvent(input$reveal, {
      it <- Filter(function(x) identical(x$id, input$reveal), offered())
      shiny::req(length(it) == 1L)
      if (isTRUE(it[[1]]$confirm)) {
        pending(list(id = it[[1]]$id, entry = rv$entry_id))
        shiny::showModal(shiny::modalDialog(
          title = paste("Show", it[[1]]$label, "?"),
          shiny::p("This information may unblind you for this image. Showing it is recorded",
                   "with your name and the time, and cannot be undone."),
          footer = shiny::tagList(shiny::modalButton("Cancel"),
            shiny::actionButton(session$ns("confirm"), paste("Show", it[[1]]$label),
                                class = "btn-danger"))))
      } else {
        do_reveal(it[[1]]$id)
      }
    })
    shiny::observeEvent(input$confirm, {
      p <- pending()
      shiny::removeModal()
      pending(NULL)
      shiny::req(p, identical(p$entry, rv$entry_id))
      do_reveal(p$id)
    })
    shiny::observeEvent(input$hide, shown(setdiff(shown(), input$hide)))
  })
}

# ---- Flag: structured feedback ---------------------------------------------------------

.feedback_modal <- function(ns, questions, image) {
  inputs <- lapply(questions, function(q) {
    id <- ns(paste0("fb_", q$id))
    if (isTRUE(q$multiple)) shiny::checkboxGroupInput(id, q$text, choices = q$options)
    else shiny::radioButtons(id, q$text, choices = q$options, selected = character(0), inline = TRUE)
  })
  shiny::modalDialog(
    title = paste("Flag image", image),
    shiny::div(class = "at-progress", role = "note",
               "Your answers and note are saved with this image and it is marked as flagged."),
    inputs,
    shiny::fileInput(ns("fb_files"), "Attachments (screenshots, PDF, text)", multiple = TRUE,
                     accept = paste0(".", .feedback_file_types), width = "100%"),
    shiny::textAreaInput(ns("fb_note"), "Note", rows = 4, width = "100%",
                         placeholder = "What should others know about this image?"),
    footer = shiny::tagList(shiny::modalButton("Cancel"),
                            shiny::actionButton(ns("fb_submit"), "Save and flag image", class = "btn-primary")),
    easyClose = FALSE, size = "m")
}

# Called from the session module: show the form, save the answers.
.feedback_server <- function(input, session, rv) {
  questions <- function() (rv$grid %||% rv$session$meta$grid)$feedback %||% at_grid_feedback_default()
  open_form <- function() {
    shiny::req(rv$project, !isTRUE(rv$read_only))
    shiny::showModal(.feedback_modal(session$ns, questions(), rv$session$manifest$name[rv$cursor]))
  }
  shiny::observeEvent(input$flag, {
    shiny::req(.state_event(rv, input$flag))
    open_form()
  })
  shiny::observeEvent(rv$trigger_flag, open_form(), ignoreInit = TRUE)
  shiny::observeEvent(input$fb_submit, {
    shiny::req(rv$entry_id, !isTRUE(rv$read_only))
    qs <- questions()
    answers <- stats::setNames(lapply(qs, function(q) as.character(input[[paste0("fb_", q$id)]] %||% character())),
                               vapply(qs, `[[`, "", "id"))
    stamp <- .utc_now()
    files <- tryCatch(
      .feedback_store_files(input$fb_files, rv$session$out_dir, rv$entry_id, stamp),
      error = function(e) {
        shiny::showNotification(paste("Not saved:", .app_error_text(e)), type = "error", duration = NULL)
        NULL
      })
    shiny::req(!is.null(files))
    s <- .session_add_feedback(rv$session, rv$cursor, answers, note = input$fb_note %||% "",
                               rater = .app_rater(), attachments = files, recorded_at = stamp)
    .app_set_meta(rv, "feedback", s$meta$feedback)
    shiny::removeModal()
    .state_status(rv, "flagged")
    if (!isTRUE(rv$session$autosave) || !is.function(rv$save_callback)) {
      .app_notify("Feedback recorded; save the session to keep it.", type = "warning")
    } else {
      .app_notify("Feedback saved; image flagged.", type = "message")
    }
  })
  invisible(NULL)
}
