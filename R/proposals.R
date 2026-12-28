# Dashed outlines distinguish model output without a positive decision.
# A rejected ROI stays in the project for provenance but is no longer pending.
.roi_is_proposal <- function(source, attributes) {
  identical(source, "model_proposal") &&
    !identical(attributes[["review_status"]], "reviewed")
}

.count_proposals <- function(project) {
  if (is.null(project)) return(0L)
  sum(vapply(project$layers, function(layer) {
    sum(vapply(layer$rois, function(r) {
      .roi_is_proposal(r$source, r$attributes) &&
        !identical(r$attributes[["review_status"]], "rejected")
    }, logical(1)))
  }, integer(1)))
}

# Registered observations have their own revision, lineage and review API.
.proposal_eligible <- function(roi, layer) {
  status <- roi$attributes[["review_status"]] %||% "unreviewed"
  identical(roi$source, "model_proposal") &&
    is.null(roi$attributes[["observation"]]) &&
    (identical(status, "unreviewed") || identical(status, "staged")) &&
    !isTRUE(roi$attributes[["locked"]]) && !isTRUE(layer$style$locked) &&
    !identical(layer$style$visible, FALSE) && !isTRUE(sf::st_is_empty(roi$geometry))
}

.review_proposal <- function(project, id, decision, rater = .app_rater()) {
  hit <- .find_roi(project, id)
  if (is.null(hit) || !.proposal_eligible(hit$roi, project$layers[[hit$layer]])) {
    .at_abort("Select one editable model proposal.", code = "REVIEW_UNAVAILABLE")
  }
  decision <- .check_choice(decision, c("reviewed", "rejected"))
  if (!.is_string(rater) || !nzchar(trimws(rater))) rater <- .default_author()
  if (!nzchar(trimws(rater))) {
    .at_abort("Set a reviewer name before reviewing.", code = "REVIEWER_REQUIRED")
  }
  roi <- hit$roi
  roi$attributes$review_status <- decision
  roi$attributes$reviewed_by <- rater
  roi$attributes$reviewed_at <- format(.now(), "%Y-%m-%dT%H:%M:%S%z")
  ids <- vapply(project$layers[[hit$layer]]$rois, `[[`, "", "id")
  project$layers[[hit$layer]]$rois[[match(id, ids)]] <- roi
  project
}

# A decision applies only to the reviewed shape and label. Keep the previous
# version in Shiny history. Leave legacy manual ROIs without a review field
# in their existing workflow.
.invalidate_edited_reviews <- function(before, after) {
  for (nm in names(after$layers)) {
    old <- before$layers[[nm]]$rois
    rois <- after$layers[[nm]]$rois
    if (!length(old) || identical(old, rois)) next
    ids <- vapply(old, `[[`, "", "id")
    previous <- match(vapply(rois, `[[`, "", "id"), ids)
    for (i in which(!is.na(previous))) {
      original <- old[[previous[i]]]
      if (is.null(original$attributes[["review_status"]]) &&
          !identical(original$source, "model_proposal")) next
      roi <- rois[[i]]
      if (identical(roi$geometry, original$geometry) &&
          identical(roi$level, original$level) &&
          identical(roi$label, original$label)) next
      roi$attributes$review_status <- "unreviewed"
      roi$attributes$reviewed_by <- NULL
      roi$attributes$reviewed_at <- NULL
      rois[[i]] <- roi
    }
    after$layers[[nm]]$rois <- rois
  }
  after
}
