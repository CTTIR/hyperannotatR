# A proposed observation stays attached to its geometry through project saves.
.observations <- function(project) {
  out <- list()
  for (layer in project$layers) {
    for (r in layer$rois) {
      obs <- r$attributes[["observation"]]
      if (is.null(obs)) next
      if (!is.null(out[[obs$id]])) .at_abort("Duplicate observation id.")
      out[[obs$id]] <- list(layer = layer$name, roi = r, record = obs)
    }
  }
  out
}

.observation_digest <- function(r) {
  .digest_json(list(label = r$label, level = r$level,
                    geometry = .roi_record(r, "target")$geometry_sha256))
}

.check_footprint <- function(g, image) {
  box <- unname(sf::st_bbox(g))
  if (any(!is.finite(box)) || any(box[1:2] < 0) || any(box[3:4] > at_dims(image)) ||
      !isTRUE(sf::st_is_valid(g)) || isTRUE(sf::st_is_empty(g))) {
    .at_abort("Observation outside valid image footprint.", code = "OUTSIDE_FOOTPRINT")
  }
}

#' Import registered observations and review individual proposals
#'
#' A project is bound to one recording, frame and slot. The transform matrix
#' maps zero-based source pixel centres into that frame. ROI vertices use
#' pixel edges, so a half-pixel translation surrounds the transformation.
#' Only explicit decisions can release an observation. Editing a parent marks
#' descendants stale. Rejected observations are retained in the audit history.
#'
#' @param project An annotation project.
#' @param records List of records with id, recording_id, slot (one-based),
#'   frame_id, track_id, transform_id, model_id, visibility, layer and roi.
#'   Optional parent_id references an earlier observation in this project.
#' @param transforms Named list keyed by transform_id, each containing
#'   recording_id, frame_id, slot, revision, verified and an invertible 3 by 3
#'   affine matrix in homogeneous coordinates. Supply reviewed transforms only.
#' @param id Observation ID.
#' @param decision One of accept, correct, reject or abstain.
#' @param revision Current [at_annotation_revision()] of the project.
#' @param reviewer Pseudonymous reviewer identifier.
#' @param roi Replacement ROI in target coordinates for a correction.
#' @return Updated project, or a list of positively reviewed records with
#'   ROI geometry and current revision. Export refuses unresolved observations.
#' @export
at_import_proposals <- function(project, records, transforms) {
  .check_project(project)
  if (!is.list(records) || !length(records) || !is.list(transforms) ||
      anyDuplicated(names(transforms))) .at_abort("Invalid proposal batch.")
  known <- .observations(project)
  for (r in records) {
    if (!is.list(r)) .at_abort("Expected one observation record.")
    for (k in c("id", "recording_id", "track_id", "frame_id", "transform_id",
                "model_id", "visibility", "layer")) {
      if (!.is_string(r[[k]]) || !nzchar(r[[k]])) .at_abort("Missing observation field {.val {k}}.")
    }
    r$slot <- .check_count(r$slot, min = 1L)
    if (!is.null(known[[r$id]])) .at_abort("Duplicate observation id.")
    if (!is.null(r$parent_id) && !identical(r$parent_id, NA_character_) &&
        (!.is_string(r$parent_id) || is.null(known[[r$parent_id]]))) {
      .at_abort("Unknown parent observation.")
    }
    tx <- transforms[[r$transform_id]]
    target <- list(recording_id = r$recording_id, frame_id = r$frame_id, slot = r$slot)
    bound <- project$meta$observation_target
    if (!is.list(tx) || !isTRUE(tx$verified) || !.is_string(tx$revision) ||
        !identical(tx$recording_id, r$recording_id) || !identical(tx$frame_id, r$frame_id) ||
        !isTRUE(tx$slot == r$slot) || (!is.null(bound) && !identical(bound, target)) ||
        (!is.null(project$image$meta$physical_slot) &&
         !isTRUE(project$image$meta$physical_slot == r$slot))) {
      .at_abort("Unverified transform or target mismatch.", code = "REGISTRATION_REQUIRED")
    }
    m <- tx$matrix
    if (!is.numeric(m) || !identical(dim(m), c(3L, 3L)) || any(!is.finite(m)) ||
        !all(m[3, ] == c(0, 0, 1)) || rcond(m) < 1e-10) {
      .at_abort("Invalid affine transform.")
    }
    roi <- r$roi
    .check_roi(roi)
    if (roi$level != 0L) .at_abort("Expected level zero ROI.")
    if (!all(m == diag(3))) {
      roi$geometry <- (roi$geometry - 0.5) * t(m[1:2, 1:2]) + (m[1:2, 3] + 0.5)
    }
    .check_footprint(roi$geometry, project$image)
    r$roi <- NULL
    r$transform_revision <- tx$revision
    r$transform_digest <- .digest_json(list(matrix = as.list(m), revision = tx$revision))
    r$decision <- "pending"
    r$history <- list()
    roi$attributes$observation <- r
    roi$attributes$review_status <- "unreviewed"
    roi$source <- "model_proposal"
    if (!r$layer %in% names(project$layers)) {
      project <- at_add_layer(project, at_layer(r$layer))
    }
    project$meta$observation_target <- target
    project <- at_add_roi(project, r$layer, roi)
    known <- .observations(project)
  }
  project
}

#' @rdname at_import_proposals
#' @export
at_review_observation <- function(project, id, decision, revision, reviewer, roi = NULL) {
  .check_project(project)
  .check_string(id)
  .check_string(reviewer)
  if (!identical(revision, at_annotation_revision(project))) {
    .at_abort("Stale annotation revision.", code = "STALE_REVISION")
  }
  decision <- .check_choice(decision, c("accept", "correct", "reject", "abstain"))
  refs <- .observations(project)
  target <- refs[[id]]
  if (is.null(target)) .at_abort("Unknown observation.")
  if ((decision == "correct") != !is.null(roi)) .at_abort("A correction requires replacement geometry.")
  if (!is.null(roi)) {
    .check_roi(roi)
    if (roi$level != 0L) .at_abort("Expected level zero ROI.")
    .check_footprint(roi$geometry, project$image)
  }
  affected <- id
  if (decision != "accept") {
    # Layer order may place a grandchild before its parent. Follow all
    # outgoing edges before recording any new decisions.
    parents <- vapply(refs, function(item) {
      item$record$parent_id %||% NA_character_
    }, character(1))
    frontier <- id
    while (length(frontier)) {
      children <- names(refs)[parents %in% frontier]
      frontier <- setdiff(children, affected)
      affected <- c(affected, frontier)
    }
  }
  for (key in affected) {
    item <- refs[[key]]
    r <- item$roi
    obs <- item$record
    if (key == id && !is.null(roi)) {
      r$geometry <- roi$geometry
      r$label <- roi$label
    }
    obs$decision <- if (key == id) decision else "stale"
    obs$reviewer <- reviewer
    obs$reviewed_at <- .now()
    obs$geometry_digest <- .observation_digest(r)
    obs$history <- c(obs$history, list(list(decision = obs$decision, reviewer = reviewer,
                       time = obs$reviewed_at, revision = revision, geometry = obs$geometry_digest)))
    r$attributes$observation <- obs
    r$attributes$review_status <- switch(obs$decision, accept = , correct = "reviewed",
                                          reject = "rejected", "unreviewed")
    rois <- project$layers[[item$layer]]$rois
    at <- which(vapply(rois, function(z) identical(z$id, r$id), logical(1)))
    project$layers[[item$layer]]$rois[[at]] <- r
  }
  project
}

#' @rdname at_import_proposals
#' @export
at_review_export <- function(project) {
  .check_project(project)
  records <- .observations(project)
  rev <- at_annotation_revision(project)
  out <- list()
  for (item in records) {
    obs <- item$record
    if (obs$decision == "reject") next
    parent <- obs$parent_id
    visited <- obs$id
    while (!is.null(parent) && !identical(parent, NA_character_)) {
      if (!.is_string(parent) || parent %in% visited ||
          is.null(records[[parent]]) ||
          !records[[parent]]$record$decision %in% c("accept", "correct")) {
        .at_abort("An observation needs a current, reviewed parent.",
                  code = "REVIEW_REQUIRED")
      }
      visited <- c(visited, parent)
      parent <- records[[parent]]$record$parent_id
    }
    if (!obs$decision %in% c("accept", "correct") ||
        !identical(item$roi$attributes$review_status, "reviewed") ||
        !identical(.observation_digest(item$roi), obs$geometry_digest)) {
      .at_abort("Explicit review required for pending or edited geometry.",
                code = "REVIEW_REQUIRED")
    }
    obs$roi <- item$roi
    obs$revision <- rev
    out[[length(out) + 1L]] <- obs
  }
  out
}

#' Create a local registration record for a reviewed observation
#'
#' Returns only the identities and geometry digest needed for the optional
#' qupflowR lossless mask protocol. No path, timestamp, reviewer or source
#' pixels are included. Keep the expected record on the trusted side.
#'
#' @inheritParams at_review_observation
#' @param source_sha256,interpretation_sha256 Verified lowercase SHA-256
#'   digests of the source and interpretation.
#' @param native_dims Source width and height in pixels.
#' @param transform The same named transform entry used for proposal import.
#' @return An hsi-registration-v1 list for local R validation.
#' @export
at_registered_record <- function(project, id, source_sha256, interpretation_sha256,
                                 native_dims, transform) {
  records <- at_review_export(project)
  selected <- Filter(function(r) identical(r$id, id), records)
  if (length(selected) != 1L) .at_abort("Reviewed observation required.")
  r <- selected[[1]]
  m <- transform$matrix
  for (hash in list(source_sha256, interpretation_sha256)) {
    if (!.is_string(hash) || !grepl("^[0-9a-f]{64}$", hash)) .at_abort("Invalid source digest.")
  }
  if (!isTRUE(transform$verified) || !identical(transform$recording_id, r$recording_id) ||
      !identical(transform$frame_id, r$frame_id) || !isTRUE(transform$slot == r$slot) ||
      !identical(.digest_json(list(matrix = as.list(m), revision = transform$revision)),
                 r$transform_digest)) .at_abort("Stale transform.")
  if (!is.numeric(native_dims) || length(native_dims) != 2L ||
      any(!is.finite(native_dims) | native_dims < 1 |
          native_dims > .Machine$integer.max | native_dims != floor(native_dims)) ||
      !is.numeric(m) || !identical(dim(m), c(3L, 3L)) ||
      any(!is.finite(m) | abs(m) > .Machine$integer.max | m != round(m)) ||
      !all(m[3, ] == c(0, 0, 1)) ||
      !all(crossprod(m[1:2, 1:2]) == diag(2))) {
    .at_abort("Only lossless pixel registration is supported.")
  }
  # Check the whole native footprint, independently of the visible ROI.
  xmax <- native_dims[1] - 1
  ymax <- native_dims[2] - 1
  corners <- rbind(c(0, xmax, 0, xmax), c(0, 0, ymax, ymax), 1)
  view <- (m %*% corners)[1:2, ]
  if (any(view < 0 | view >= at_dims(project$image))) {
    .at_abort("Native grid extends outside the review image.",
              code = "OUTSIDE_FOOTPRINT")
  }
  for (key in c(r$recording_id, r$frame_id, id, r$transform_revision)) {
    if (!grepl("^[A-Za-z0-9][A-Za-z0-9_.:-]{0,127}$", key)) {
      .at_abort("Expected pseudonymous registration identifiers.")
    }
  }
  list(contract = "hsi-registration-v1", recording_id = r$recording_id,
       frame_id = r$frame_id, slot = r$slot, stream = "cube", observation_id = id,
       source_sha256 = source_sha256, interpretation_sha256 = interpretation_sha256,
       revision_sha256 = sub("^sha256:", "", r$revision),
       geometry_sha256 = .geometry_sha256(r$roi$geometry),
       transform_revision = r$transform_revision, centre = "zero_based", units = "pixel",
       native_dims = as.integer(native_dims), view_dims = as.integer(at_dims(project$image)),
       forward = as.integer(t(m)), inverse = as.integer(round(t(solve(m)))),
       review = "reviewed", loss = "none")
}
