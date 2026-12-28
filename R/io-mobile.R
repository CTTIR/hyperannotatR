# A self-contained SQLite snapshot. Keep the schema usable by SQLite clients
# without spatial extensions, JSON functions or access to the source files.
.mobile_schema <- function(con) {
  exec <- function(sql) DBI::dbExecute(con, sql)
  exec("PRAGMA user_version = 1")
  exec("CREATE TABLE metadata (key TEXT PRIMARY KEY NOT NULL, value TEXT NOT NULL)")
  exec("CREATE TABLE images (
    entry_id TEXT PRIMARY KEY NOT NULL, queue_position INTEGER NOT NULL UNIQUE,
    status TEXT, width INTEGER NOT NULL, height INTEGER NOT NULL,
    n_bands INTEGER NOT NULL)")
  exec("CREATE TABLE layers (
    entry_id TEXT NOT NULL REFERENCES images(entry_id), layer TEXT NOT NULL,
    layer_order INTEGER NOT NULL, z INTEGER NOT NULL, visible INTEGER NOT NULL,
    locked INTEGER NOT NULL, pattern TEXT NOT NULL, fill_alpha REAL NOT NULL,
    stroke_width REAL NOT NULL, PRIMARY KEY (entry_id, layer))")
  exec("CREATE TABLE labels (
    entry_id TEXT NOT NULL, layer TEXT NOT NULL, label TEXT NOT NULL,
    label_order INTEGER NOT NULL, colour TEXT NOT NULL,
    PRIMARY KEY (entry_id, layer, label),
    FOREIGN KEY (entry_id, layer) REFERENCES layers(entry_id, layer))")
  exec("CREATE TABLE rois (
    entry_id TEXT NOT NULL, roi_id TEXT NOT NULL, layer TEXT NOT NULL,
    label TEXT NOT NULL, roi_order INTEGER NOT NULL, source TEXT NOT NULL,
    review_status TEXT NOT NULL, locked INTEGER NOT NULL,
    plane_c INTEGER, plane_z INTEGER NOT NULL, plane_t INTEGER NOT NULL,
    source_level INTEGER NOT NULL, geometry_fidelity TEXT NOT NULL,
    geometry_json TEXT, PRIMARY KEY (entry_id, roi_id),
    FOREIGN KEY (entry_id, layer, label) REFERENCES labels(entry_id, layer, label))")
  exec("CREATE INDEX roi_draw_order ON rois (entry_id, layer, roi_order)")
  exec("CREATE TABLE previews (
    entry_id TEXT PRIMARY KEY NOT NULL REFERENCES images(entry_id),
    width INTEGER NOT NULL, height INTEGER NOT NULL, png BLOB NOT NULL)")

  meta <- c(contract = "annotatr-mobile-v1", annotatR_version = .pkg_version(),
            coordinate_schema = .coordinate_schema, coordinate_level = "0",
            unlist(.coordinate_convention()))
  DBI::dbExecute(con, "INSERT INTO metadata VALUES (?, ?)",
                 params = list(names(meta), unname(meta)))
}

.mobile_geometry <- function(roi, image) {
  g <- .to_level0(roi$geometry, roi$level, image)[[1]]
  if (isTRUE(sf::st_is_empty(g))) return(NA_character_)
  geometry <- if (inherits(g, "MULTILINESTRING")) {
    list(type = "MultiLineString", coordinates = lapply(g, .ring_to_coords))
  } else {
    .sfg_to_geojson(g)
  }
  as.character(jsonlite::toJSON(geometry, auto_unbox = TRUE, digits = I(17)))
}

.mobile_layer <- function(con, entry_id, layer, position, image) {
  style <- layer$style
  DBI::dbExecute(con, "INSERT INTO layers VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
    params = list(entry_id, layer$name, position, style$z, style$visible,
                  style$locked, style$pattern %||% "solid", style$fill_alpha,
                  style$stroke_width))

  rois <- layer$rois
  field <- function(key) vapply(rois, `[[`, character(1), key, USE.NAMES = FALSE)
  # A correction can introduce a label outside the template vocabulary.
  labels <- unique(c(layer$labels, field("label")))
  if (!length(labels)) return(invisible(NULL))
  colours <- .extend_palette(style, labels)
  DBI::dbAppendTable(con, "labels", tibble::tibble(
    entry_id = entry_id, layer = layer$name, label = labels,
    label_order = seq_along(labels),
    colour = vapply(colours, .canvas_hex, character(1), USE.NAMES = FALSE)
  ))
  if (!length(rois)) return(invisible(NULL))

  # A custom source can be arbitrary text, including a file path.
  source <- field("source")
  known <- c("manual", "assisted", "copied", "derived", "imported", "mask",
             "model_proposal", "dnn_prediction", "prediction", "propagated",
             "vendor", "vendor_annotation")
  source[!source %in% known] <- "other"
  planes <- lapply(rois, .roi_plane)
  plane <- function(key) vapply(planes, `[[`, integer(1), key, USE.NAMES = FALSE)
  DBI::dbAppendTable(con, "rois", tibble::tibble(
    entry_id = entry_id, roi_id = field("id"), layer = layer$name,
    label = field("label"), roi_order = seq_along(rois), source = source,
    review_status = vapply(rois, function(r) {
      r$attributes[["review_status"]] %||% "unreviewed"
    }, character(1)),
    locked = vapply(rois, function(r) isTRUE(r$attributes[["locked"]]), logical(1)),
    plane_c = plane("c"), plane_z = plane("z"), plane_t = plane("t"),
    source_level = vapply(rois, `[[`, integer(1), "level"),
    geometry_fidelity = vapply(rois, .geometry_fidelity, character(1)),
    geometry_json = vapply(rois, .mobile_geometry, character(1), image = image)
  ))
}

.mobile_project <- function(con, project, id, position, status, include_previews) {
  at_validate(project)
  .check_review_status(project$layers)
  obs <- .observations(project)
  if (length(obs) && length(at_review_export(project)) != length(obs)) {
    .at_abort("Remove rejected registered observations from the export copy.",
              code = "REVIEW_REQUIRED")
  }
  img <- project$image
  d <- at_dims(img)
  DBI::dbExecute(con, "INSERT INTO images VALUES (?, ?, ?, ?, ?, ?)",
                 params = list(id, position, status, d[1], d[2], img$n_bands))
  for (j in seq_along(project$layers)) {
    .mobile_layer(con, id, project$layers[[j]], j, img)
  }
  if (include_previews) {
    arr <- .view_display_array(img, max_dim = 768L)
    attr(arr, "view") <- NULL
    png <- magick::image_write(magick::image_read(arr), format = "png", depth = 8L)
    DBI::dbExecute(con, "INSERT INTO previews VALUES (?, ?, ?, ?)",
                   params = list(id, dim(arr)[2], dim(arr)[1], list(png)))
  }
}

.mobile_session_project <- function(session, i) {
  p <- session$projects[[i]]
  # Avoid reopening a stored image just to export its annotations.
  if (!is.null(p)) return(.grid_sync_project(p, session))
  m <- session$manifest
  if (m$n_rois[i] > 0L && (is.na(m$project_path[i]) || !nzchar(m$project_path[i]))) {
    .at_abort("Entry {i} has recorded ROIs but no project or checkpoint.",
              class = "io", code = "MISSING_PROJECT")
  }
  .materialize_project(session, i)
}

.mobile_write <- function(path, x, indices, include_previews, transfer_id = NULL,
                          scope = "all") {
  con <- DBI::dbConnect(RSQLite::SQLite(), path)
  on.exit(DBI::dbDisconnect(con), add = TRUE)
  DBI::dbGetQuery(con, "PRAGMA journal_mode = DELETE")
  DBI::dbExecute(con, "PRAGMA foreign_keys = ON")
  DBI::dbWithTransaction(con, {
    .mobile_schema(con)
    if (!is.null(transfer_id)) {
      DBI::dbExecute(con, "INSERT INTO metadata VALUES ('transfer_id', ?)",
                     params = list(transfer_id))
      DBI::dbExecute(con, "INSERT INTO metadata VALUES ('export_scope', ?)",
                     params = list(scope))
    }
    if (inherits(x, "annot_project")) {
      id <- .json_chr(x$meta[["entry_id"]], "entry-0001")
      if (!grepl("^[A-Za-z0-9._-]+$", id)) id <- "entry-0001"
      .mobile_project(con, x, id, 1L, NA_character_, include_previews)
    } else {
      for (i in indices) {
        p <- .mobile_session_project(x, i)
        .mobile_project(con, p, x$manifest$entry_id[i], i, x$manifest$status[i],
                        include_previews)
      }
    }
  })
  if (!identical(DBI::dbGetQuery(con, "PRAGMA quick_check")[[1]], "ok") ||
      nrow(DBI::dbGetQuery(con, "PRAGMA foreign_key_check")) > 0L) {
    .at_abort("SQLite integrity check failed.", class = "io", code = "WRITE_FAILED")
  }
}

#' Export annotations to a mobile SQLite database
#'
#' Write one offline snapshot for an app that reads SQLite. The file is
#' unencrypted. Check identifiers, layer names, labels and any preview pixels
#' before sharing it. Image filenames, paths, authors, free-form attributes,
#' clinical context, edit logs and raw cubes are excluded.
#'
#' @param x An [annot_project] or [annot_session].
#' @param path Output file, for example `"annotations.sqlite"`.
#' @param scope For a session, export `"all"` entries (default), the `"current"`
#'   entry, or just `"complete"` or `"flagged"` entries. A project accepts
#'   `"all"` or `"current"`. An empty selection raises an error.
#' @param include_previews Embed natural-colour PNGs from the default canvas
#'   view, at most 768 pixels on the longest side. Requires **magick** and
#'   readable image pixels. Defaults to `FALSE`.
#' @param overwrite Replace a closed file after successful export. Defaults
#'   to `FALSE`. Close all readers and writers before replacing a database.
#' @param call The calling environment, for error reporting.
#' @param receipt_dir Optional private directory for a return to R. Pass
#'   `file.path(x$out_dir, "mobile-receipts")` for a session. A standalone
#'   project needs a stable, explicit `entry_id`. Keep the receipt on the
#'   trusted R host. It includes private annotation attributes and must
#'   never be sent to a device. The default `NULL` writes only SQLite.
#'
#' @details
#' Requires **DBI** and **RSQLite**. The exporter writes all selected entries
#' in one transaction, checks the database, then publishes the closed file.
#' Unvisited entries use the session's project checkpoint or image and layer
#' template. Failure on any entry cancels the entire export.
#'
#' The schema has `PRAGMA user_version = 1`. The `metadata` table holds key
#' and value pairs including `contract = annotatr-mobile-v1` and the coordinate
#' convention. Join tables by `entry_id`, adding `layer` and `label` as needed.
#'
#' * `images` holds queue position, status, width, height and band count.
#'   A standalone project has a NULL status and uses `entry-0001` when it
#'   has no safe entry ID. Repeated images in a session keep distinct IDs.
#' * `layers` includes empty and hidden layers. Draw in ascending order of
#'   `z`, `layer_order`, then `rois.roi_order`. `labels` includes unused labels
#'   and their colours. Boolean flags are integers (0 or 1).
#' * `rois` is keyed by `(entry_id, roi_id)`. `geometry_json` is a GeoJSON
#'   geometry in level-0 pixel coordinates, or SQL NULL for an empty geometry.
#'   Origin is top left, x increases rightwards and y downwards. `source_level`
#'   records the original pyramid level. Plane indices are zero-based.
#'   Unknown source strings become `"other"`. A missing review status becomes
#'   `"unreviewed"`. Export never confirms proposals. Registered observations
#'   require positive, current review under [at_review_export()].
#' * `previews` is empty unless requested. Its `png` column contains binary PNG
#'   data. Scale x by preview width divided by image width and y by preview
#'   height divided by image height to overlay the ROIs.
#'
#' @return The output path, invisibly.
#' @seealso [at_read_mobile()], [at_stage_mobile()], [at_commit_mobile()]
#' @export
#' @examplesIf requireNamespace("DBI", quietly = TRUE) && requireNamespace("RSQLite", quietly = TRUE)
#' p <- at_project(at_example_image("cube"), at_layer("tissue"))
#' p <- at_add_roi(p, "tissue", at_roi_rect(2, 4, 8, 12, "region"))
#' path <- tempfile(fileext = ".sqlite")
#' at_export_mobile(p, path)
#' db <- DBI::dbConnect(RSQLite::SQLite(), path, flags = RSQLite::SQLITE_RO)
#' DBI::dbGetQuery(db, "SELECT entry_id, label, geometry_json FROM rois")
#' DBI::dbDisconnect(db)
#' unlink(path)
at_export_mobile <- function(x, path, scope = c("all", "current", "complete", "flagged"),
                             include_previews = FALSE, overwrite = FALSE,
                             call = rlang::caller_env(), receipt_dir = NULL) {
  .check_string(path, call = call)
  if (!nzchar(path)) .at_abort("Supply a non-empty output path.", call = call)
  .check_flag(include_previews, call = call)
  .check_flag(overwrite, call = call)
  scope <- .check_choice(scope, c("all", "current", "complete", "flagged"),
                         default = missing(scope), call = call)
  if (inherits(x, "annot_session")) {
    x <- .migrate_session(x)
    indices <- .scope_indices(x, scope)
    if (!length(indices)) {
      .at_abort("No entries match the selected scope.", code = "EMPTY_SCOPE", call = call)
    }
  } else {
    .check_project(x, call = call)
    .validate_project_structure(x)
    .check_choice(scope, c("all", "current"), default = FALSE, call = call)
    indices <- 1L
  }
  if (!requireNamespace("DBI", quietly = TRUE) ||
      !requireNamespace("RSQLite", quietly = TRUE)) {
    .at_abort("Install {.pkg DBI} and {.pkg RSQLite} for mobile export.",
              class = "dependency", code = "MISSING_PACKAGE", call = call)
  }
  if (include_previews && !requireNamespace("magick", quietly = TRUE)) {
    .at_abort("Install {.pkg magick} to include previews.",
              class = "dependency", code = "MISSING_PACKAGE", call = call)
  }
  sidecars <- function(p) paste0(p, c("-journal", "-wal", "-shm"))
  if (any(.export_exists(sidecars(path)))) {
    .at_abort("SQLite sidecar files exist. Close the database and use a new path.",
              class = "io", code = "SQLITE_SIDECAR", call = call)
  }
  targets <- path
  transfer <- NULL
  if (!is.null(receipt_dir)) {
    .mobile_private_dir(receipt_dir, create = TRUE)
    x <- .mobile_materialize(x, indices)
    transfer <- substr(.mobile_hash(.new_identity_id("transfer")), 1L, 32L)
    receipt <- file.path(receipt_dir, paste0(transfer, ".rds"))
    if (.export_exists(receipt)) .mobile_conflict("Duplicate transfer ID.")
    targets <- c(path, receipt)
  }
  .export_bundle(targets, function(stage) {
    on.exit(unlink(sidecars(stage[[1]])), add = TRUE)
    tryCatch({
      .mobile_write(stage[[1]], x, indices, include_previews, transfer, scope)
      if (!is.null(transfer)) {
        record <- list(base = at_read_mobile(stage[[1]]),
                       origin = .mobile_origin(x, indices),
                       previous = .mobile_previous(x, indices))
        .atomic_save_rds(record, stage[[2]])
        Sys.chmod(stage[[2]], "0600")
      }
    },
      error = function(e) {
        if (inherits(e, "at_error")) rlang::cnd_signal(e)
        .at_fail("Mobile export failed: ", conditionMessage(e),
                 class = "io", code = "WRITE_FAILED")
      })
  }, overwrite)
  invisible(path)
}
