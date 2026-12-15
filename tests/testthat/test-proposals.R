app_event <- function(rv, payload = 1) {
  if (!is.null(rv$project)) rv$display_ready <- TRUE
  list(entry_id = rv$entry_id, revision = rv$revision, payload = payload)
}

test_that("model proposals are counted, drawn dashed and confirmed on Complete", {
  proj <- at_project(at_example_image("cube"))
  proj <- at_add_layer(proj, at_layer("cord", labels = "cord"))
  proj <- at_add_roi(proj, "cord", at_roi_rect(1, 1, 20, 20, label = "cord",
                                                source = "model_proposal", model = "rf-v1"))
  proj <- at_add_roi(proj, "cord", at_roi_rect(30, 30, 40, 40, label = "cord"))
  expect_equal(.count_proposals(proj), 1L)
  fc <- .canvas_features(proj)
  expect_equal(sort(vapply(fc$features, function(f) isTRUE(f$properties$proposed), logical(1))),
               c(FALSE, TRUE))
  done <- .confirm_proposals(proj, rater = "rheller")
  expect_equal(.count_proposals(done), 0L)
  r <- Filter(function(r) identical(r$source, "model_proposal"), done$layers$cord$rois)[[1]]
  expect_equal(r$attributes$review_status, "reviewed")
  expect_equal(r$attributes$reviewed_by, "rheller")
  expect_equal(r$attributes$model, "rf-v1")
})

test_that("Complete in the app confirms proposals", {
  sess <- at_example_session(2)
  p <- sess$projects[[1]] %||% at_current(sess)
  ln <- names(p$layers)[1]
  p <- at_add_roi(p, ln, at_roi_rect(5, 5, 30, 30, label = p$layers[[ln]]$labels[1] %||% "roi",
                                     source = "model_proposal"))
  sess$projects[[1]] <- p
  shiny::testServer(.app_server(sess), {
    session$flushReact()
    expect_equal(.count_proposals(rv$project), 1L)
    session$setInputs(key_commit_advance = app_event(rv))
    expect_identical(rv$cursor, 2L)
    expect_equal(.count_proposals(rv$session$projects[[1]]), 0L)
    saved <- readRDS(file.path(sess$out_dir, "_session.rds"))
    expect_equal(.count_proposals(saved$projects[[1]]), 0L)
  })
})
