skip_if_not_installed("DBI")
skip_if_not_installed("RSQLite")

mobile_db <- function(path) {
  con <- DBI::dbConnect(RSQLite::SQLite(), path, flags = RSQLite::SQLITE_RO)
  withr::defer(DBI::dbDisconnect(con), envir = parent.frame())
  con
}

test_that("a mobile snapshot retains pixel geometry, styles and review state only", {
  img <- small_image()
  img$level_dims[[2]] <- c(40L, 25L)
  img$source <- "private-path/secret-image.tif"
  roi <- at_roi_point(3.125, 4, "A's \u00d6dem", level = 1L, id = "point",
                      author = "secret-author", note = "secret-note",
                      source = "model_proposal", locked = TRUE,
                      plane = list(z = 2L), review_status = "unreviewed")
  style <- at_style(colour = "#336699", visible = FALSE, z = 2L)
  layer <- at_layer_add(at_layer("l'1", labels = "unused", style = style), roi)
  p <- at_project(img, list(at_layer("empty"), at_layer_add(layer, donut_roi())),
                  name = "secret-name", entry_id = "stable-id")
  path <- file.path(withr::local_tempdir(), "app.sqlite")
  expect_identical(at_export_mobile(p, path), path)
  con <- mobile_db(path)
  expect_identical(DBI::dbGetQuery(con, "PRAGMA user_version")[[1]], 1L)
  expect_identical(DBI::dbGetQuery(con, "PRAGMA integrity_check")[[1]], "ok")
  expect_equal(nrow(DBI::dbGetQuery(con, "PRAGMA foreign_key_check")), 0L)
  meta <- DBI::dbReadTable(con, "metadata")
  values <- stats::setNames(meta$value, meta$key)
  expect_identical(values[["contract"]], "annotatr-mobile-v1")
  expect_identical(values[["coordinate_schema"]], "annotatR-pixel-level-v1")
  expect_identical(values[["y_axis"]], "down")
  expect_identical(values[["coordinate_level"]], "0")
  expect_identical(DBI::dbReadTable(con, "images")$entry_id, "stable-id")
  layers <- DBI::dbGetQuery(con, "SELECT * FROM layers ORDER BY layer_order")
  expect_identical(layers$layer, c("empty", "l'1"))
  expect_identical(layers$visible, c(1L, 0L))
  labels <- DBI::dbGetQuery(con, "SELECT * FROM labels ORDER BY label_order")
  expect_identical(labels$label, c("unused", roi$label, "donut"))
  expect_identical(labels$colour, rep("#336699", 3))
  r <- DBI::dbGetQuery(con, "SELECT * FROM rois ORDER BY roi_order")
  expect_identical(r$source_level, c(1L, 0L))
  expect_identical(r$source[1], "model_proposal")
  expect_identical(r$review_status[1], "unreviewed")
  expect_identical(r$locked[1], 1L)
  expect_identical(r$plane_z[1], 2L)
  pt <- jsonlite::fromJSON(r$geometry_json[1])
  expect_identical(pt$type, "Point")
  expect_equal(pt$coordinates, c(7.8125, 16))
  ring <- jsonlite::fromJSON(r$geometry_json[2], simplifyVector = FALSE)
  expect_length(ring$coordinates, 2L)
  expect_equal(nrow(DBI::dbReadTable(con, "previews")), 0L)
  content <- readBin(path, "raw", n = file.size(path))
  expect_length(grepRaw("secret-", content, fixed = TRUE), 0L)
})

test_that("session snapshots distinguish repeated paths, lazy and saved entries", {
  s <- at_session(rep(at_example_path("cube"), 3), labels = "tissue")
  p <- at_add_roi(at_current(s), "annotations", square_roi())
  s$projects[[1]] <- p
  s <- at_set_status(s, 1, "complete")
  s <- at_goto(at_set_status(s, 2, "flagged"), 2)
  p$meta$entry_id <- s$manifest$entry_id[2]
  f <- withr::local_tempfile(fileext = ".rds")
  at_save_project(p, f)
  s$manifest$project_path[2] <- f
  for (scope in c("all", "complete", "current", "flagged")) {
    path <- withr::local_tempfile(fileext = ".sqlite")
    at_export_mobile(s, path, scope)
    con <- mobile_db(path)
    idx <- switch(scope, all = 1:3, complete = 1L, 2L)
    m <- DBI::dbGetQuery(con, "SELECT * FROM images ORDER BY queue_position")
    expect_identical(m$entry_id, s$manifest$entry_id[idx])
    expect_identical(m$status, s$manifest$status[idx])
    expect_identical(m$queue_position, idx)
    r <- DBI::dbReadTable(con, "rois")
    expect_setequal(r$entry_id, s$manifest$entry_id[idx[idx != 3]])
    expect_length(unique(r$roi_id), 1L)
    expect_equal(nrow(DBI::dbReadTable(con, "layers")), length(idx))
  }
  expect_null(s$projects[[2]])
  expect_null(s$projects[[3]])
})

test_that("a failed export never replaces an existing file or leaves sidecars", {
  dir <- withr::local_tempdir()
  path <- file.path(dir, "snapshot.db")
  s <- at_session(rep(at_example_path("cube"), 2))
  err <- function(...) tryCatch(at_export_mobile(...), error = identity)
  expect_identical(err(s, path, scope = "complete")$code, "EMPTY_SCOPE")
  expect_false(file.exists(path))
  at_export_mobile(s, path)
  before <- tools::md5sum(path)
  expect_identical(err(s, path)$code, "ALREADY_EXISTS")
  s$projects[[2]] <- at_current(s)
  expect_identical(err(s, path, overwrite = TRUE)$code, "IDENTITY_MISMATCH")
  s$projects[2] <- list(NULL)
  s$projects[[2]] <- at_current(at_goto(s, 2))
  r <- at_roi_rect(0, 0, 2, 2, "a", review_status = "invalid")
  s$projects[[2]] <- at_add_roi(s$projects[[2]], "annotations", r)
  expect_identical(err(s, path, overwrite = TRUE)$code, "REVIEW_STATUS_INVALID")
  expect_identical(tools::md5sum(path), before)
  expect_identical(list.files(dir, all.files = TRUE, no.. = TRUE), basename(path))
  file.create(paste0(path, "-wal"))
  expect_identical(err(demo_project(), path, overwrite = TRUE)$code, "SQLITE_SIDECAR")
  expect_identical(tools::md5sum(path), before)
  unlink(paste0(path, "-wal"))
  at_export_mobile(demo_project(), path, overwrite = TRUE)
  expect_equal(nrow(DBI::dbReadTable(mobile_db(path), "rois")), 3L)
})

test_that("previews are opt-in PNG blobs in the same file", {
  skip_if_not_installed("magick")
  p <- at_project(at_example_image("cube"))
  path <- file.path(withr::local_tempdir(), "snapshot.sqlite")
  at_export_mobile(p, path, include_previews = TRUE)
  preview <- DBI::dbReadTable(mobile_db(path), "previews")
  bytes <- preview$png[[1]]
  expect_identical(bytes[1:8], as.raw(c(137, 80, 78, 71, 13, 10, 26, 10)))
  info <- magick::image_info(magick::image_read(bytes))
  expect_equal(c(info$width, info$height), at_dims(p$image))
  expect_equal(c(preview$width, preview$height), at_dims(p$image))
  expect_identical(list.files(dirname(path)), basename(path))
})

test_that("custom text cannot leak through attributes or R colour names", {
  path <- withr::local_tempfile(fileext = ".sqlite")
  p <- at_project(tiny_image(), at_layer("L", style = at_style(colour = "grey50")))
  p <- at_add_roi(p, "L", at_roi_point(2, 4, "A", source = "/secret-file",
    observation_note = "secret-note", review_status_note = "secret-status"))
  at_export_mobile(p, path)
  con <- mobile_db(path)
  expect_identical(DBI::dbReadTable(con, "rois")$source, "other")
  expect_identical(DBI::dbReadTable(con, "labels")$colour, "#7F7F7F")
  expect_length(grepRaw("secret-", readBin(path, "raw", file.size(path))), 0L)
})

test_that("registered observations require review before mobile export", {
  f <- withr::local_tempfile(fileext = ".sqlite")
  r <- list(id = "o", recording_id = "demo", frame_id = "f", slot = 1L,
            track_id = "track", transform_id = "tx", model_id = "m",
            visibility = "visible", roi = square_roi(), layer = "target")
  tx <- list(tx = list(recording_id = "demo", slot = 1L, frame_id = "f",
                       matrix = diag(3), revision = "r1", verified = TRUE))
  p <- at_import_proposals(at_project(tiny_image()), list(r), tx)
  err <- tryCatch(at_export_mobile(p, f), error = identity)
  expect_identical(err$code, "REVIEW_REQUIRED")
  expect_false(file.exists(f))
  p <- at_review_observation(p, "o", "correct", at_annotation_revision(p),
                             "rater", square_roi("corrected"))
  at_export_mobile(p, f)
  db <- mobile_db(f)
  expect_identical(DBI::dbReadTable(db, "rois")$review_status, "reviewed")
  expect_true("corrected" %in% DBI::dbReadTable(db, "labels")$label)
})

test_that("empty geometries and multipart lines have portable representations", {
  f <- withr::local_tempfile(fileext = ".sqlite")
  multi <- sf::st_multilinestring(list(rbind(c(1, 0), c(5, 2)),
                                       rbind(c(1, 9), c(5, 8))))
  p <- at_project(tiny_image(), at_layer("L"))
  p <- at_add_roi(p, "L", at_roi_from_sf(multi, "line"))
  empty <- new_annot_roi(.empty_polygon_sfc(), "empty", "empty", 0L)
  at_export_mobile(at_add_roi(p, "L", empty), f)
  r <- DBI::dbGetQuery(mobile_db(f), "SELECT * FROM rois ORDER BY roi_order")
  g <- jsonlite::fromJSON(r$geometry_json[1], simplifyVector = FALSE)
  expect_identical(g$type, "MultiLineString")
  expect_length(g$coordinates, 2L)
  expect_true(is.na(r$geometry_json[2]))
})

test_that("a missing project cannot turn recorded annotations into a blank entry", {
  s <- at_session(at_example_path("cube"))
  s$manifest$n_rois[1] <- 1L
  path <- withr::local_tempfile(fileext = ".sqlite")
  err <- tryCatch(at_export_mobile(s, path), error = identity)
  expect_identical(err$code, "MISSING_PROJECT")
  expect_false(file.exists(path))
})

test_that("a missing image is only required when its pixels are requested", {
  skip_if_not_installed("magick")
  p <- demo_project()
  path <- withr::local_tempfile(fileext = ".sqlite")
  at_export_mobile(p, path)
  before <- tools::md5sum(path)
  expect_error(at_export_mobile(p, path, include_previews = TRUE, overwrite = TRUE),
               class = "at_error")
  expect_identical(tools::md5sum(path), before)
})
