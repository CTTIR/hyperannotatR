# Model proposals: ROIs written by a model (source "model_proposal") that a
# rater still has to confirm. They are drawn dashed; completing the image
# confirms the ones left, recording who confirmed them and when.

.roi_is_proposal <- function(source, attributes) {
  identical(source, "model_proposal") &&
    !identical(attributes$review_status %||% "unreviewed", "reviewed")
}

.count_proposals <- function(project) {
  if (is.null(project)) return(0L)
  sum(vapply(project$layers, function(l)
    sum(vapply(l$rois, function(r) .roi_is_proposal(r$source, r$attributes), logical(1))),
    integer(1)))
}

.confirm_proposals <- function(project, rater = NULL, at = Sys.time()) {
  for (ln in names(project$layers)) {
    rois <- project$layers[[ln]]$rois
    for (k in seq_along(rois)) {
      r <- rois[[k]]
      if (!is.null(r$attributes$observation)) next
      if (!.roi_is_proposal(r$source, r$attributes)) next
      r$attributes$review_status <- "reviewed"
      r$attributes$reviewed_by <- rater %||% .default_author()
      r$attributes$reviewed_at <- format(at, "%Y-%m-%dT%H:%M:%S%z")
      rois[[k]] <- r
    }
    project$layers[[ln]]$rois <- rois
  }
  project
}
