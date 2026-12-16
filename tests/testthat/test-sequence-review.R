test_that("standard TIVITA profile checks integer dimensions even at valid length", {
  f <- file.path(withr::local_tempdir(), "probe_SpecCube.dat")
  con <- file(f, "wb")
  writeBin(c(480L, 640L, 100L), con, endian = "big")
  seek(con, 122880011, rw = "write")
  writeBin(raw(1), con)
  close(con)
  expect_equal(file.size(f), 122880012)
  expect_error(at_read_image(f, backend = "tivita"), class = "at_validation_error")
})

test_that("propagated observations require explicit current review", {
  p <- at_project(at_example_image("cube"))
  r <- list(id = "p1", recording_id = "demo", frame_id = "f1", slot = 1L,
            track_id = "trk", transform_id = "tx", model_id = "m1",
            visibility = "visible", roi = at_roi_rect(0, 0, 2, 2, "target"),
            layer = "target")
  tx <- list(tx = list(recording_id = "demo", slot = 1L, frame_id = "f1",
                       matrix = diag(3), revision = "r1", verified = TRUE))
  s <- at_import_proposals(p, list(r), tx)
  expect_error(at_review_export(.confirm_proposals(s)), "review")
  rev <- at_annotation_revision(s)
  a <- at_review_observation(s, "p1", "accept", rev, "rater-1")
  expect_equal(at_review_export(a)[[1]]$id, "p1")
  sha <- strrep("a", 64)
  reg <- at_registered_record(a, "p1", sha, sha, at_dims(a$image), tx$tx)
  expect_identical(reg$contract, "hsi-registration-v1")
  expect_identical(reg$forward, reg$inverse)
  expect_error(at_registered_record(a, "p1", sha, sha, c(1, 1),
                                     utils::modifyList(tx$tx, list(revision = "r2"))))
  expect_error(at_review_observation(a, "p1", "accept", rev, "other"), "revision")
  tx$tx$verified <- FALSE
  expect_error(at_import_proposals(p, list(r), tx))
})

test_that("registered proposals invalidate descendants and survive project storage", {
  p <- at_project(at_example_image("cube"))
  r <- list(id = "p1", recording_id = "demo", frame_id = "f1", slot = 1L,
            track_id = "trk", transform_id = "tx", model_id = "m1",
            visibility = "visible", roi = at_roi_rect(0, 0, 2, 2, "target"),
            layer = "target")
  child <- r
  child$id <- "p2"
  child$parent_id <- "p1"
  tx <- list(tx = list(recording_id = "demo", slot = 1L, frame_id = "f1",
                       matrix = rbind(c(1, 0, 2), c(0, -1, 4), c(0, 0, 1)),
                       revision = "r1", verified = TRUE))
  s <- at_import_proposals(p, list(r, child), tx)
  expect_equal(as.numeric(sf::st_bbox(s$layers$target$rois[[1]]$geometry)), c(2, 3, 4, 5))
  s <- at_review_observation(s, "p1", "accept", at_annotation_revision(s), "one")
  s <- at_review_observation(s, "p2", "accept", at_annotation_revision(s), "two")
  f <- withr::local_tempfile(fileext = ".rds")
  at_save_project(s, f)
  s <- at_load_project(f)
  expect_length(at_review_export(s), 2)
  expect_error(at_training_export(s, tempfile()), "group")
  s <- at_review_observation(s, "p1", "correct", at_annotation_revision(s),
                             "three", at_roi_rect(1, 2, 3, 5, "target"))
  expect_error(at_review_export(s), "review")
})

test_that("count units require an evidenced single scaling operation", {
  x <- structure(array(5000, c(1, 1, 1)), storage_unit = "counts")
  s <- structure(list(status = "ok", values = x, after = list(processing_mode = 2L),
                      quality = matrix(3L), frame_flags = 7L), class = "annot_slot")
  expect_error(at_convert_values(x, "reflectance", "absorbance"), "calibration")
  expect_error(at_physical_tile(s), "calibration")
  cal <- list(verified = TRUE, value_unit = "reflectance", scale = 1 / 10000,
              evidence = "fixture")
  y <- at_physical_tile(s, calibration = cal, policy = "exploratory")
  expect_identical(y[1], 0.5)
  expect_identical(attr(y, "quality"), matrix(3L))
  expect_equal(at_convert_values(y, to = "absorbance")[1], 0.30103, tolerance = 1e-6)
  expect_error(at_convert_values(y, "raw", calibration = cal), "Repeated")
  expect_error(at_read_slot(NULL, 1, 1, 1, 18.9), "whole")
})

test_that("strict physical conversion requires explicit Cubert support", {
  s <- structure(list(status = "ok", values = array(5000, c(1, 2, 1)),
                      after = list(processing_mode = 2L),
                      quality = matrix(c(0L, 24L), 1), frame_flags = 0L,
                      provenance = list(mode = "stored")), class = "annot_slot")
  cal <- list(verified = TRUE, value_unit = "reflectance", scale = 1 / 10000,
              evidence = "fixture")
  y <- at_physical_tile(s, calibration = cal)
  expect_identical(as.vector(y), c(0.5, NA_real_))
  expect_identical(attr(y, "valid"), matrix(c(TRUE, FALSE), 1))
  expect_identical(attr(y, "source_provenance"), s$provenance)
  s$frame_flags <- 80L
  err <- tryCatch(at_physical_tile(s, calibration = cal), error = identity)
  expect_identical(err$code, "QUALITY_UNRESOLVED")
  y <- at_physical_tile(s, calibration = cal, policy = "exploratory")
  expect_identical(as.vector(y), c(0.5, 0.5))
  expect_identical(attr(y, "valid"), matrix(c(NA, FALSE), 1))
  expect_identical(attr(y, "quality_policy"), "exploratory")
  s$frame_flags <- 0L
  s$quality <- NULL
  err <- tryCatch(at_physical_tile(s, calibration = cal), error = identity)
  expect_identical(err$code, "QUALITY_UNRESOLVED")
})

test_that("TIVITA context and pixel counts independently block strict scaling", {
  x <- at_example_image("cube")
  x$meta$quantity <- "reflectance"
  cal <- list(verified = TRUE, value_unit = "reflectance", scale = 1,
              evidence = "test reference")
  for (reason in c("ambient_warning", "conflict", "malformed", "ambient_clear")) {
    x$meta$acquisition_qc <- list(context = reason, ambient = FALSE,
      ambient_pixels = as.integer(reason == "ambient_clear"))
    err <- tryCatch(at_physical_tile(x, calibration = cal), error = identity)
    expect_identical(err$code, "QUALITY_UNRESOLVED")
  }
  x$meta$acquisition_qc <- list(context = "missing")
  y <- at_physical_tile(x, calibration = cal)
  expect_identical(attr(y, "acquisition_qc"), x$meta$acquisition_qc)
  cal$evidence <- " "
  err <- tryCatch(at_physical_tile(x, calibration = cal), error = identity)
  expect_identical(err$code, "CALIBRATION_REQUIRED")
})
