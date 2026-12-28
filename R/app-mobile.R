# The return path only accepts uploaded SQLite snapshots. Baselines and
# checkpoints always belong to the server's currently open session.

.app_mobile_linked <- function(rv) {
  !isTRUE(rv$read_only) && !isTRUE(rv$controlled) && is.null(rv$hub) &&
    .is_string(rv$session$out_dir) && nzchar(rv$session$out_dir) &&
    (is.null(rv$store) || !is.null(.app_live_store(rv)))
}

# Prefer the shared copy even when the displayed tab is older. An entry
# that has never been edited may only be materialised in the current tab.
.app_mobile_session <- function(rv) {
  s <- at_goto(.app_store_candidate(rv), rv$cursor)
  if (!is.null(rv$project) &&
      (is.null(.app_live_store(rv)) || is.null(s$projects[[rv$cursor]]))) {
    s$projects[[rv$cursor]] <- rv$project
  }
  s
}

.app_mobile_block <- function(rv) {
  if (isTRUE(rv$read_only)) return("Mobile return is disabled in read-only sessions.")
  if (isTRUE(rv$controlled) || !is.null(rv$hub)) {
    return("Mobile return is disabled while a control service drives the session.")
  }
  st <- rv$store
  if (!.app_mobile_linked(rv) || (!is.null(st) &&
      !identical(st$session$manifest$entry_id, rv$session$manifest$entry_id))) {
    return("The queue changed. Please reload this tab before returning a file.")
  }
  if (is.function(st$mobile_tabs) && st$mobile_tabs() != 1L) {
    return("Close the other tabs connected to this session before returning a file.")
  }
  if (!is.null(rv$staged)) return("Commit or discard the staged partner changes first.")
  if (!requireNamespace("DBI", quietly = TRUE) || !requireNamespace("RSQLite", quietly = TRUE)) {
    return("Install DBI and RSQLite for mobile return.")
  }
  NULL
}

mod_mobile_return_ui <- function(id) {
  ns <- shiny::NS(id)
  shiny::tagList(
    shiny::h5("Return from mobile"),
    shiny::uiOutput(ns("upload_ui")),
    shiny::div(role = "status", shiny::textOutput(ns("message"), inline = TRUE)),
    shiny::uiOutput(ns("review"))
  )
}

.app_mobile_upload <- function(file) {
  # Only Shiny's completed file input provides this data frame. Never use
  # the client-provided filename as a path or accept a local path input.
  if (!is.data.frame(file) || nrow(file) != 1L ||
      !.is_string(file$name) || !grepl("\\.sqlite$", file$name, ignore.case = TRUE) ||
      !.is_string(file$datapath) || !file.exists(file$datapath) ||
      !.app_path_within(file$datapath, tempdir()) || dir.exists(file$datapath) ||
      !isTRUE(file.size(file$datapath) == file$size)) {
    .at_abort("Upload one SQLite file exported from the mobile app.",
              class = "validation", code = "MOBILE_UPLOAD")
  }
  file$datapath
}

.app_mobile_choices <- function(changes, ids) {
  if (!length(ids)) {
    .at_abort("Select at least one change.", class = "validation", code = "EMPTY_SELECTION")
  }
  if (!is.character(ids) || anyDuplicated(ids) ||
      !all(ids %in% as.character(changes$id[changes$allowed]))) {
    .at_abort("The selection contains unavailable changes.",
              class = "validation", code = "MOBILE_SELECTION")
  }
  rows <- changes[changes$id %in% ids, , drop = FALSE]
  resolve <- rows$id[rows$conflict]
  delete <- rows$id[rows$action == "delete"]
  list(accept = rows$id, resolve = resolve, delete = delete,
       confirm = c(if (length(resolve)) paste0("resolve-", resolve),
                   if (length(delete)) paste0("delete-", delete)))
}

.app_mobile_labels <- function(rows) {
  paste0("#", rows$id, " ", rows$action, " / ", rows$entry_id,
         ifelse(is.na(rows$layer) | !nzchar(rows$layer), "", paste0(" / ", rows$layer)),
         ifelse(is.na(rows$roi_id) | !nzchar(rows$roi_id), "", paste0(" / ", rows$roi_id)),
         ifelse(is.na(rows$label) | !nzchar(rows$label), "", paste0(" / ", rows$label)),
         ifelse(rows$action %in% c("status", "style"), paste0(" / ", rows$incoming), ""),
         ifelse(!rows$allowed, " [blocked]", ifelse(rows$conflict, " [conflict]", "")))
}

.app_mobile_roi <- function(snapshot, row) {
  items <- snapshot$rois
  i <- which(items$entry_id == row$entry_id & items$roi_id == row$roi_id)
  if (length(i) == 1L) items[i, , drop = FALSE]
}

.app_mobile_snapshots <- function(stage) {
  list(Baseline = stage$base, Current = stage$current, Mobile = stage$mobile)
}

.app_mobile_plot <- function(stage, id, session = NULL) {
  row <- stage$changes[stage$changes$id == id, , drop = FALSE]
  snaps <- .app_mobile_snapshots(stage)
  shapes <- lapply(snaps, function(x) .app_mobile_roi(x, row)$geometry[[1]])
  present <- !vapply(shapes, is.null, logical(1))
  if (!any(present)) return(.message_plot("No geometry to compare."))
  # Shared axes across the panels preserve offsets and scale. Only the
  # original R session supplies pixels, never the device or upload.
  drawn <- sf::st_sf(
    version = factor(names(snaps)[present], levels = names(snaps)),
    geometry = sf::st_sfc(unname(lapply(shapes[present], sf::st_zm)))
  )
  preview <- if (!is.null(session)) tryCatch({
    i <- match(row$entry_id, session$manifest$entry_id)
    img <- .app_load_project(session, i)$image
    d <- at_dims(img)
    grDevices::as.raster(.view_display_array(img, max_dim = 768L))
  }, error = function(e) NULL)
  if (is.null(preview)) {
    plot <- ggplot2::ggplot(.sf_display_data(drawn)) +
      ggplot2::geom_sf(colour = "#124967", fill = "#8ED8C7", alpha = 0.8) +
      .sf_image_coord()
    if (!is.null(session)) plot <- plot + ggplot2::labs(caption = "Original image unavailable.")
  } else {
    # Negative y and positive tick labels keep the raster upright across
    # ggplot2 versions with and without coord_sf(reverse = "y").
    sf::st_geometry(drawn) <- sf::st_geometry(drawn) * matrix(c(1, 0, 0, -1), 2, 2)
    plot <- ggplot2::ggplot(drawn) +
      ggplot2::annotation_raster(preview, 0, d[1], -d[2], 0) +
      ggplot2::geom_sf(colour = "white", fill = NA, size = 1.5) +
      ggplot2::geom_sf(colour = "#A11456", fill = NA, size = 0.8) +
      ggplot2::coord_sf(xlim = c(0, d[1]), ylim = c(-d[2], 0), expand = FALSE) +
      ggplot2::scale_y_continuous(labels = function(b) -b)
  }
  plot + ggplot2::facet_wrap(~version, nrow = 1, drop = FALSE) +
    ggplot2::labs(x = "x (px)", y = "y (px)") + ggplot2::theme_minimal()
}

.app_mobile_detail <- function(stage, row, ns) {
  snapshots <- .app_mobile_snapshots(stage)
  values <- list(row$before, row$current, row$incoming)
  roi <- row$action %in% c("add", "edit", "review", "delete")
  shiny::tagList(
    shiny::strong(.app_mobile_labels(row)),
    shiny::p(if (!row$allowed) "Blocked." else if (row$conflict) "Conflict.", row$reason),
    shiny::tags$dl(lapply(seq_along(snapshots), function(i) {
      item <- if (roi) .app_mobile_roi(snapshots[[i]], row)
      value <- if (!is.null(item)) {
        paste(item$layer, item$label, item$review_status, item$geometry_fidelity, sep = " / ")
      } else values[[i]]
      shiny::tagList(
        shiny::tags$dt(names(snapshots)[i]),
        shiny::tags$dd(if (.is_string(value) && nzchar(value)) value else "Absent"))
    })),
    if (roi) shiny::tagList(
      shiny::checkboxInput(ns("original"), "Show the original image", value = TRUE),
      shiny::div(style = "overflow-x:auto",
        shiny::div(style = "min-width:600px",
          shiny::plotOutput(ns("comparison"), width = "100%", height = "280px"))))
  )
}

# A successful checkpoint is the only point at which the app adopts the
# returned session. Discard local history and any in-flight canvas target.
.app_mobile_adopt <- function(rv, saved) {
  current <- saved$projects[[rv$cursor]] %||% rv$project
  # The selected rows may all belong to other entries. Refresh the displayed
  # canvas identity even then, so it redraws and rejects old gestures.
  if (.state_revision(current) <= rv$revision) {
    current$meta$annotation_revision <- rv$revision + 1
  }
  # Checkpoint projects can be handle-free. Retain the already open image
  # of the same queue entry without resuming any path from the uploaded file.
  if (is.null(current$image$handle)) current$image <- rv$project$image
  rv$session <- saved
  rv$session_generation <- rv$session_generation + 1
  .app_store_replace(rv)
  rv$history <- list()
  rv$dirty <- list()
  rv$grid <- saved$meta$grid
  rv$last_action <- "mobile_return"
  rv$last_commit <- NULL
  rv$reflection_preview <- NULL
  rv$save_error <- NULL
  rv$last_saved <- Sys.time()
  rv$display_ready <- FALSE
  .state_adopt(rv, current)
}

mod_mobile_return_server <- function(id, rv) {
  shiny::moduleServer(id, function(input, output, session) {
    ns <- session$ns
    staged <- shiny::reactiveVal(NULL)
    pending <- shiny::reactiveVal(NULL)
    token <- shiny::reactiveVal(NULL)
    origin <- shiny::reactiveVal(NULL)
    status <- shiny::reactiveVal("")
    output$message <- shiny::renderText(status())

    clear <- function(text) {
      if (!is.null(pending())) shiny::removeModal()
      staged(NULL)
      pending(NULL)
      token(NULL)
      origin(NULL)
      status(text)
    }
    output$upload_ui <- shiny::renderUI({
      block <- .app_mobile_block(rv)
      if (!is.null(block)) return(shiny::helpText(block))
      limit <- getOption("shiny.maxRequestSize", 5 * 1024^2)
      shiny::tagList(
        shiny::helpText("Upload the edited .sqlite from a linked download of this session.",
                        "The server compares it with its private baseline and current annotations.",
                        "Uploading does not change the session.",
                        if (limit > 0) sprintf("Upload limit: %g MiB.", limit / 1024^2)),
        shiny::fileInput(ns("upload"), "Edited SQLite file", accept = ".sqlite")
      )
    })
    shiny::observeEvent(input$upload, {
      clear("")
      block <- .app_mobile_block(rv)
      if (!is.null(block)) return(status(block))
      result <- tryCatch({
        path <- .app_mobile_upload(input$upload)
        at_stage_mobile(.app_mobile_session(rv), path)
      }, error = identity)
      if (inherits(result, "error")) {
        return(status(paste("Comparison failed. Check the file, the original session",
                            "and its mobile receipt.", .app_mobile_error(result))))
      }
      if (!is.null(result$receipt)) return(status("This return was already processed."))
      if (!nrow(result$changes)) return(status("No mobile changes to review."))
      origin(c(.state_stamp(rv), list(generation = rv$session_generation)))
      token(.uuid())
      staged(result)
    }, priority = 10)

    # Invalidate the entire selection if another tab joins or the live entry
    # changes. The commit handler checks again, independent of observer order.
    current <- function() {
      stamp <- origin()
      is.null(.app_mobile_block(rv)) && !is.null(stamp) &&
        identical(stamp$generation, rv$session_generation) && .state_matches(rv, stamp)
    }
    shiny::observe({
      if (!is.null(staged()) && !current()) {
        clear("Session changed. Upload the file again to compare the latest state.")
      }
    })
    shiny::observeEvent(input$discard, clear("Comparison discarded."))
    output$review <- shiny::renderUI({
      stage <- staged()
      if (is.null(stage)) return(NULL)
      rows <- stage$changes
      choices <- stats::setNames(as.character(rows$id), .app_mobile_labels(rows))
      shiny::tagList(
        shiny::p(sprintf("%d changes, %d conflicts, %d blocked.",
                         nrow(rows), sum(rows$conflict), sum(!rows$allowed))),
        shiny::helpText("Check the original image before accepting a mobile review.",
                        "Select any required new layers and labels explicitly."),
        shiny::selectInput(ns("inspect"), "Inspect a change", choices,
                           selectize = FALSE, width = "100%"),
        shiny::uiOutput(ns("detail")),
        if (any(rows$allowed)) shiny::tagList(
          shiny::div(style = "max-height: 16rem; overflow: auto; overflow-wrap: anywhere",
            shiny::checkboxGroupInput(ns(paste0("accept_", token())),
              "Apply only the changes you select", choices[rows$allowed],
              selected = character(), width = "100%")),
          shiny::textInput(ns("reviewer"), "Reviewer", value = ""),
          shiny::tags$input(id = ns("token"), type = "hidden", value = token()),
          .at_action(ns("check"), "Review selection", class = "btn-primary",
                     fields = list(token = ns("token"), reviewer = ns("reviewer")))),
        shiny::actionButton(ns("discard"), "Discard comparison")
      )
    })
    inspected <- shiny::reactive({
      stage <- staged()
      shiny::req(stage, .is_string(input$inspect))
      i <- match(input$inspect, as.character(stage$changes$id))
      shiny::req(!is.na(i))
      stage$changes[i, , drop = FALSE]
    })
    output$detail <- shiny::renderUI(.app_mobile_detail(staged(), inspected(), ns))
    output$comparison <- shiny::renderPlot({
      row <- inspected()
      shiny::req(row$action %in% c("add", "edit", "review", "delete"))
      .app_mobile_plot(staged(), row$id,
                       if (isTRUE(input$original)) .app_mobile_session(rv))
    })

    shiny::observeEvent(input$check, {
      ev <- .state_event(rv, input$check, fields = c("token", "reviewer"))
      shiny::req(ev, current(), identical(ev$payload$token, token()))
      reviewer <- trimws(ev$payload$reviewer)
      if (!nzchar(reviewer)) return(status("Enter the reviewer's name."))
      rows <- staged()$changes
      take <- tryCatch(.app_mobile_choices(rows, input[[paste0("accept_", token())]]),
                       error = identity)
      if (inherits(take, "error")) return(status(.app_error_text(take)))
      take$token <- .uuid()
      take$reviewer <- reviewer
      pending(take)
      status("")
      selected <- rows[rows$id %in% take$accept, , drop = FALSE]
      alerts <- c(if (length(take$resolve)) paste("Use mobile over current for #", take$resolve),
                  if (length(take$delete)) paste("Delete ROI for #", take$delete))
      shiny::showModal(shiny::modalDialog(
        title = "Confirm mobile return",
        shiny::p(sprintf("Reviewer: %s", reviewer)),
        shiny::p("This saves a checkpoint of the entire session, including other unsaved edits,",
                 "and clears undo and redo history."),
        shiny::strong("This closes the transfer. Skipped changes require a new export."),
        shiny::tags$ul(lapply(.app_mobile_labels(selected), shiny::tags$li)),
        if (length(alerts)) shiny::checkboxGroupInput(ns(paste0("confirm_", take$token)),
          "Confirm each conflict and deletion separately",
          stats::setNames(take$confirm, alerts), selected = character(), width = "100%"),
        shiny::tags$input(id = ns("confirmation"), type = "hidden", value = take$token),
        footer = shiny::tagList(
          shiny::actionButton(ns("cancel"), "Back to review"),
          .at_action(ns("commit"), "Commit and save", class = "btn-primary",
                     fields = list(token = ns("confirmation"))))
      ))
    })
    shiny::observeEvent(input$cancel, {
      pending(NULL)
      shiny::removeModal()
    })
    shiny::observeEvent(input$commit, {
      ev <- .state_event(rv, input$commit, fields = "token")
      take <- pending()
      shiny::req(ev, take, identical(ev$payload$token, take$token), current())
      if (!setequal(input[[paste0("confirm_", take$token)]], take$confirm)) {
        return(.app_notify("Confirm every selected conflict and deletion.", type = "warning"))
      }
      pending(NULL)
      shiny::removeModal()
      if (!is.function(rv$save_callback) || !isTRUE(rv$display_ready)) {
        return(status("The image or checkpoint writer is unavailable. Check Annotate first."))
      }
      saved <- tryCatch(at_commit_mobile(.app_mobile_session(rv), staged(),
        accept = take$accept, reviewer = take$reviewer, resolve = take$resolve,
        delete = take$delete, save = TRUE, .save = rv$save_callback), error = identity)
      if (inherits(saved, "error")) {
        return(clear(paste("Commit failed. Upload again to compare the latest state.",
                           .app_mobile_error(saved))))
      }
      clear("Selected mobile changes committed. Session saved.")
      .app_mobile_adopt(rv, saved)
    })
  })
}

# Avoid echoing filesystem details from database, receipt or checkpoint errors.
.app_mobile_error <- function(e) {
  if (.is_string(e$code) && grepl("^[A-Z0-9_]+$", e$code)) paste0("(", e$code, ")") else ""
}
