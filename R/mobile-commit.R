# Decisions are applied to a private R copy only after re-reading the device
# file, receipt and current target. No device metadata becomes an R path.
.mobile_decisions <- function(changes, accept, resolve, delete) {
  for (ids in list(accept, resolve, delete)) {
    if (!is.numeric(ids) || !is.null(dim(ids)) || anyNA(ids) || anyDuplicated(ids) ||
        !all(ids %in% changes$id)) {
      .at_abort("Select valid, distinct change IDs.", code = "MOBILE_SELECTION")
    }
  }
  selected <- changes[changes$id %in% accept, , drop = FALSE]
  if (!nrow(selected)) .at_abort("Select at least one change.", code = "EMPTY_SELECTION")
  if (!all(selected$allowed)) .mobile_conflict("A selected change is protected.")
  if (!setequal(resolve, selected$id[selected$conflict]) ||
      !setequal(delete, selected$id[selected$action == "delete"])) {
    .mobile_conflict("Confirm selected conflicts and deletions separately.")
  }
  selected
}

.mobile_update_roi <- function(roi, from, to, reviewer) {
  if (is.null(roi)) {
    plane <- list(c = to$plane_c, z = to$plane_z, t = to$plane_t)
    roi <- new_annot_roi(sf::st_sfc(to$geometry), to$roi_id, to$label, 0L,
                         attributes = list(plane = plane), author = "mobile",
                         source = to$source)
  }
  reshape <- !identical(from$geometry, to$geometry)
  correction <- !is.null(from) && (reshape || !identical(from$label, to$label))
  if (reshape) {
    roi$attributes <- .reshaped_attributes(roi$attributes)
    roi$geometry <- sf::st_sfc(to$geometry)
    roi$level <- 0L
    if (to$geometry_fidelity == "approximated") {
      roi$attributes$mobile_fidelity <- "approximated"
    }
  }
  roi$label <- to$label
  status <- to$review_status
  if (correction && identical(status, from$review_status) &&
      status %in% c("reviewed", "staged")) status <- "unreviewed"
  roi$attributes$review_status <- status
  decided <- status %in% c("reviewed", "rejected")
  roi$attributes$reviewed_by <- if (decided) reviewer
  roi$attributes$reviewed_at <- if (decided) format(.now(), "%Y-%m-%dT%H:%M:%S%z")
  roi$modified <- .now()
  roi
}

.mobile_apply_layer <- function(layer, name, rows, current, mobile, reviewer) {
  style <- .mobile_row(mobile$layers, match(name, mobile$layers$layer))
  if ("layer" %in% rows$action) {
    layer <- at_layer(name, style = at_style(visible = as.logical(style$visible),
      z = style$z, pattern = style$pattern, fill_alpha = style$fill_alpha,
      stroke_width = style$stroke_width))
  }
  if (is.null(layer)) .mobile_conflict("Accept the new layer first.")
  if ("style" %in% rows$action) layer$style$visible <- as.logical(style$visible)
  labels <- rows$label[rows$action == "label"]
  if (length(labels)) {
    palette <- mobile$labels[mobile$labels$layer == name, ]
    layer$labels <- c(layer$labels, labels)
    colours <- stats::setNames(palette$colour[match(labels, palette$label)], labels)
    layer$style$colour <- c(layer$style$colour, colours)
  }
  if (!length(layer$labels) && "layer" %in% rows$action) {
    .mobile_conflict("Select at least one label for the new layer.")
  }

  rois <- layer$rois
  ids <- vapply(rois, `[[`, "", "id")
  rows_roi <- rows[rows$action %in% c("add", "edit", "review"), ]
  old <- match(rows_roi$roi_id, current$rois$roi_id)
  new <- match(rows_roi$roi_id, mobile$rois$roi_id)
  pos <- match(rows_roi$roi_id, ids)
  added <- is.na(pos)
  pos[added] <- length(ids) + seq_len(sum(added))
  for (k in seq_len(nrow(rows_roi))) {
    from <- .mobile_row(current$rois, old[k])
    to <- .mobile_row(mobile$rois, new[k])
    if (!to$label %in% layer$labels && !identical(from$label, to$label)) {
      .mobile_conflict("Accept the new class first or restore the class in R.")
    }
    roi <- if (!added[k]) rois[[pos[k]]]
    rois[[pos[k]]] <- .mobile_update_roi(roi, from, to, reviewer)
  }
  ids <- vapply(rois, `[[`, "", "id")
  keep <- !ids %in% rows$roi_id[rows$action == "delete"]
  ids <- ids[keep]
  rois <- rois[keep]
  if ("order" %in% rows$action) {
    order <- mobile$rois$roi_id[mobile$rois$layer == name]
    if (!setequal(ids, order)) {
      .mobile_conflict("Draw order requires the same ROI set in both layers.")
    }
    rois <- rois[match(order, ids)]
  }
  layer$rois <- rois
  layer
}

.mobile_apply <- function(x, stage, selected, reviewer) {
  session <- inherits(x, "annot_session")
  m <- .mobile_entries(stage$mobile)
  r <- .mobile_entries(stage$current)
  ids <- unique(selected$entry_id)
  positions <- match(ids, stage$mobile$images$entry_id)
  indices <- stage$mobile$images$queue_position[positions]
  x <- .mobile_materialize(x, indices)
  previous <- .mobile_previous(x, indices)
  if (!identical(vapply(previous, .mobile_hash, ""), stage$revisions[ids])) {
    .mobile_conflict("A project changed while applying the return. Compare again.")
  }
  for (j in seq_along(ids)) {
    i <- indices[j]
    k <- positions[j]
    p <- if (session) x$projects[[i]] else x
    rows <- selected[selected$entry_id == ids[j], , drop = FALSE]
    if (session) {
      previous[[j]]$status <- x$manifest$status[i]
      if ("status" %in% rows$action) x <- at_set_status(x, i, m[[k]]$status)
    }
    for (name in unique(rows$layer[!is.na(rows$layer)])) {
      chosen <- rows[rows$layer %in% name, , drop = FALSE]
      p$layers[[name]] <- .mobile_apply_layer(p$layers[[name]], name, chosen,
                                             r[[k]], m[[k]], reviewer)
    }
    p$meta$annotation_revision <- .state_revision(p) + 1
    p <- .log_edit(p, "mobile_return", stage$mobile$transfer_id)
    at_validate(p)
    .check_review_status(p$layers)
    if (session) {
      x$projects[[i]] <- p
      x$manifest$n_rois[i] <- length(.all_roi_ids(p))
      x$manifest$modified[i] <- .now()
    } else x <- p
  }
  decisions <- stage$changes
  decisions$accepted <- decisions$id %in% selected$id
  key <- stage$mobile$transfer_id
  x$meta$mobile_returns[[key]] <- list(
    transfer_id = key, hash = stage$hash, baseline = stage$baseline,
    target = stage$target, reviewer = reviewer, at = .now(),
    decisions = decisions, previous = previous)
  x
}

.mobile_check_generation <- function(x, disk) {
  if (is.na(disk)) return(invisible(NULL))
  old <- at_load_session(file.path(x$out_dir, "_session.rds"))
  if (!identical(old$manifest$entry_id, x$manifest$entry_id) ||
      !identical(old$manifest$project_path, x$manifest$project_path) ||
      !identical(names(old$meta[["mobile_returns"]]), names(x$meta[["mobile_returns"]]))) {
    .mobile_conflict("Reload the saved session before applying a return.")
  }
}

#' @rdname at_stage_mobile
#' @export
at_commit_mobile <- function(x, stage, accept = integer(), reviewer,
                             resolve = integer(), delete = integer(), save = FALSE,
                             .save = NULL, call = rlang::caller_env()) {
  .check_flag(save, call = call)
  if (!inherits(stage, "annot_mobile_stage") || missing(reviewer) ||
      !.is_string(reviewer) || !nzchar(trimws(reviewer))) {
    .at_abort("Supply a staged return and reviewer name.", code = "MOBILE_SELECTION",
              call = call)
  }
  if (inherits(x, "annot_session")) x <- .migrate_session(x)
  if (save && !inherits(x, "annot_session")) {
    .at_abort("Only sessions have a checkpoint directory.", code = "MOBILE_SELECTION",
              call = call)
  }
  fresh <- at_stage_mobile(x, stage$path, receipt_dir = stage$receipt_dir)
  if (!identical(fresh, stage)) {
    .mobile_conflict("The return, comparison or target changed. Compare again.")
  }
  if (!is.null(fresh$receipt)) return(x)
  rows <- .mobile_decisions(fresh$changes, accept, resolve, delete)
  if (save) .mobile_check_generation(x, fresh$disk)
  candidate <- .mobile_apply(x, fresh, rows, trimws(reviewer))
  if (save) {
    writer <- .save %||% .save_checkpoint
    attr(candidate, "mobile_disk") <- fresh$disk
    candidate <- writer(candidate, candidate$cursor)
    if (!inherits(candidate, "annot_session") ||
        !identical(candidate$meta[["mobile_returns"]][[fresh$mobile$transfer_id]]$hash,
                   fresh$hash) || identical(.mobile_disk(candidate), fresh$disk)) {
      .at_abort("The writer did not confirm the checkpoint.",
                class = "io", code = "WRITE_FAILED", call = call)
    }
  }
  candidate
}
