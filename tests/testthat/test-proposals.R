proposal_event <- function(rv, payload = 1) {
  rv$display_ready <- TRUE
  list(entry_id = rv$entry_id, revision = rv$revision, payload = payload)
}

proposal_session <- function() {
  s <- at_example_session(2)
  s$autosave <- FALSE
  p <- at_current(s)
  layer <- names(p$layers)[1]
  for (status in c("unreviewed", "staged", "reviewed", "rejected")) {
    roi <- at_roi_rect(5, 5, 12, 12, "tumour", id = status,
                       source = "model_proposal", model = "rf-v1",
                       review_status = status)
    p <- at_add_roi(p, layer, roi)
  }
  p <- at_add_roi(p, layer, at_roi_point(3, 5, "tumour", id = "locked",
                                        source = "model_proposal", locked = TRUE))
  p <- at_add_roi(p, layer, at_roi_point(4, 5, "tumour", id = "manual"))
  p <- at_add_layer(p, at_layer("frozen", labels = "tumour"))
  p <- at_add_roi(p, "frozen", at_roi_point(4, 5, "tumour", id = "frozen",
                                            source = "model_proposal"))
  p$layers$frozen$style$locked <- TRUE
  obs <- list(id = "obs", recording_id = "demo", frame_id = "frame", slot = 1L,
              track_id = "track", transform_id = "tx", model_id = "model",
              visibility = "visible", layer = layer,
              roi = at_roi_rect(2, 2, 4, 4, "tumour", id = "registered"))
  tx <- list(tx = list(recording_id = "demo", slot = 1L, frame_id = "frame",
                       matrix = diag(3), revision = "r1", verified = TRUE))
  s$projects[[1]] <- at_import_proposals(p, list(obs), tx)
  s
}

test_that("Complete and Shift+Enter persist image status without reviewing ROIs", {
  sess <- proposal_session()
  shiny::testServer(.app_server(sess), {
    session$flushReact()
    before <- rv$project$layers
    rev <- rv$revision
    session$setInputs(`session-complete` = proposal_event(rv))
    expect_identical(rv$session$manifest$status[1], "complete")
    expect_identical(rv$cursor, 1L)
    expect_identical(rv$revision, rev)
    expect_identical(rv$project$layers, before)
    session$setInputs(key_commit_advance = proposal_event(rv))
    expect_identical(rv$cursor, 2L)
    expect_identical(rv$session$projects[[1]]$layers, before)
    saved <- at_load_session(file.path(sess$out_dir, "_session.rds"))
    expect_identical(saved$manifest$status[1], "complete")
    expect_identical(saved$projects[[1]]$layers, before)
    if (requireNamespace("RSQLite", quietly = TRUE)) {
      path <- tempfile(fileext = ".sqlite")
      p <- saved$projects[[1]]
      err <- tryCatch(at_export_mobile(p, path), error = identity)
      expect_identical(err$code, "REVIEW_REQUIRED")
      saved$projects[[1]] <- at_review_observation(
        p, "obs", "accept", at_annotation_revision(p), "expert"
      )
      at_export_mobile(saved, path, scope = "complete")
      mobile <- at_read_mobile(path)
      expect_identical(mobile$images$status, "complete")
      ids <- c("unreviewed", "staged", "reviewed", "rejected")
      expect_identical(mobile$rois$review_status[match(ids, mobile$rois$roi_id)], ids)
    }
  })
})

test_that("an explicit decision is bound to the displayed selection and revision", {
  withr::local_options(hyperannotatR.rater = "expert")
  sess <- proposal_session()
  shiny::testServer(.app_server(sess), {
    session$flushReact()
    before <- rv$project
    select <- function(id) {
      session$setInputs(`roitable-select` = proposal_event(rv, list(del_id = id)))
    }
    select("unreviewed")
    event <- proposal_event(rv, list(roi_id = "unreviewed"))
    select("staged")
    session$setInputs(`roitable-confirm_proposal` = event)
    expect_identical(rv$project, before)
    select("unreviewed")
    expect_match(output$`roitable-proposal_review`$html, "Confirm proposal")
    session$setInputs(`roitable-confirm_proposal` = event)
    roi <- .find_roi(rv$project, "unreviewed")$roi
    expect_identical(roi$attributes$review_status, "reviewed")
    expect_identical(roi$attributes$reviewed_by, "expert")
    expect_match(roi$attributes$reviewed_at, "^[0-9]{4}-")
    expect_identical(roi$attributes$model, "rf-v1")
    expect_identical(roi$source, "model_proposal")
    expect_identical(.count_proposals(rv$project), .count_proposals(before) - 1L)
    expect_false(.roi_is_proposal(roi$source, roi$attributes))
    expect_identical(.find_roi(rv$project, "staged"), .find_roi(before, "staged"))
    session$setInputs(key_undo = proposal_event(rv))
    expect_identical(rv$project$layers, before$layers)
    session$setInputs(`roitable-confirm_proposal` = event)
    expect_identical(rv$project$layers, before$layers)
    session$setInputs(key_redo = proposal_event(rv))
    expect_identical(.find_roi(rv$project, "unreviewed")$roi, roi)
    select("staged")
    session$setInputs(`roitable-reject_proposal` = proposal_event(rv, list(roi_id = "staged")))
    rejected <- .find_roi(rv$project, "staged")$roi
    expect_identical(rejected$attributes$review_status, "rejected")
    expect_identical(rejected$attributes$reviewed_by, "expert")
  })
})

test_that("regular review refuses protected, registered, decided and non-model ROIs", {
  shiny::testServer(.app_server(proposal_session()), {
    session$flushReact()
    before <- rv$project
    for (id in c("reviewed", "registered", "rejected", "manual", "locked", "frozen")) {
      session$setInputs(`roitable-select` = proposal_event(rv, list(del_id = id)))
      event <- proposal_event(rv, list(roi_id = id))
      session$setInputs(`roitable-confirm_proposal` = event)
      session$setInputs(`roitable-reject_proposal` = event)
    }
    session$setInputs(`roitable-select` = proposal_event(rv, list(del_id = "staged")))
    rv$layer_display <- "active"
    rv$active_layer <- "frozen"
    session$setInputs(`roitable-confirm_proposal` = proposal_event(rv, list(roi_id = "staged")))
    rv$layer_display <- "all"
    rv$read_only <- TRUE
    session$setInputs(`roitable-confirm_proposal` = proposal_event(rv, list(roi_id = "staged")))
    expect_identical(rv$project, before)
    expect_length(rv$undo, 0)
  })
})

test_that("edits need fresh review but cannot bypass a registered decision", {
  sess <- proposal_session()
  shiny::testServer(.app_server(sess), {
    session$flushReact()
    before <- rv$project
    edit <- function(id) {
      session$setInputs(`canvas-canvas_edited` = proposal_event(rv, list(
        roi_id = id, geometry = list(type = "Point", coordinates = c(42, 27)))))
    }
    for (id in c("registered", "rejected", "locked", "frozen")) edit(id)
    expect_identical(rv$project$layers, before$layers)
    edit("reviewed")
    roi <- .find_roi(rv$project, "reviewed")$roi
    expect_identical(roi$attributes$review_status, "unreviewed")
    expect_identical(roi$attributes$model, "rf-v1")
    expect_true(.roi_is_proposal(roi$source, roi$attributes))
    session$setInputs(key_undo = proposal_event(rv))
    expect_identical(rv$project$layers, before$layers)
  })
})

test_that("a class change clears only the current decision and preserves legacy manual ROIs", {
  p <- proposal_session()$projects[[1]]
  p <- .review_proposal(p, "unreviewed", "reviewed", "first")
  q <- p
  q$layers$annotations$rois[[1]]$label <- "stroma"
  q$layers$annotations$rois[[6]]$label <- "stroma"
  q <- .invalidate_edited_reviews(p, q)
  changed <- .find_roi(q, "unreviewed")$roi$attributes
  expect_identical(changed$review_status, "unreviewed")
  expect_null(changed$reviewed_by)
  expect_null(changed$reviewed_at)
  expect_identical(.find_roi(p, "unreviewed")$roi$attributes$reviewed_by, "first")
  expect_null(.find_roi(q, "manual")$roi$attributes$review_status)
})

test_that("copy forward cannot promote unresolved or registered model output", {
  s <- proposal_session()
  p <- s$projects[[1]]
  p <- at_review_observation(p, "obs", "accept", at_annotation_revision(p), "expert")
  q <- .copy_forward(p, at_current(at_goto(s, 2L)))
  expect_equal(nrow(at_rois(q)), 2L)
  copied <- q$layers$annotations$rois
  expect_identical(copied[[1]]$attributes$review_status, "unreviewed")
  expect_null(copied[[2]]$attributes$review_status)
})
