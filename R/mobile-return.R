# Only the pre-existing R host directory supplies trusted receipts. The device
# supplies a strict opaque key, never a pathname or a serialised R object.
.mobile_conflict <- function(message, code = "MOBILE_CONFLICT") {
  .at_fail(message, class = "conflict", code = code)
}

.mobile_hash <- function(x) digest::digest(x, algo = "sha256", serializeVersion = 2L)

.mobile_private_dir <- function(dir, create = FALSE) {
  .check_string(dir)
  if (!nzchar(dir) || .is_symlink(dir)) {
    .mobile_conflict("Choose a private, local receipt directory.")
  }
  if (create && !dir.exists(dir)) {
    dir.create(dir, recursive = TRUE, showWarnings = FALSE, mode = "0700")
  }
  if (!dir.exists(dir)) .mobile_conflict("No local receipt directory for this return.")
  normalizePath(dir, winslash = "/", mustWork = TRUE)
}

.mobile_materialize <- function(x, indices) {
  if (inherits(x, "annot_session")) {
    for (i in indices) x$projects[[i]] <- .mobile_session_project(x, i)
  } else {
    .validate_project_structure(x)
    id <- x$meta[["entry_id"]]
    if (!.is_string(id) || !grepl("^[A-Za-z0-9._-]+\\z", id, perl = TRUE) ||
        identical(id, "entry-0001")) {
      .mobile_conflict("A return needs a stable project entry_id or a session.")
    }
  }
  x
}

.mobile_projects <- function(x, indices) {
  if (inherits(x, "annot_session")) x$projects[indices] else list(x)
}

# No pixel payload, runtime handles or volatile timestamps in the identity.
.mobile_origin <- function(x, indices) {
  session <- inherits(x, "annot_session")
  m <- x$manifest
  keys <- lapply(.mobile_projects(x, indices), function(p) {
    img <- p$image
    .mobile_hash(list(img$source, img$backend, .source_files(img), .image_selection(img),
                      img$source_descriptor, img$level_dims, img$n_bands,
                      img$meta[["orientation"]], img$pixel_size, img$pixel_unit,
                      if (is.null(img$source_descriptor) && .holds_pixel_arrays(img))
                        img$handle))
  })
  list(kind = if (session) "session" else "project",
       ids = if (session) m$entry_id[indices] else x$meta[["entry_id"]],
       paths = if (session) m$path[indices], images = keys,
       grid = .mobile_hash(x$meta[["grid"]]))
}

.mobile_previous <- function(x, indices) {
  previous <- lapply(.mobile_projects(x, indices), function(p) {
    list(layers = p$layers, revision = .state_revision(p))
  })
  ids <- if (inherits(x, "annot_session")) x$manifest$entry_id[indices] else x$meta$entry_id
  stats::setNames(previous, ids)
}

.mobile_disk <- function(x) {
  if (!inherits(x, "annot_session")) return(NULL)
  path <- file.path(x$out_dir, "_session.rds")
  if (file.exists(path)) .sha256_file(path) else NA_character_
}

.mobile_revision <- function(x) {
  projects <- if (inherits(x, "annot_session")) x$projects else list(x)
  # Exclude mutable image caches. Include all loaded projects, even unsaved
  # edits outside the transfer, since a checkpoint saves the entire queue.
  .mobile_hash(list(x$manifest, x$meta, x$layer_spec, x$labels, x$out_dir,
                    lapply(projects, function(p) {
                      if (!is.null(p)) list(p$layers, p$meta, p$provenance,
                                           p$image$source_descriptor, p$image$level_dims)
                    })))
}

.mobile_payload <- function(x) {
  x$metadata <- x$metadata[order(names(x$metadata), method = "radix")]
  # The reader orders by parent and ordinal. Gaps and JSON spelling do not
  # change the displayed drawing. Numeric coordinates come from parsed sfgs.
  x$layers$layer_order <- x$labels$label_order <- x$rois$roi_order <- NULL
  x$rois$geometry_json <- NULL
  x$labels$colour <- toupper(x$labels$colour)
  x
}

.mobile_baseline <- function(dir, key) {
  if (is.null(key)) .mobile_conflict("No transfer ID. Inspect with at_read_mobile().")
  file <- file.path(dir, paste0(key, ".rds"))
  if (!file.exists(file) || .is_symlink(file) || dir.exists(file)) {
    .mobile_conflict("No matching local mobile receipt.", "UNKNOWN_TRANSFER")
  }
  record <- tryCatch(readRDS(file), error = function(e) NULL)
  if (!identical(record$base$transfer_id, key) ||
      !identical(record$origin$ids, record$base$images$entry_id)) {
    .mobile_conflict("The private receipt is invalid.")
  }
  record
}

.mobile_check_origin <- function(base, mobile, session) {
  fixed <- setdiff(names(base$images), "status")
  if (!identical(base$images[fixed], mobile$images[fixed]) ||
      !identical(base$previews, mobile$previews) ||
      !identical(.mobile_payload(base)$metadata, .mobile_payload(mobile)$metadata) ||
      (session && anyNA(mobile$images$status))) {
    .mobile_conflict("The returned image set, preview, dimensions or metadata changed.")
  }
}

#' Compare and accept changes from a mobile snapshot
#'
#' Stage a closed SQLite return against the private export receipt and the
#' current R object. Inspect the changes before accepting individual IDs.
#'
#' @param x The original [annot_session] or [annot_project] with current edits.
#' @param path Path to the returned SQLite file. Keep it until commit.
#' @param receipt_dir Trusted directory used for [at_export_mobile()]. Defaults
#'   to `file.path(x$out_dir, "mobile-receipts")` for sessions. Use a private
#'   location outside device uploads. The directory holds R objects.
#' @param call The calling environment, for error reporting.
#' @param stage Unmodified result of `at_stage_mobile()`.
#' @param accept Integer IDs from `stage$changes` to apply. Unselected rows
#'   are recorded as skipped. Accept dependent layers and labels explicitly.
#' @param reviewer Non-empty name of the person approving these changes.
#' @param resolve Accepted conflict IDs requiring a second decision.
#' @param delete Accepted deletion IDs requiring a second decision.
#' @param save If true, checkpoint the complete session in its output directory
#'   after checking the on-disk generation. The default returns an updated copy
#'   in memory. Save standalone projects with [at_save_project()].
#' @param .save Optional session checkpoint callback for the annotation app.
#'
#' @details
#' An ordinary export without a receipt can only be inspected with
#' [at_read_mobile()]. A transfer closes after one successful commit. A new
#' comparison of the same return yields the existing receipt. Use a new
#' export for a different return or for previously skipped edits.
#'
#' Changes to locked or registered observations are blocked. A new label
#' affects only its project. A correction cannot inherit an old confirmation.
#' Pending decisions stay pending when the image is marked complete. Review
#' the original image before accepting a mobile decision. The receipt is
#' a link to a local baseline, not proof of the sender's identity.
#'
#' @return `at_stage_mobile()` returns an `annot_mobile_stage` list with
#'   `base`, `mobile`, `current` snapshots and a `changes` table with integer
#'   `id`, `action`, `reason`, `allowed` and `conflict`. For a repeat return,
#'   `receipt` contains the earlier decision. `at_commit_mobile()` returns the
#'   updated object. Its `meta$mobile_returns` records decisions, the reviewer,
#'   hashes and the previous layers of affected entries.
#' @seealso [at_export_mobile()], [at_read_mobile()]
#' @export
#' @examplesIf requireNamespace("DBI", quietly = TRUE) && requireNamespace("RSQLite", quietly = TRUE)
#' dir <- tempfile()
#' s <- at_session(at_example_path("cube"), labels = "tissue", out_dir = dir)
#' f <- file.path(dir, "copy.sqlite")
#' at_export_mobile(s, f, receipt_dir = file.path(dir, "mobile-receipts"))
#' # After the edited file has been returned, inspect the differences.
#' stage <- at_stage_mobile(s, f)
#' stage$changes
#' unlink(dir, recursive = TRUE)
at_stage_mobile <- function(x, path, receipt_dir = NULL, call = rlang::caller_env()) {
  session <- inherits(x, "annot_session")
  if (session) {
    x <- .migrate_session(x)
    receipt_dir <- receipt_dir %||% file.path(x$out_dir, "mobile-receipts")
  } else {
    .check_project(x, call = call)
  }
  mobile <- at_read_mobile(path)
  dir <- .mobile_private_dir(receipt_dir)
  record <- .mobile_baseline(dir, mobile$transfer_id)
  base <- record$base
  .mobile_check_origin(base, mobile, session)
  indices <- base$images$queue_position
  if (session && !identical(x$manifest$entry_id[indices], base$images$entry_id)) {
    .mobile_conflict("Project queue changed since export.")
  }
  target <- .mobile_revision(x)
  disk <- .mobile_disk(x)
  x <- .mobile_materialize(x, indices)
  if (!identical(.mobile_origin(x, indices), record$origin)) {
    .mobile_conflict("Image, selection, grid or project identity changed since export.")
  }
  tmp <- tempfile(fileext = ".sqlite")
  on.exit(unlink(c(tmp, paste0(tmp, c("-journal", "-wal", "-shm")))))
  .mobile_write(tmp, x, indices, FALSE)
  current <- at_read_mobile(tmp)
  projects <- .mobile_previous(x, indices)
  prior <- x$meta[["mobile_returns"]][[mobile$transfer_id]]
  hash <- .mobile_hash(.mobile_payload(mobile))
  if (!is.null(prior) && !identical(prior$hash, hash)) {
    .mobile_conflict("Transfer already closed with a different return. Export again.")
  }
  changes <- if (is.null(prior)) {
    .mobile_diff(base, mobile, current, record$previous, projects,
                 session, !is.null(x$meta[["grid"]]))
  } else .mobile_empty_changes()
  structure(list(path = normalizePath(path, winslash = "/"), receipt_dir = dir,
                 base = base, mobile = mobile, current = current, changes = changes,
                 target = target, disk = disk, hash = hash, receipt = prior,
                 revisions = vapply(projects, .mobile_hash, ""),
                 baseline = .mobile_hash(record)), class = "annot_mobile_stage")
}
