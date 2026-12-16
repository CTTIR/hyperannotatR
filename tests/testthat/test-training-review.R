test_that("training refuses unresolved labels before creating a dataset", {
  img <- at_example_image("cube")
  dest <- file.path(withr::local_tempdir(), "training")
  project <- function(source, status = NULL) {
    r <- at_roi_rect(3, 3, 7, 9, "target", source = source)
    r$attributes$review_status <- status
    at_project(img, at_layer_add(at_layer("objects", labels = "target"), r))
  }
  write <- function(x) {
    at_training_export(x, dest, mask_format = "npy", tile_size = 128L,
                       group_by = "subject_id",
                       groups = data.frame(entry_id = "entry-0001", subject_id = "synthetic"))
  }
  failure <- function(x) tryCatch({write(x); "accepted"}, error = function(e) e$code)
  for (status in c("unreviewed", "rejected", "staged")) {
    expect_identical(failure(project("vendor", status)), "REVIEW_REQUIRED")
    expect_false(dir.exists(dest))
    if (dir.exists(dest)) unlink(dest, recursive = TRUE)
  }
  for (origin in c("vendor", "vendor_annotation", "model_proposal", "dnn_prediction")) {
    expect_identical(failure(project(origin)), "REVIEW_REQUIRED")
    expect_false(dir.exists(dest))
    if (dir.exists(dest)) unlink(dest, recursive = TRUE)
  }
  expect_identical(failure(project("manual", "unreviewed")), "REVIEW_REQUIRED")
  if (dir.exists(dest)) unlink(dest, recursive = TRUE)
  expect_s3_class(write(project("vendor", "reviewed")), "at_training_export")
  unlink(dest, recursive = TRUE)
  expect_s3_class(write(project("manual")), "at_training_export")
})
