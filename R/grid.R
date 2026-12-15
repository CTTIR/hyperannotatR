# The annot_grid class: a rating grid, i.e. the annotation scheme shared by
# every rater of a study. A grid groups layers into two dimensions (clinical
# findings and technical aspects), fixes each layer's label vocabulary and
# colours, and carries the structured feedback questionnaire and the clinical
# context setting. Grids are versioned and travel as JSON or XLSX; label sets
# from COCO, Label Studio and CVAT can be imported.

.grid_kinds <- c("object", "clinical", "technical")
.grid_schema_id <- "hyperannotatR-grid-v1"

# Colours for technical labels: hues that differ in lightness, drawn hatched.
.grid_technical_palette <- c("#0072B2", "#56B4E9", "#009E73", "#CC79A7",
                             "#5E3C99", "#1B7F79", "#666666", "#B2577A",
                             "#3D7A2E", "#2C5F8A")
# Colours for object-of-interest labels (drawn as outlines).
# Strong hues that stay visible on dark and bright images.
.grid_object_palette <- c("#0096C7", "#E63980", "#7B2CBF", "#F77F00", "#2A9D8F", "#D62828",
                          "#4361EE", "#8AB17D", "#B5179E")
# Colours for clinical labels without a colour: a light-to-dark ramp.
.grid_clinical_palette <- c("#F2D7B6", "#E0B48F", "#C98E6E", "#A96B57",
                            "#7E4A44", "#56303A")

#' Define one layer of a rating grid
#'
#' @param name Single string; the layer name, unique within the grid.
#' @param labels Character vector of label names (the layer's vocabulary).
#' @param kind `"clinical"` (drawn as filled areas), `"technical"` (drawn
#'   hatched with a dashed outline, on top of clinical layers) or `"object"`
#'   (the object of interest, such as the body region, drawn as an outline
#'   below the others; see [at_grid_catalogue()] for standard labels).
#' @param colours `NULL`, or a character vector of colours, one per label or
#'   named by label. Missing colours are filled from a palette for the kind.
#' @param within `NULL`, or a single string `"layer > label"` naming the region
#'   inside which this layer is meant to be drawn (documentation for raters;
#'   recorded with the grid).
#' @param call The calling environment, for error reporting.
#'
#' @return A list of class `annot_grid_layer`.
#' @family grids
#' @export
#' @examples
#' at_grid_layer("Technical aspects", c("specular reflection", "shadow"),
#'               kind = "technical")
at_grid_layer <- function(name, labels = character(), kind = c("clinical", "technical", "object"),
                          colours = NULL, within = NULL, call = rlang::caller_env()) {
  .check_string(name, call = call)
  name <- trimws(name)
  if (!nzchar(name)) .check_abort("{.arg name} must not be empty.", call = call)
  kind <- rlang::arg_match(kind, call = call)
  labels <- as.character(labels %||% character())
  labels <- trimws(labels)
  if (anyNA(labels) || !all(nzchar(labels))) {
    .check_abort("{.arg labels} must be non-empty strings.", call = call)
  }
  if (anyDuplicated(labels)) {
    .check_abort("{.arg labels} must be unique within a layer.", call = call)
  }
  .check_string(within, allow_null = TRUE, call = call)
  structure(
    list(name = name, kind = kind, labels = labels,
         colours = .grid_colours(labels, colours, kind, call = call),
         within = if (is.null(within) || !nzchar(within)) NULL else within),
    class = "annot_grid_layer"
  )
}

# Resolve a colour per label: named entries win, then positional ones, then
# the kind's palette. Always returns a named "#RRGGBB" vector.
.grid_colours <- function(labels, colours, kind, call = rlang::caller_env()) {
  out <- stats::setNames(rep(NA_character_, length(labels)), labels)
  if (!is.null(colours)) {
    colours <- as.character(colours)
    if (!is.null(names(colours)) && all(nzchar(names(colours)))) {
      hit <- intersect(names(colours), labels)
      out[hit] <- colours[hit]
    } else {
      n <- min(length(colours), length(labels))
      if (n > 0L) out[seq_len(n)] <- colours[seq_len(n)]
    }
  }
  pal <- switch(kind, technical = .grid_technical_palette, object = .grid_object_palette,
                .grid_clinical_palette)
  miss <- which(is.na(out) | !nzchar(out))
  if (length(miss)) out[miss] <- pal[((miss - 1L) %% length(pal)) + 1L]
  vapply(names(out), function(l) .grid_hex(out[[l]], call = call), character(1))
}

.grid_hex <- function(x, call = rlang::caller_env()) {
  rgb <- tryCatch(grDevices::col2rgb(x), error = function(e) NULL)
  if (is.null(rgb)) .check_abort("{.val {x}} is not a colour.", call = call)
  grDevices::rgb(rgb[1], rgb[2], rgb[3], maxColorValue = 255)
}

#' Define a feedback question
#'
#' A question of the structured feedback form that opens when a rater flags
#' an image in the annotation app.
#'
#' @param id Single string; a stable identifier (letters, digits, `_`).
#' @param text The question as shown to raters.
#' @param options Character vector of answer options.
#' @param multiple Logical; whether several options may be chosen.
#' @param call The calling environment, for error reporting.
#' @return A list of class `annot_grid_question`.
#' @family grids
#' @export
#' @examples
#' at_grid_question("use", "Use this image in the analysis?", c("yes", "no"))
at_grid_question <- function(id, text, options, multiple = FALSE,
                             call = rlang::caller_env()) {
  .check_string(id, call = call)
  if (!grepl("^[A-Za-z][A-Za-z0-9_]*$", id)) {
    .check_abort("{.arg id} must start with a letter and hold only letters, digits and {.val _}.",
                 call = call)
  }
  .check_string(text, call = call)
  options <- trimws(as.character(options))
  if (length(options) == 0L || anyNA(options) || !all(nzchar(options)) || anyDuplicated(options)) {
    .check_abort("{.arg options} must be unique, non-empty strings.", call = call)
  }
  .check_flag(multiple, call = call)
  structure(list(id = id, text = text, options = options, multiple = multiple),
            class = "annot_grid_question")
}

#' Define a clinical context item
#'
#' One kind of clinical context raters may reveal per image, such as the time
#' after admission or the outcome. Each item gets its own button in the app;
#' every reveal is recorded with rater, item and time.
#'
#' @param id Single string; the item's key in the session's context data
#'   (see [at_session_context()]).
#' @param label The button and heading text; defaults to `id`.
#' @param confirm Logical; whether the rater must confirm before the item is
#'   shown (for information that unblinds, such as the outcome).
#' @param call The calling environment, for error reporting.
#' @return A list of class `annot_grid_context_item`.
#' @family grids
#' @export
#' @examples
#' at_grid_context_item("outcome", "Outcome (unblinds)", confirm = TRUE)
at_grid_context_item <- function(id, label = id, confirm = FALSE, call = rlang::caller_env()) {
  .check_string(id, call = call)
  if (!nzchar(id)) .check_abort("{.arg id} must not be empty.", call = call)
  .check_string(label, call = call)
  if (!nzchar(trimws(label))) label <- id
  .check_flag(confirm, call = call)
  structure(list(id = id, label = trimws(label), confirm = confirm),
            class = "annot_grid_context_item")
}

#' The default feedback questionnaire
#'
#' @return A list of [at_grid_question()] objects: reason (several allowed),
#'   affected area, confidence (1 to 5) and use in the analysis.
#' @family grids
#' @export
#' @examples
#' vapply(at_grid_feedback_default(), `[[`, "", "text")
at_grid_feedback_default <- function() {
  list(
    at_grid_question("reason", "Reason", multiple = TRUE,
                     c("image quality", "grade uncertain", "region border unclear",
                       "wrong or missing image", "app problem", "other")),
    at_grid_question("area", "Concerns", c("whole image", "selected region", "several regions")),
    at_grid_question("confidence", "Confidence in my annotation (1 = very unsure)",
                     as.character(1:5)),
    at_grid_question("use", "Use this image in the analysis?", c("yes", "with reservations", "no"))
  )
}

#' Create a rating grid
#'
#' A rating grid fixes the annotation scheme that every rater of a study
#' works with: its layers in two dimensions (clinical and technical), their
#' labels and colours, the feedback questionnaire shown when an image is
#' flagged, and whether optional clinical context may be revealed.
#'
#' @param layers A list of [at_grid_layer()] objects.
#' @param name Single string; the grid's name.
#' @param version Positive integer; incremented each time the grid is saved
#'   as a new version.
#' @param feedback A list of [at_grid_question()] objects.
#' @param context_enabled Logical; whether raters may reveal clinical context
#'   per image (collapsed by default; each reveal is logged).
#' @param context_title Heading of the clinical context panel.
#' @param context_items A list of [at_grid_context_item()] objects: which
#'   context items are offered, in which order, with which labels, and which
#'   need a confirmation. `NULL` (not configured) offers every item in the
#'   session's context data under its own name, without confirmation; an
#'   empty list offers none.
#' @param modified_by,modified_at Who saved this version and when (string and
#'   POSIXct or ISO 8601 string); `NULL` when unknown.
#' @param call The calling environment, for error reporting.
#'
#' @return An object of class `annot_grid`.
#' @family grids
#' @export
#' @examples
#' g <- at_grid(list(
#'   at_grid_layer("Burn areas", c("grade 2a", "grade 2b")),
#'   at_grid_layer("Technical aspects", "specular reflection", kind = "technical")
#' ))
#' g
at_grid <- function(layers = list(), name = "Rating grid", version = 1L,
                    feedback = at_grid_feedback_default(), context_enabled = FALSE,
                    context_title = "Clinical context", context_items = NULL, modified_by = NULL,
                    modified_at = NULL, call = rlang::caller_env()) {
  if (inherits(layers, "annot_grid_layer")) layers <- list(layers)
  if (!is.list(layers) || !all(vapply(layers, inherits, logical(1), "annot_grid_layer"))) {
    .check_abort("{.arg layers} must be a list of {.fn at_grid_layer} objects.", call = call)
  }
  nms <- vapply(layers, `[[`, "", "name")
  if (anyDuplicated(nms)) {
    .check_abort("Layer names must be unique; {.val {unique(nms[duplicated(nms)])}} repeat{?s}.",
                 call = call)
  }
  .check_string(name, call = call)
  version <- .check_count(version, call = call)
  if (version < 1L) .check_abort("{.arg version} must be at least 1.", call = call)
  if (inherits(feedback, "annot_grid_question")) feedback <- list(feedback)
  if (!is.list(feedback) || !all(vapply(feedback, inherits, logical(1), "annot_grid_question"))) {
    .check_abort("{.arg feedback} must be a list of {.fn at_grid_question} objects.", call = call)
  }
  ids <- vapply(feedback, `[[`, "", "id")
  if (anyDuplicated(ids)) .check_abort("Feedback question ids must be unique.", call = call)
  .check_flag(context_enabled, call = call)
  .check_string(context_title, call = call)
  if (inherits(context_items, "annot_grid_context_item")) context_items <- list(context_items)
  if (!is.null(context_items) && (!is.list(context_items) ||
      !all(vapply(context_items, inherits, logical(1), "annot_grid_context_item")))) {
    .check_abort("{.arg context_items} must be a list of {.fn at_grid_context_item} objects.", call = call)
  }
  if (anyDuplicated(vapply(context_items, `[[`, "", "id"))) {
    .check_abort("Context item ids must be unique.", call = call)
  }
  .check_string(modified_by, allow_null = TRUE, call = call)
  structure(
    list(schema = .grid_schema_id, name = name, version = as.integer(version),
         layers = stats::setNames(layers, nms), feedback = stats::setNames(feedback, ids),
         context = list(enabled = context_enabled, title = context_title,
                        items = if (is.null(context_items)) NULL else unname(context_items)),
         modified_by = modified_by, modified_at = .grid_time(modified_at)),
    class = "annot_grid"
  )
}

.grid_time <- function(x) {
  if (is.null(x) || (length(x) == 1L && is.na(x))) return(NULL)
  if (inherits(x, "POSIXt")) return(format(x, "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"))
  as.character(x)
}

.check_grid <- function(x, arg = rlang::caller_arg(x), call = rlang::caller_env()) {
  .check_class(x, "annot_grid", arg = arg, call = call)
}

#' A rating grid for burn depth assessment
#'
#' The default grid for burn wound images: an object-of-interest layer naming
#' the body region (ICD-10 T20 to T25), one clinical layer of burn areas
#' (grades 1, 2a, 2b, 3, unclear, and unburned reference skin) and one
#' technical layer (areas not captured orthogonally, reflections, shadows,
#' blood, ointment, dressings or instruments, hair, blur, saturation).
#'
#' @param context_enabled Passed to [at_grid()]; `TRUE` by default so the time
#'   of the image relative to admission can be revealed.
#' @return An [at_grid()].
#' @family grids
#' @export
#' @examples
#' at_grid_table(at_grid_burn())
at_grid_burn <- function(context_enabled = TRUE) {
  at_grid(
    name = "Burn depth",
    layers = list(
      at_grid_layer("Object of interest", kind = "object",
                    labels = at_grid_catalogue("icd10_burn_regions")),
      at_grid_layer("Burn areas (ROI)", kind = "clinical",
                    labels = c("grade 1", "grade 2a", "grade 2b", "grade 3",
                               "grade unclear", "unburned reference skin"),
                    colours = c("#F6C9A0", "#E8875A", "#B8433F", "#5A1E4A",
                                "#9A9A9A", "#5B9E4D")),
      at_grid_layer("Technical aspects", kind = "technical",
                    labels = c("not captured orthogonally", "specular reflection",
                               "shadow", "blood", "ointment", "dressing or instrument",
                               "hair", "out of focus", "saturation"))
    ),
    context_enabled = context_enabled,
    context_title = "Time of image relative to admission"
  )
}

#' @export
format.annot_grid <- function(x, ...) {
  kinds <- vapply(x$layers, `[[`, "", "kind")
  n <- vapply(x$layers, function(l) length(l$labels), integer(1))
  c(sprintf("<annot_grid> %s, version %d", x$name, x$version),
    if (length(kinds)) sprintf("  %s [%s]: %d label%s", names(x$layers), kinds, n,
                               ifelse(n == 1L, "", "s")) else "  (no layers)",
    sprintf("  feedback: %d question%s; clinical context: %s", length(x$feedback),
            if (length(x$feedback) == 1L) "" else "s", if (x$context$enabled) "on" else "off"))
}

#' @export
print.annot_grid <- function(x, ...) {
  cat(format(x, ...), sep = "\n")
  invisible(x)
}

# A stable machine code for a label: lower case ASCII with underscores.
.grid_code <- function(x) {
  x <- iconv(x, to = "ASCII//TRANSLIT", sub = "")
  x <- tolower(gsub("[^A-Za-z0-9]+", "_", x))
  gsub("^_+|_+$", "", x)
}

.grid_kind_style <- function(kind) switch(kind, technical = "hatched", object = "outline", "filled")

#' A rating grid as a table
#'
#' @param grid An [at_grid()].
#' @return A tibble with one row per label: `layer`, `layer_kind`, `within`,
#'   `label`, `code`, `colour`, `style` (`"filled"`, `"hatched"` or
#'   `"outline"`) and `order`.
#' @family grids
#' @export
#' @examples
#' at_grid_table(at_grid_burn())
at_grid_table <- function(grid) {
  .check_grid(grid)
  rows <- lapply(grid$layers, function(l) {
    if (!length(l$labels)) {
      return(tibble::tibble(layer = l$name, layer_kind = l$kind, within = l$within %||% NA_character_,
                            label = NA_character_, code = NA_character_, colour = NA_character_,
                            style = .grid_kind_style(l$kind),
                            order = NA_integer_))
    }
    tibble::tibble(layer = l$name, layer_kind = l$kind, within = l$within %||% NA_character_,
                   label = l$labels, code = .grid_code(l$labels), colour = unname(l$colours),
                   style = .grid_kind_style(l$kind),
                   order = seq_along(l$labels))
  })
  if (!length(rows)) {
    return(tibble::tibble(layer = character(), layer_kind = character(), within = character(),
                          label = character(), code = character(), colour = character(),
                          style = character(), order = integer()))
  }
  do.call(rbind, rows)
}

#' Turn a rating grid into annotation layers
#'
#' Object layers become outlines drawn first (below everything else),
#' clinical layers filled layers, and technical layers hatched layers with a
#' dashed outline drawn on top. Each layer records its dimension in its
#' metadata.
#'
#' @param grid An [at_grid()].
#' @return A list of [annot_layer] objects, usable as `layers` of
#'   [at_session()] or [at_annotate()].
#' @family grids
#' @export
#' @examples
#' vapply(at_grid_layers(at_grid_burn()), `[[`, "", "name")
at_grid_layers <- function(grid) {
  .check_grid(grid)
  lapply(unname(grid$layers), function(l) {
    tech <- identical(l$kind, "technical")
    obj <- identical(l$kind, "object")
    at_layer(l$name, labels = l$labels,
             style = at_style(colour = l$colours,
                              fill_alpha = if (obj) 0.05 else if (tech) 0.35 else 0.4,
                              stroke_width = if (obj) 3 else 2,
                              z = if (obj) 0L else if (tech) 2L else 1L,
                              pattern = if (tech) "hatched" else if (obj) "outline" else "solid"),
             dimension = l$kind, within = l$within)
  })
}

# ---- JSON --------------------------------------------------------------------

.grid_as_list <- function(grid) {
  list(
    schema = .grid_schema_id, name = grid$name, version = grid$version,
    modified_by = grid$modified_by, modified_at = grid$modified_at,
    context = list(enabled = isTRUE(grid$context$enabled), title = grid$context$title,
                   items = if (is.null(grid$context$items)) NULL else lapply(grid$context$items, function(it) list(
                     id = it$id, label = it$label, confirm = isTRUE(it$confirm)))),
    layers = lapply(unname(grid$layers), function(l) list(
      name = l$name, kind = l$kind, within = l$within,
      labels = lapply(seq_along(l$labels), function(i) list(
        name = l$labels[[i]], code = .grid_code(l$labels[[i]]), colour = unname(l$colours[[i]])))
    )),
    feedback = lapply(unname(grid$feedback), function(q) list(
      id = q$id, text = q$text, multiple = isTRUE(q$multiple), options = as.list(q$options)))
  )
}

.grid_from_list <- function(x, call = rlang::caller_env()) {
  if (!is.list(x) || is.null(x$layers)) {
    .at_abort("This is not a rating grid: it has no {.field layers}.", call = call)
  }
  if (!is.null(x$schema) && !identical(x$schema, .grid_schema_id)) {
    .at_abort("Unknown grid schema {.val {x$schema}}; expected {.val {(.grid_schema_id)}}.",
              call = call)
  }
  layers <- lapply(x$layers, function(l) {
    labs <- l$labels %||% list()
    at_grid_layer(l$name, kind = l$kind %||% "clinical", within = l$within,
                  labels = vapply(labs, function(b) as.character(b$name), ""),
                  colours = vapply(labs, function(b) as.character(b$colour %||% NA_character_), ""),
                  call = call)
  })
  feedback <- if (is.null(x$feedback)) at_grid_feedback_default() else lapply(x$feedback, function(q) {
    at_grid_question(q$id, q$text, unlist(q$options), multiple = isTRUE(q$multiple), call = call)
  })
  at_grid(layers, name = x$name %||% "Rating grid", version = x$version %||% 1L,
          feedback = feedback, context_enabled = isTRUE(x$context$enabled),
          context_title = x$context$title %||% "Clinical context",
          context_items = if (is.null(x$context$items)) NULL else lapply(x$context$items, function(it)
            at_grid_context_item(it$id, it$label %||% it$id, isTRUE(it$confirm), call = call)),
          modified_by = x$modified_by, modified_at = x$modified_at, call = call)
}

# ---- Read and write ----------------------------------------------------------

.grid_format <- function(path, format, call = rlang::caller_env()) {
  format <- format %||% tolower(tools::file_ext(path))
  if (!format %in% c("json", "xlsx")) {
    .check_abort("Grid files are {.val json} or {.val xlsx}, not {.val {format}}.", call = call)
  }
  format
}

#' Write a rating grid to JSON or XLSX
#'
#' @param grid An [at_grid()].
#' @param path Output file; the format follows the extension (`.json` or
#'   `.xlsx`) unless `format` is given.
#' @param format `NULL`, `"json"` or `"xlsx"`.
#' @param call The calling environment, for error reporting.
#' @return `path`, invisibly.
#' @details The XLSX file has four sheets: `labels` (one row per label, as
#'   [at_grid_table()]), `feedback` (one row per answer option), `context`
#'   (one row per clinical context item) and `grid`
#'   (name, version, clinical context and provenance). It can be edited in a
#'   spreadsheet and read back with [at_grid_read()]. XLSX needs the
#'   `openxlsx` package.
#' @family grids
#' @export
#' @examples
#' path <- tempfile(fileext = ".json")
#' at_grid_write(at_grid_burn(), path)
#' at_grid_read(path)
#' unlink(path)
at_grid_write <- function(grid, path, format = NULL, call = rlang::caller_env()) {
  .check_grid(grid, call = call)
  .check_string(path, call = call)
  format <- .grid_format(path, format, call = call)
  if (identical(format, "json")) {
    writeLines(jsonlite::toJSON(.grid_as_list(grid), auto_unbox = TRUE, pretty = TRUE,
                                null = "null", na = "null"), path, useBytes = TRUE)
    return(invisible(path))
  }
  rlang::check_installed("openxlsx", "to write rating grids as XLSX.", call = call)
  tab <- as.data.frame(at_grid_table(grid))
  fb <- do.call(rbind, c(list(data.frame(question_id = character(), question = character(),
                                         multiple = logical(), option = character(),
                                         order = integer())),
    lapply(grid$feedback, function(q) data.frame(
      question_id = q$id, question = q$text, multiple = isTRUE(q$multiple),
      option = q$options, order = seq_along(q$options)))))
  meta <- data.frame(
    key = c("schema", "name", "version", "context_enabled", "context_title",
            "modified_by", "modified_at"),
    value = c(.grid_schema_id, grid$name, grid$version, isTRUE(grid$context$enabled),
              grid$context$title, grid$modified_by %||% "", grid$modified_at %||% ""))
  configured <- !is.null(grid$context$items)
  items <- grid$context$items %||% list()
  ctx <- data.frame(id = vapply(items, `[[`, "", "id"), label = vapply(items, `[[`, "", "label"),
                    confirm = vapply(items, function(it) isTRUE(it$confirm), logical(1)),
                    order = seq_along(items))
  wb <- openxlsx::createWorkbook()
  sheets <- list(list("labels", tab), list("feedback", fb), list("context", ctx), list("grid", meta))
  # Without a "context" sheet the grid has no configured items.
  if (!configured) sheets <- sheets[-3]
  for (sh in sheets) {
    openxlsx::addWorksheet(wb, sh[[1]])
    openxlsx::writeData(wb, sh[[1]], sh[[2]])
    openxlsx::freezePane(wb, sh[[1]], firstRow = TRUE)
  }
  openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  invisible(path)
}

#' Read a rating grid from JSON or XLSX
#'
#' @param path A file written by [at_grid_write()] (or edited from one).
#' @param format `NULL` (from the extension), `"json"` or `"xlsx"`.
#' @param call The calling environment, for error reporting.
#' @return An [at_grid()].
#' @family grids
#' @export
#' @examples
#' path <- tempfile(fileext = ".json")
#' at_grid_write(at_grid_burn(), path)
#' at_grid_read(path)$version
#' unlink(path)
at_grid_read <- function(path, format = NULL, call = rlang::caller_env()) {
  .check_string(path, call = call)
  if (!file.exists(path)) .at_abort("{.path {path}} does not exist.", class = "io",
                                    code = "NOT_FOUND", call = call)
  format <- .grid_format(path, format, call = call)
  if (identical(format, "json")) {
    x <- tryCatch(jsonlite::fromJSON(path, simplifyVector = FALSE),
                  error = function(e) .at_abort("{.path {path}} is not valid JSON.", call = call))
    return(.grid_from_list(x, call = call))
  }
  rlang::check_installed("openxlsx", "to read rating grids from XLSX.", call = call)
  sheets <- openxlsx::getSheetNames(path)
  if (!"labels" %in% sheets) .at_abort("{.path {path}} has no {.val labels} sheet.", call = call)
  tab <- openxlsx::read.xlsx(path, sheet = "labels")
  need <- c("layer", "label")
  if (!all(need %in% names(tab))) {
    .at_abort("The {.val labels} sheet needs the columns {.val {need}}.", call = call)
  }
  tab$layer_kind <- tab$layer_kind %||% "clinical"
  if (!"order" %in% names(tab)) tab$order <- seq_len(nrow(tab))
  layer_names <- unique(tab$layer[!is.na(tab$layer)])
  layers <- lapply(layer_names, function(ln) {
    rows <- tab[tab$layer %in% ln, , drop = FALSE]
    rows <- rows[order(rows$order), , drop = FALSE]
    labs <- rows[!is.na(rows$label) & nzchar(rows$label), , drop = FALSE]
    within <- rows$within[!is.na(rows$within %||% NA)][1]
    at_grid_layer(ln, labels = labs$label, kind = rows$layer_kind[1] %||% "clinical",
                  colours = if (!is.null(labs$colour)) ifelse(is.na(labs$colour), NA, labs$colour) else NULL,
                  within = if (length(within) && !is.na(within)) within else NULL, call = call)
  })
  meta <- if ("grid" %in% sheets) openxlsx::read.xlsx(path, sheet = "grid") else data.frame(key = character(), value = character())
  mv <- function(k, default = NULL) {
    v <- meta$value[meta$key == k]
    if (length(v) && !is.na(v[1]) && nzchar(v[1])) v[1] else default
  }
  feedback <- at_grid_feedback_default()
  if ("feedback" %in% sheets) {
    fb <- openxlsx::read.xlsx(path, sheet = "feedback")
    if (!is.null(fb) && nrow(fb)) {
      if (!"order" %in% names(fb)) fb$order <- seq_len(nrow(fb))
      feedback <- lapply(unique(fb$question_id), function(id) {
        r <- fb[fb$question_id %in% id, , drop = FALSE]
        r <- r[order(r$order), , drop = FALSE]
        at_grid_question(id, r$question[1], r$option, multiple = isTRUE(as.logical(r$multiple[1])),
                         call = call)
      })
    }
  }
  items <- NULL
  if ("context" %in% sheets) {
    items <- list()
    ctx <- openxlsx::read.xlsx(path, sheet = "context")
    if (!is.null(ctx) && nrow(ctx)) {
      if (!"order" %in% names(ctx)) ctx$order <- seq_len(nrow(ctx))
      ctx <- ctx[order(ctx$order), , drop = FALSE]
      items <- lapply(seq_len(nrow(ctx)), function(k) at_grid_context_item(
        as.character(ctx$id[k]), as.character(ctx$label[k] %||% ctx$id[k]),
        isTRUE(as.logical(ctx$confirm[k])), call = call))
    }
  }
  at_grid(layers, name = mv("name", "Rating grid"), version = as.integer(mv("version", 1L)),
          feedback = feedback, context_enabled = isTRUE(as.logical(mv("context_enabled", FALSE))),
          context_title = mv("context_title", "Clinical context"), context_items = items,
          modified_by = mv("modified_by"), modified_at = mv("modified_at"), call = call)
}

# ---- Import from standard formats ---------------------------------------------

#' Import a label set from a standard format
#'
#' Builds a rating grid from the label definitions of other annotation tools:
#'
#' * `"coco"`: the `categories` of a COCO JSON file. Each `supercategory`
#'   becomes a layer (`layer` when absent) and each `name` a label.
#' * `"labelstudio"`: a Label Studio labeling configuration (XML). Each
#'   `PolygonLabels`, `RectangleLabels`, `BrushLabels`, `KeyPointLabels`,
#'   `EllipseLabels` or `Labels` tag becomes a layer named by its `name`
#'   attribute; each `Label` its `value`, with `background` as colour.
#' * `"cvat"`: a CVAT label list (JSON array, or an object with `labels`).
#'   Labels become a layer named `layer`; colours are kept.
#'
#' @param path The file to import.
#' @param format `"auto"` (guess from the content), `"coco"`, `"labelstudio"`
#'   or `"cvat"`.
#' @param technical Character vector of layer names to mark as technical.
#' @param layer Layer name for formats without layers (CVAT, COCO without
#'   supercategory).
#' @param name The new grid's name.
#' @param call The calling environment, for error reporting.
#' @return An [at_grid()] with the default feedback questionnaire.
#' @family grids
#' @export
#' @examples
#' path <- tempfile(fileext = ".json")
#' writeLines('{"categories": [{"id": 1, "name": "2a", "supercategory": "burn"},
#'   {"id": 2, "name": "glare", "supercategory": "artefact"}]}', path)
#' at_grid_import(path, technical = "artefact")
#' unlink(path)
at_grid_import <- function(path, format = c("auto", "coco", "labelstudio", "cvat"),
                           technical = character(), layer = "labels",
                           name = "Imported grid", call = rlang::caller_env()) {
  .check_string(path, call = call)
  if (!file.exists(path)) .at_abort("{.path {path}} does not exist.", class = "io",
                                    code = "NOT_FOUND", call = call)
  format <- rlang::arg_match(format, call = call)
  text <- paste(readLines(path, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
  if (identical(format, "auto")) {
    format <- if (grepl("^\\s*<", text)) "labelstudio"
              else if (grepl("\"categories\"", text, fixed = FALSE)) "coco" else "cvat"
  }
  sets <- switch(format,
    coco = .grid_import_coco(text, layer, call),
    labelstudio = .grid_import_labelstudio(text, call),
    cvat = .grid_import_cvat(text, layer, call))
  if (!length(sets)) .at_abort("No labels found in {.path {path}}.", call = call)
  layers <- lapply(names(sets), function(ln) {
    s <- sets[[ln]]
    keep <- !duplicated(s$label)
    at_grid_layer(ln, labels = s$label[keep], colours = s$colour[keep],
                  kind = if (ln %in% technical) "technical" else "clinical", call = call)
  })
  at_grid(layers, name = name, call = call)
}

.grid_set <- function(layer, label, colour = NA_character_) {
  data.frame(layer = layer, label = label, colour = colour, stringsAsFactors = FALSE)
}

.grid_split_sets <- function(df) {
  df <- df[!is.na(df$label) & nzchar(df$label), , drop = FALSE]
  lapply(split(df, factor(df$layer, levels = unique(df$layer))), function(d) d[, c("label", "colour")])
}

.grid_import_coco <- function(text, layer, call) {
  x <- tryCatch(jsonlite::fromJSON(text, simplifyVector = FALSE),
                error = function(e) .at_abort("The COCO file is not valid JSON.", call = call))
  cats <- x$categories %||% .at_abort("The COCO file has no {.field categories}.", call = call)
  if (length(cats) && !is.null(cats[[1]]$id)) {
    cats <- cats[order(vapply(cats, function(c) as.numeric(c$id %||% NA), numeric(1)))]
  }
  df <- do.call(rbind, lapply(cats, function(c) .grid_set(
    layer = if (is.null(c$supercategory) || !nzchar(c$supercategory)) layer else c$supercategory,
    label = as.character(c$name %||% NA_character_),
    colour = as.character(c$color %||% c$colour %||% NA_character_))))
  .grid_split_sets(df)
}

.grid_import_labelstudio <- function(text, call) {
  rlang::check_installed("xml2", "to import Label Studio configurations.", call = call)
  doc <- tryCatch(xml2::read_xml(text),
                  error = function(e) .at_abort("The Label Studio configuration is not valid XML.",
                                                call = call))
  tags <- c("PolygonLabels", "RectangleLabels", "BrushLabels", "KeyPointLabels",
            "EllipseLabels", "Labels")
  nodes <- xml2::xml_find_all(doc, paste0("//", tags, collapse = " | "))
  df <- do.call(rbind, c(list(.grid_set(character(), character(), character())), lapply(nodes, function(n) {
    labs <- xml2::xml_find_all(n, "./Label")
    if (!length(labs)) return(NULL)
    ln <- xml2::xml_attr(n, "name")
    .grid_set(layer = if (is.na(ln) || !nzchar(ln)) xml2::xml_name(n) else ln,
              label = xml2::xml_attr(labs, "value"),
              colour = xml2::xml_attr(labs, "background"))
  })))
  .grid_split_sets(df)
}

.grid_import_cvat <- function(text, layer, call) {
  x <- tryCatch(jsonlite::fromJSON(text, simplifyVector = FALSE),
                error = function(e) .at_abort("The CVAT label file is not valid JSON.", call = call))
  labs <- if (!is.null(x$labels)) x$labels else x
  if (!is.list(labs) || !length(labs) || is.null(labs[[1]]$name)) {
    .at_abort("The CVAT file holds no label list.", call = call)
  }
  df <- do.call(rbind, lapply(labs, function(l) .grid_set(
    layer = layer, label = as.character(l$name),
    colour = as.character(l$color %||% NA_character_))))
  .grid_split_sets(df)
}

# ---- Grids in sessions and projects --------------------------------------------

#' Use a rating grid in a session
#'
#' Stores the grid with the session and makes its layers the template for
#' every image. Projects already opened gain missing layers and labels and
#' take the grid's styles; no ROI is removed.
#'
#' @param session An [annot_session].
#' @param grid An [at_grid()].
#' @return The session.
#' @family grids
#' @export
#' @examples
#' sess <- at_session(rep(at_example_path("cube"), 2))
#' sess <- at_session_grid(sess, at_grid_burn())
#' at_session_grid(sess)
at_session_grid <- function(session, grid) {
  .check_session(session)
  if (missing(grid)) return(session$meta$grid)
  .check_grid(grid)
  layers <- at_grid_layers(grid)
  session$meta$grid <- grid
  session$layer_spec <- layers
  session$labels <- unique(c(session$labels, unlist(lapply(layers, `[[`, "labels"))))
  session$projects <- lapply(session$projects, function(p) {
    if (is.null(p)) NULL else .grid_apply_project(p, layers)
  })
  session
}

# Bring a project in line with grid layers: add missing layers, extend label
# vocabularies (labels in use are kept), and adopt the grid's styles.
.grid_apply_project <- function(project, layers) {
  for (L in layers) {
    if (is.null(project$layers[[L$name]])) {
      project <- at_add_layer(project, L)
    } else {
      cur <- project$layers[[L$name]]
      used <- unique(vapply(cur$rois, function(r) as.character(r$label %||% NA_character_), ""))
      used <- used[!is.na(used)]
      cur$labels <- unique(c(L$labels, intersect(cur$labels, used)))
      style <- L$style
      style$visible <- cur$style$visible %||% TRUE
      style$locked <- cur$style$locked %||% FALSE
      cur$style <- style
      cur$meta$dimension <- L$meta$dimension
      cur$meta$within <- L$meta$within
      project$layers[[L$name]] <- cur
    }
  }
  # Grid layers in grid order first, then any other layers.
  grid_names <- vapply(layers, `[[`, "", "name")
  project$layers <- project$layers[c(grid_names, setdiff(names(project$layers), grid_names))]
  project
}

#' Clinical context for the images of a session
#'
#' Attach optional clinical context to the images of a session, such as the
#' time of an image relative to admission or the outcome. Each item has its
#' own button in the app, is hidden by default, and every reveal is recorded
#' with rater, item and time ([at_context_log()]). Raters see context only
#' when the session's grid allows it.
#'
#' @param session An [annot_session].
#' @param context Either a named character vector (one item; names are
#'   image names as in the session manifest's `name` column, values the text
#'   to show), or a named list of such vectors, one per item, named by the
#'   item's id (for example `list(time = ..., outcome = ...)`). Labels,
#'   order and confirmation of the items are set in the grid
#'   ([at_grid_context_item()]). Omit to read the stored context.
#' @return The session (or the stored named list of items).
#' @family grids
#' @export
#' @examples
#' sess <- at_session(at_example_path("cube"))
#' img <- sess$manifest$name
#' sess <- at_session_context(sess, list(
#'   time = stats::setNames("Day 2", img),
#'   outcome = stats::setNames("grade 2b", img)
#' ))
#' names(at_session_context(sess))
at_session_context <- function(session, context) {
  .check_session(session)
  if (missing(context)) return(session$meta$context %||% list())
  call <- rlang::current_env()
  if (is.character(context)) context <- list(context = context)
  ok <- is.list(context) && length(context) > 0L && !is.null(names(context)) &&
    all(nzchar(names(context))) && !anyDuplicated(names(context)) &&
    all(vapply(context, function(x) is.character(x) && !is.null(names(x)), logical(1)))
  if (!ok) {
    .check_abort("{.arg context} must be a named character vector or a named list of them.",
                 call = call)
  }
  session$meta$context <- context
  session
}

# The context items offered for queue entry i under `grid`: a list of
# list(id, label, confirm, text). Items configured in the grid come in its
# order; without configured items every item with data is offered.
.context_offered <- function(session, i, grid) {
  if (is.null(grid) || !isTRUE(grid$context$enabled)) return(list())
  data <- .session_context_for(session, i)
  # Not configured (NULL): offer every item with data. Configured as an
  # empty list: offer none, so unticking all items can never fall back to
  # showing everything (including unblinding items) without confirmation.
  items <- grid$context$items
  if (is.null(items)) items <- lapply(names(data), at_grid_context_item)
  out <- lapply(items, function(it) {
    if (!it$id %in% names(data)) return(NULL)
    list(id = it$id, label = it$label, confirm = isTRUE(it$confirm), text = unname(data[[it$id]]))
  })
  Filter(Negate(is.null), out)
}

# The context items available for queue entry i: a named character vector
# (item label -> text), possibly empty. A single unnamed item from older
# sessions is labelled "context".
.session_context_for <- function(session, i) {
  ctx <- session$meta$context
  if (!length(ctx)) return(character())
  if (is.character(ctx)) ctx <- list(context = ctx)
  m <- session$manifest
  keys <- c(m$name[i], m$entry_id[i], basename(m$path[i]))
  out <- vapply(ctx, function(item) {
    hit <- intersect(keys[!is.na(keys)], names(item))
    if (length(hit)) unname(item[[hit[1]]]) else NA_character_
  }, character(1))
  out[!is.na(out)]
}

.empty_feedback <- function() {
  tibble::tibble(entry_id = character(), image = character(), rater = character(),
                 recorded_at = character(), grid_version = integer(),
                 answers = character(), note = character(), attachments = character())
}

.empty_context_log <- function() {
  tibble::tibble(entry_id = character(), image = character(), rater = character(),
                 item = character(), revealed_at = character())
}

#' Feedback and clinical context reveals recorded in a session
#'
#' `at_feedback()` returns the structured feedback raters saved when flagging
#' images; `at_context_log()` returns when raters revealed clinical context.
#'
#' @param session An [annot_session].
#' @return A tibble. For feedback: `entry_id`, `image`, `rater`,
#'   `recorded_at` (ISO 8601, UTC), `grid_version`, `answers` (JSON object of
#'   question id to chosen options) and `note`. For the context log:
#'   `entry_id`, `image`, `rater`, `item` (the context item revealed),
#'   `revealed_at`.
#' @family grids
#' @export
#' @examples
#' sess <- at_session(at_example_path("cube"))
#' at_feedback(sess)
#' at_context_log(sess)
at_feedback <- function(session) {
  .check_session(session)
  fb <- session$meta$feedback %||% .empty_feedback()
  if (!"attachments" %in% names(fb)) fb$attachments <- rep("[]", nrow(fb))
  fb
}

# Files a rater may attach to flag feedback, and the size limit per file.
.feedback_file_types <- c("png", "jpg", "jpeg", "gif", "webp", "pdf", "txt")
.feedback_max_bytes <- function() as.numeric(getOption("hyperannotatR.feedback_max_bytes", 20 * 1024^2))

# Copy uploaded files into <out_dir>/feedback/ under safe, unique names.
# `files` is a fileInput value (name, size, datapath). Returns the paths
# relative to out_dir; refuses (error) files of other types or too large.
.feedback_store_files <- function(files, out_dir, entry_id, stamp) {
  if (is.null(files) || !NROW(files)) return(character())
  ext <- tolower(tools::file_ext(files$name))
  bad <- !ext %in% .feedback_file_types
  if (any(bad)) {
    .at_fail("Only images, PDF or text files can be attached (not: ",
             paste(files$name[bad], collapse = ", "), ").")
  }
  big <- files$size > .feedback_max_bytes()
  if (any(big)) .at_fail("Attachments are limited to ", round(.feedback_max_bytes() / 1024^2), " MB each.")
  dir <- file.path(out_dir, "feedback")
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  stem <- gsub("[^A-Za-z0-9._-]+", "_", tools::file_path_sans_ext(files$name))
  stem <- substr(stem, 1L, 60L)
  stamp <- gsub("[^0-9A-Za-z]", "", stamp)
  rel <- file.path("feedback", sprintf("%s_%s_%02d_%s.%s", entry_id, stamp, seq_len(NROW(files)), stem, ext))
  ok <- file.copy(files$datapath, file.path(out_dir, rel), overwrite = FALSE)
  if (!all(ok)) .at_fail("An attachment could not be stored.")
  rel
}

#' @rdname at_feedback
#' @export
at_context_log <- function(session) {
  .check_session(session)
  log <- session$meta$context_log %||% .empty_context_log()
  if (!"item" %in% names(log)) {
    log$item <- rep("context", nrow(log))
    log <- log[, names(.empty_context_log())]
  }
  log
}

.utc_now <- function() format(Sys.time(), "%Y-%m-%dT%H:%M:%OS3Z", tz = "UTC")

# Append one feedback record for queue entry i.
.session_add_feedback <- function(session, i, answers, note = "", rater = NULL,
                                  attachments = character(), recorded_at = .utc_now()) {
  m <- session$manifest
  row <- tibble::tibble(
    entry_id = m$entry_id[i], image = m$name[i], rater = rater %||% NA_character_,
    recorded_at = recorded_at, grid_version = session$meta$grid$version %||% NA_integer_,
    answers = as.character(jsonlite::toJSON(answers, auto_unbox = FALSE)),
    note = note %||% "",
    attachments = as.character(jsonlite::toJSON(as.character(attachments))))
  session$meta$feedback <- rbind(at_feedback(session), row)
  session
}

.session_log_context <- function(session, i, rater = NULL, item = "context") {
  m <- session$manifest
  row <- tibble::tibble(entry_id = m$entry_id[i], image = m$name[i],
                        rater = rater %||% NA_character_, item = item, revealed_at = .utc_now())
  session$meta$context_log <- rbind(at_context_log(session), row)
  session
}

# ---- Shared grid folder ----------------------------------------------------------

#' Save and load grid versions in a shared folder
#'
#' Several app instances (one per rater) can share one rating grid through a
#' folder they can all write: each saved version is a file
#' `grid-v<version>.json`, and the newest is current.
#'
#' @param dir The shared folder.
#' @param grid An [at_grid()] to save. Its version must be newer than the
#'   newest in `dir`.
#' @return `at_grid_dir_save()`: the path written, invisibly.
#'   `at_grid_dir_load()`: the newest grid, or `NULL` when there is none.
#' @family grids
#' @export
#' @examples
#' dir <- tempfile()
#' at_grid_dir_save(dir, at_grid_burn())
#' at_grid_dir_load(dir)$version
#' unlink(dir, recursive = TRUE)
at_grid_dir_save <- function(dir, grid) {
  .check_grid(grid)
  dir.create(dir, recursive = TRUE, showWarnings = FALSE)
  newest <- at_grid_dir_load(dir)
  if (!is.null(newest) && grid$version <= newest$version) {
    .at_abort("Version {grid$version} is not newer than the shared grid's version {newest$version}; reload the grid first.",
              class = "conflict", code = "VERSION_CONFLICT")
  }
  path <- file.path(dir, sprintf("grid-v%04d.json", grid$version))
  tmp <- paste0(path, ".tmp-", Sys.getpid())
  at_grid_write(grid, tmp, format = "json")
  if (!file.rename(tmp, path)) {
    unlink(tmp)
    .at_abort("Could not write {.path {path}}.", class = "io", code = "WRITE_FAILED")
  }
  invisible(path)
}

#' @rdname at_grid_dir_save
#' @export
at_grid_dir_load <- function(dir) {
  files <- list.files(dir, pattern = "^grid-v[0-9]+\\.json$", full.names = TRUE)
  if (!length(files)) return(NULL)
  v <- as.integer(sub("^grid-v([0-9]+)\\.json$", "\\1", basename(files)))
  at_grid_read(files[which.max(v)], format = "json")
}

# A project from a session that uses a grid gains the grid's current layers
# and styles when it is opened (it may have been saved under an older grid).
.grid_sync_project <- function(project, session) {
  if (is.null(session$meta$grid) || !length(session$layer_spec)) return(project)
  .grid_apply_project(project, session$layer_spec)
}

# The project as displayed: layers of hidden dimensions are not drawn, and
# `mode` limits the drawing to the active layer ("active") or to the active
# layer and the one before it in the layer order ("previous"). Display only;
# the project itself is unchanged. The active layer is always drawn.
.display_project <- function(project, hidden_dimensions = character(), mode = "all",
                             active = NULL) {
  if (is.null(project)) return(project)
  nms <- names(project$layers)
  keep <- nms
  if (mode %in% c("active", "previous") && isTRUE(active %in% nms)) {
    i <- match(active, nms)
    keep <- if (mode == "active") active else nms[c(max(1L, i - 1L), i)]
  }
  for (nm in nms) {
    d <- project$layers[[nm]]$meta$dimension
    hide <- !(nm %in% keep) ||
      (.is_string(d) && d %in% hidden_dimensions && !identical(nm, active))
    if (hide) project$layers[[nm]]$style$visible <- FALSE
  }
  project
}
