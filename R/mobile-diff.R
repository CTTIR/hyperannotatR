# The wire reader has already enforced uniqueness and parent links.
# Use frame indices, never concatenated user strings, for composite keys.
.mobile_entries <- function(snapshot) {
  x <- .mobile_payload(snapshot)
  split_rows <- function(df) {
    split(df, factor(df$entry_id, levels = x$images$entry_id))
  }
  Map(function(layers, labels, rois, status) {
    list(layers = layers, labels = labels, rois = rois, status = status)
  }, split_rows(x$layers), split_rows(x$labels), split_rows(x$rois), x$images$status)
}

.mobile_row <- function(df, i) {
  if (is.na(i)) return(NULL)
  lapply(df, `[[`, i)
}

.mobile_empty_changes <- function() {
  data.frame(id = integer(), entry_id = character(), action = character(),
             layer = character(), roi_id = character(), label = character(),
             reason = character(), allowed = logical(), conflict = logical(),
             before = character(), incoming = character(), current = character())
}

.mobile_rois_by_id <- function(project) {
  rois <- do.call(c, unname(lapply(project$layers, `[[`, "rois")))
  if (!length(rois)) return(list())
  stats::setNames(rois, vapply(rois, `[[`, "", "id"))
}

.mobile_protected <- function(roi) {
  isTRUE(roi$attributes[["locked"]]) ||
    !is.null(roi$attributes[["observation"]]) ||
    identical(roi$attributes[["review_status"]], "rejected")
}

.mobile_roi_text <- function(row) {
  if (is.null(row)) return("-")
  paste(row$label, row$review_status, row$geometry_fidelity, sep = " / ")
}

.mobile_roi_diff <- function(b, m, r, old, live, locked, dims, add) {
  ids <- union(b$roi_id, m$roi_id)
  bi <- match(ids, b$roi_id)
  mi <- match(ids, m$roi_id)
  ri <- match(ids, r$roi_id)
  oi <- match(ids, names(old))
  li <- match(ids, names(live))
  invariant <- c("source", "layer", "locked", "plane_c", "plane_z", "plane_t")
  for (j in seq_along(ids)) {
    base <- .mobile_row(b, bi[j])
    incoming <- .mobile_row(m, mi[j])
    if (identical(incoming, base)) next
    current <- .mobile_row(r, ri[j])
    if (identical(incoming, current)) next
    original <- if (!is.na(oi[j])) old[[oi[j]]]
    local <- if (!is.na(li[j])) live[[li[j]]]
    layer <- (base %||% incoming)$layer
    action <- if (is.null(base)) "add" else if (is.null(incoming)) "delete" else
      if (identical(base[names(base) != "review_status"],
                    incoming[names(incoming) != "review_status"])) "review" else "edit"
    conflict <- !identical(original, local) ||
      "reviewed" %in% c(base$review_status, current$review_status)
    block <- NULL
    if (layer %in% locked || .mobile_protected(original) || .mobile_protected(local)) {
      block <- "Locked, rejected or registered in R"
    } else if (is.null(base) && !is.null(current)) {
      block <- "New ID collides with an R annotation"
    } else if (!is.null(base) && is.null(current)) {
      block <- "Deleted in R"
    } else if (!is.null(base) && !identical(base[invariant], current[invariant])) {
      block <- "Layer, source or plane changed in R"
    } else if (!is.null(incoming)) {
      if (is.null(base)) {
        if (!incoming$source %in% c("manual", "assisted", "copied") ||
            incoming$locked != 0L || is.null(incoming$geometry)) {
          block <- "Unsupported new ROI origin, lock or geometry"
        }
      } else if (!identical(base[invariant], incoming[invariant]) ||
                 !identical(base$geometry_fidelity, incoming$geometry_fidelity) ||
                 (!identical(base$source_level, incoming$source_level) &&
                  (incoming$source_level != 0L || identical(base$geometry, incoming$geometry)))) {
        block <- "Mobile provenance, layer, lock, plane or precision changed"
      } else if (is.null(incoming$geometry) && !is.null(base$geometry)) {
        block <- "Clearing geometry requires explicit deletion"
      } else if (action == "review" &&
                 (!identical(current$geometry, base$geometry) ||
                  !identical(current$label, base$label))) {
        block <- "The decision refers to an older shape or class"
      }
      if (!is.null(incoming$geometry) && !identical(base$geometry, incoming$geometry)) {
        bounds <- sf::st_bbox(incoming$geometry)
        if (any(bounds[1:2] < 0 | bounds[3:4] > dims)) {
          block <- "New geometry extends beyond the source image"
        }
      }
    }
    reason <- block %||% if (conflict) "Changed in R or previously confirmed" else
      if (action == "delete") "Confirm removal separately" else "Mobile change"
    add(action, .mobile_roi_text(base), .mobile_roi_text(incoming),
        .mobile_roi_text(current), layer, ids[j], incoming$label %||% base$label,
        reason, is.null(block), conflict || !is.null(block))
  }
}

.mobile_layer_diff <- function(b, m, r, old, live, grid, dims, add) {
  names_b <- b$layers$layer
  names_m <- m$layers$layer
  names_r <- r$layers$layer
  if (!identical(intersect(names_m, names_b), names_b)) {
    .mobile_conflict("A layer was removed, renamed or reordered.")
  }
  locked <- union(b$layers$layer[b$layers$locked == 1L], r$layers$layer[r$layers$locked == 1L])
  locked <- union(locked, setdiff(names_b, names_r))
  for (layer in names_m) {
    base <- .mobile_row(b$layers, match(layer, names_b))
    incoming <- .mobile_row(m$layers, match(layer, names_m))
    current <- .mobile_row(r$layers, match(layer, names_r))
    if (is.null(base)) {
      if (is.null(current)) {
        permitted <- !grid && incoming$locked == 0L && incoming$z >= 0L
        add("layer", "-", paste(layer, "z", incoming$z), "-", layer,
            reason = if (permitted) "New project layer" else "Grid or lock prevents addition",
            allowed = permitted)
        if (!permitted) locked <- union(locked, layer)
      } else if (!identical(incoming, current)) {
        .mobile_conflict("New mobile layer collides with a different R layer.")
      }
    } else {
      fixed <- setdiff(names(base), "visible")
      if (!identical(base[fixed], incoming[fixed])) {
        .mobile_conflict("A layer lock or style changed on the device.")
      }
      if (base$visible != incoming$visible && !identical(incoming$visible, current$visible)) {
        show <- function(v) if (is.null(v)) "-" else if (v == 1L) "shown" else "hidden"
        add("style", show(base$visible), show(incoming$visible), show(current$visible),
            layer, reason = "Layer visibility", allowed = !grid && !layer %in% locked)
      }
    }
    colours <- function(d) {
      rows <- d$labels[d$labels$layer == layer, ]
      stats::setNames(rows$colour, rows$label)
    }
    bc <- colours(b)
    mc <- colours(m)
    rc <- colours(r)
    if (!identical(mc[names(mc) %in% names(bc)], bc)) {
      .mobile_conflict("A class was removed, reordered or recoloured.")
    }
    for (label in setdiff(names(mc), names(bc))) {
      if (label %in% names(rc)) {
        if (rc[[label]] != mc[[label]]) .mobile_conflict("Class colour collision.")
        next
      }
      add("label", "-", paste(label, mc[[label]]), "-", layer, label = label,
          reason = if (grid) "Add to the rating grid in R first" else "New project class",
          allowed = !grid && !layer %in% locked)
    }
    order_of <- function(d) d$rois$roi_id[d$rois$layer == layer]
    before <- order_of(b)
    after <- order_of(m)
    now <- order_of(r)
    default <- c(intersect(before, after), setdiff(after, before))
    if (!identical(default, after) && !identical(now, after)) {
      protected <- any(vapply(c(old[before], live[now]), .mobile_protected, logical(1)))
      text <- function(x) paste(x, collapse = ", ")
      add("order", text(before), text(after), text(now), layer,
          reason = "Review the draw order separately", conflict = !identical(now, before),
          allowed = !protected && !layer %in% locked)
    }
  }
  .mobile_roi_diff(b$rois, m$rois, r$rois, old, live, locked, dims, add)
}

.mobile_diff <- function(base, mobile, current, previous, projects, session, grid) {
  b <- .mobile_entries(base)
  m <- .mobile_entries(mobile)
  r <- .mobile_entries(current)
  out <- list()
  add <- function(action, before, incoming, current, layer = NA_character_,
                  roi_id = NA_character_, label = NA_character_, reason = "",
                  allowed = TRUE, conflict = FALSE) {
    out[[length(out) + 1L]] <<- list(entry_id = id, action = action, layer = layer,
      roi_id = roi_id, label = label, reason = reason, allowed = allowed,
      conflict = conflict, before = before, incoming = incoming, current = current)
  }
  for (i in seq_along(b)) {
    id <- base$images$entry_id[i]
    if (!identical(b[[i]]$status, m[[i]]$status) &&
        !identical(m[[i]]$status, r[[i]]$status)) {
      add("status", b[[i]]$status, m[[i]]$status, r[[i]]$status,
          reason = if (session) "Image status only" else "Queue status requires a session",
          allowed = session, conflict = !identical(b[[i]]$status, r[[i]]$status))
    }
    dims <- c(base$images$width[i], base$images$height[i])
    .mobile_layer_diff(b[[i]], m[[i]], r[[i]], .mobile_rois_by_id(previous[[i]]),
                       .mobile_rois_by_id(projects[[i]]), grid, dims, add)
  }
  template <- .mobile_empty_changes()
  if (!length(out)) return(template)
  columns <- lapply(names(template)[-1], function(key) {
    vapply(out, `[[`, template[[key]][NA_integer_], key, USE.NAMES = FALSE)
  })
  names(columns) <- names(template)[-1]
  data.frame(id = seq_along(out), columns, check.names = FALSE)
}
