skip_if_not_installed("DBI")
skip_if_not_installed("RSQLite")

return_fixture <- function(dir, status = "staged", locked = FALSE) {
  img <- small_image()
  img$level_dims[[2]] <- c(40L, 25L)
  p <- at_project(img, at_layer("L", labels = c("A", "B")), entry_id = "unique")
  r <- at_roi_point(2.5, 4, "A", level = 1L, id = "a", source = "private",
                    note = "keep", author = "original", plane = list(z = 2L),
                    review_status = status, locked = locked)
  p <- at_add_roi(p, "L", r)
  at_export_mobile(p, file.path(dir, "copy.sqlite"), receipt_dir = dir)
  p
}

change_return <- function(dir, ...) {
  db <- DBI::dbConnect(RSQLite::SQLite(), file.path(dir, "copy.sqlite"))
  on.exit(DBI::dbDisconnect(db))
  for (sql in list(...)) DBI::dbExecute(db, sql)
  invisible(NULL)
}

compare_return <- function(p, dir) {
  at_stage_mobile(p, file.path(dir, "copy.sqlite"), receipt_dir = dir)
}

test_that("a private receipt connects a typed return and preserves the native ROI", {
  d <- withr::local_tempdir()
  p <- return_fixture(d)
  expect_equal(nrow(compare_return(p, d)$changes), 0L)
  change_return(d, "UPDATE rois SET review_status='rejected', roi_order=2")
  st <- compare_return(p, d)
  expect_identical(st$changes$action, "review")
  expect_false(st$changes$conflict)
  expect_error(at_commit_mobile(p, st, reviewer = "expert"), class = "at_validation_error")
  q <- at_commit_mobile(p, st, 1, reviewer = "expert")
  r <- q$layers$L$rois[[1]]
  expect_identical(r$geometry, p$layers$L$rois[[1]]$geometry)
  expect_identical(r$level, 1L)
  expect_identical(r$source, "private")
  expect_identical(r$author, "original")
  expect_identical(r$attributes$plane, list(z = 2L))
  expect_identical(r$attributes$note, "keep")
  expect_identical(r$attributes$review_status, "rejected")
  expect_identical(r$attributes$reviewed_by, "expert")
  again <- compare_return(q, d)
  expect_equal(nrow(again$changes), 0L)
  expect_identical(again$receipt$reviewer, "expert")
  expect_identical(at_commit_mobile(q, again, reviewer = "expert"), q)
  change_return(d, "UPDATE rois SET review_status='reviewed'")
  expect_error(compare_return(q, d), class = "at_conflict_error")
})

test_that("a correction needs a decision, carries the old version and resets review", {
  d <- withr::local_tempdir()
  p <- return_fixture(d, "reviewed")
  change_return(d, "UPDATE rois SET source_level=0,
    geometry_json='{\"type\":\"Point\",\"coordinates\":[9,5]}'")
  st <- compare_return(p, d)
  expect_true(st$changes$conflict)
  expect_error(at_commit_mobile(p, st, 1, "X"), class = "at_conflict_error")
  q <- at_commit_mobile(p, st, 1, "X", resolve = 1)
  r <- q$layers$L$rois[[1]]
  expect_equal(as.numeric(r$geometry[[1]]), c(9, 5))
  expect_identical(r$level, 0L)
  expect_identical(r$attributes$review_status, "unreviewed")
  expect_identical(q$meta$mobile_returns[[1]]$previous[[1]]$layers, p$layers)
  p$layers$L$rois[[1]]$attributes$note <- "more recent"
  expect_error(at_commit_mobile(p, st, 1, "X", resolve = 1), class = "at_conflict_error")
})

test_that("deleting requires a distinct explicit confirmation and honours locks", {
  d <- withr::local_tempdir()
  p <- return_fixture(d)
  change_return(d, "DELETE FROM rois")
  st <- compare_return(p, d)
  expect_error(at_commit_mobile(p, st, 1, "X"), class = "at_conflict_error")
  expect_length(at_commit_mobile(p, st, 1, "X", delete = 1)$layers$L$rois, 0L)
  p$layers$L$style$locked <- TRUE
  st <- compare_return(p, d)
  expect_false(st$changes$allowed)
  expect_error(at_commit_mobile(p, st, 1, "X", resolve = 1, delete = 1),
               class = "at_conflict_error")
})

test_that("metadata, image association, source and stage decisions are checked", {
  d <- withr::local_tempdir()
  p <- return_fixture(d)
  change_return(d, "UPDATE rois SET label='B'")
  st <- compare_return(p, d)
  st$changes$action <- "delete"
  expect_error(at_commit_mobile(p, st, 1, "X"), class = "at_conflict_error")
  other <- p
  other$image$source <- "another.image"
  expect_error(compare_return(other, d), class = "at_conflict_error")
  change_return(d, "UPDATE images SET width=width+1")
  expect_error(compare_return(p, d), class = "at_conflict_error")
  change_return(d, "DELETE FROM metadata WHERE key='transfer_id'")
  expect_error(compare_return(p, d), class = "at_conflict_error")
})

test_that("independent local changes survive and concurrent corrections conflict", {
  d <- withr::local_tempdir()
  p <- return_fixture(d)
  p$layers$L$rois[[1]]$attributes$note <- "local"
  expect_equal(nrow(compare_return(p, d)$changes), 0L)
  change_return(d, "UPDATE rois SET label='B'")
  st <- compare_return(p, d)
  expect_true(st$changes$conflict)
  q <- at_commit_mobile(p, st, 1, "X", resolve = 1)
  expect_identical(q$layers$L$rois[[1]]$attributes$note, "local")
  p$layers$L$rois <- list()
  expect_false(compare_return(p, d)$changes$allowed)
})

test_that("scoped checkpoints survive failed saves and detect stale disk state", {
  d <- withr::local_tempdir()
  s <- at_session(rep(at_example_path("cube"), 2), out_dir = d, labels = "A")
  s <- .save_checkpoint(s, 1)
  path <- file.path(d, "copy.sqlite")
  at_export_mobile(s, path, scope = "current", receipt_dir = file.path(d, "mobile-receipts"))
  change_return(d, "UPDATE images SET status='complete'")
  st <- at_stage_mobile(s, path)
  expect_identical(st$changes$action, "status")
  fail <- function(candidate, cursor) .at_fail("disk full", class = "io")
  expect_error(at_commit_mobile(s, st, 1, "X", save = TRUE, .save = fail), "disk full")
  q <- at_commit_mobile(s, st, 1, "X", save = TRUE)
  expect_identical(q$manifest$status, c("complete", s$manifest$status[2]))
  expect_identical(at_load_session(file.path(d, "_session.rds"))$meta$mobile_returns,
                   q$meta$mobile_returns)
  expect_error(at_commit_mobile(s, st, 1, "X", save = TRUE), class = "at_conflict_error")
})

test_that("a mobile layer, class and ROI require separate choices", {
  d <- withr::local_tempdir()
  p <- return_fixture(d)
  change_return(d,
    "INSERT INTO layers VALUES ('unique','new',2,2,1,0,'solid',0.2,2)",
    "INSERT INTO labels VALUES ('unique','new','C',1,'#abc123')",
    "INSERT INTO rois VALUES ('unique','b','new','C',1,'manual','unreviewed',
      0,NULL,0,0,0,'approximated','{\"type\":\"Point\",\"coordinates\":[9,5]}')")
  st <- compare_return(p, d)
  expect_identical(st$mobile$metadata[["export_scope"]], "all")
  expect_identical(st$changes$action, c("layer", "label", "add"))
  expect_error(at_commit_mobile(p, st, 3, "X"), class = "at_conflict_error")
  expect_error(at_commit_mobile(p, st, c(1, 3), "X"), class = "at_conflict_error")
  q <- at_commit_mobile(p, st, 1:3, "X")
  expect_identical(q$layers$new$labels, "C")
  expect_identical(q$layers$new$rois[[1]]$id, "b")
  expect_identical(.geometry_fidelity(q$layers$new$rois[[1]]), "approximated")
  expect_identical(q$layers$L, p$layers$L)
  path <- file.path(d, "roundtrip.sqlite")
  at_export_mobile(q, path)
  expect_identical(at_read_mobile(path)$labels$colour[3], "#ABC123")
})

test_that("stale decisions never apply to a new shape or rejected region", {
  d <- withr::local_tempdir()
  p <- return_fixture(d)
  change_return(d, "UPDATE rois SET review_status='reviewed'")
  p$layers$L$rois[[1]]$geometry <- sf::st_sfc(sf::st_point(c(11, 12)))
  expect_false(compare_return(p, d)$changes$allowed)
  p$layers$L$rois[[1]]$attributes$review_status <- "rejected"
  change_return(d, "DELETE FROM rois")
  expect_false(compare_return(p, d)$changes$allowed)
})

test_that("source stamps and attachment previews are checked even on a partial return", {
  skip_if_not_installed("magick")
  d <- withr::local_tempdir()
  s <- at_session(rep(at_example_path("cube"), 2), out_dir = d)
  s <- at_goto(s, 2)
  f <- file.path(d, "copy.sqlite")
  at_export_mobile(s, f, scope = "current", include_previews = TRUE,
                   receipt_dir = file.path(d, "mobile-receipts"))
  expect_equal(nrow(at_stage_mobile(s, f)$changes), 0L)
  change_return(d, "DELETE FROM previews")
  expect_error(at_stage_mobile(s, f), class = "at_conflict_error")
  at_export_mobile(s, f, overwrite = TRUE, receipt_dir = file.path(d, "mobile-receipts"))
  other <- s
  other$manifest$entry_id <- rev(other$manifest$entry_id)
  expect_error(at_stage_mobile(other, f), class = "at_conflict_error")
  change_return(d,
    "DELETE FROM labels WHERE entry_id IN (SELECT entry_id FROM images WHERE queue_position=2)",
    "DELETE FROM layers WHERE entry_id IN (SELECT entry_id FROM images WHERE queue_position=2)",
    "DELETE FROM images WHERE queue_position = 2")
  expect_error(at_stage_mobile(s, f), class = "at_conflict_error")
})

test_that("layer reordering can be skipped without renumbering native annotations", {
  d <- withr::local_tempdir()
  p <- at_project(small_image(), at_layer("L", "A"), entry_id = "unique")
  for (id in c("a", "b")) p <- at_add_roi(p, "L", at_roi_point(2, 4, "A", id = id))
  at_export_mobile(p, file.path(d, "copy.sqlite"), receipt_dir = d)
  change_return(d, "UPDATE rois SET roi_order=3-roi_order", "UPDATE layers SET visible=0")
  st <- compare_return(p, d)
  expect_identical(st$changes$action, c("style", "order"))
  q <- at_commit_mobile(p, st, 1, "X")
  expect_identical(q$layers$L$rois, p$layers$L$rois)
  expect_false(q$layers$L$style$visible)
  expect_identical(q$meta$mobile_returns[[1]]$decisions$accepted, c(TRUE, FALSE))
  q <- at_commit_mobile(p, st, 2, "X")
  expect_identical(q$layers$L$rois, rev(p$layers$L$rois))
})

test_that("a writer that cannot persist the checkpoint never confirms a return", {
  d <- withr::local_tempdir()
  s <- at_session(at_example_path("cube"), out_dir = d)
  f <- file.path(d, "copy.sqlite")
  at_export_mobile(s, f, receipt_dir = file.path(d, "mobile-receipts"))
  change_return(d, "UPDATE images SET status='complete'")
  st <- at_stage_mobile(s, f)
  expect_error(at_commit_mobile(s, st, 1, "X", save = TRUE, .save = function(...) NULL),
               class = "at_io_error")
  lock <- file.path(d, "._session.rds.lock")
  dir.create(lock)
  expect_error(at_commit_mobile(s, st, 1, "X", save = TRUE), class = "at_conflict_error")
  expect_true(dir.exists(lock))
  expect_false(file.exists(file.path(d, "_session.rds")))
})

test_that("a returned approval is bound to the current level-zero shape", {
  d <- withr::local_tempdir()
  p <- return_fixture(d)
  change_return(d, "UPDATE rois SET review_status='reviewed'")
  st <- compare_return(p, d)
  q <- at_commit_mobile(p, st, 1, "X")
  expect_identical(q$layers$L$rois[[1]]$attributes$review_status, "reviewed")
  change_return(d, "UPDATE rois SET geometry_json='{\"type\":\"Point\",\"coordinates\":[200,4]}'")
  expect_false(compare_return(p, d)$changes$allowed)
})

test_that("a linked empty project has a stable comparison and an ambiguous one is refused", {
  d <- withr::local_tempdir()
  path <- file.path(d, "copy.sqlite")
  p <- at_project(small_image())
  expect_error(at_export_mobile(p, path, receipt_dir = d), class = "at_conflict_error")
  expect_false(file.exists(path))
  p$meta$entry_id <- "sample"
  at_export_mobile(p, path, receipt_dir = d)
  expect_equal(nrow(compare_return(p, d)$changes), 0L)
})

test_that("real failures between project write and manifest publish leave a retryable session", {
  d <- withr::local_tempdir()
  s <- at_session(at_example_path("cube"), out_dir = d, labels = "A")
  s$projects[[1]] <- at_current(s)
  s <- .save_checkpoint(s, 1)
  path <- file.path(d, "copy.sqlite")
  at_export_mobile(s, path, receipt_dir = file.path(d, "mobile-receipts"))
  change_return(d, "UPDATE images SET status='complete'")
  st <- at_stage_mobile(s, path)
  files <- list.files(d, recursive = TRUE)
  writer <- function(object, path, overwrite) {
    if (basename(path) == "_session.rds") .at_fail("simulated failure", class = "io")
    .atomic_save_rds(object, path, overwrite)
  }
  fail <- function(candidate, cursor) .save_checkpoint(candidate, cursor, write = writer)
  expect_error(at_commit_mobile(s, st, 1, "X", save = TRUE, .save = fail), "simulated")
  expect_identical(list.files(d, recursive = TRUE), files)
  expect_identical(.mobile_disk(s), st$disk)
  q <- at_commit_mobile(s, st, 1, "X", save = TRUE)
  expect_identical(q$manifest$status, "complete")
  expect_true(file.exists(s$manifest$project_path))
})

test_that("a reviewed registered observation is protected on return", {
  d <- withr::local_tempdir()
  p <- at_project(small_image(), at_layer("L"), entry_id = "unique")
  obs <- list(id = "obs", recording_id = "demo", frame_id = "frame", slot = 1L,
              track_id = "track", transform_id = "tx", model_id = "model",
              visibility = "visible", layer = "L",
              roi = at_roi_rect(2, 2, 4, 4, "A", id = "registered"))
  tx <- list(tx = list(recording_id = "demo", slot = 1L, frame_id = "frame",
                       matrix = diag(3), revision = "r1", verified = TRUE))
  p <- at_import_proposals(p, list(obs), tx)
  p <- at_review_observation(p, "obs", "accept", at_annotation_revision(p), "expert")
  at_export_mobile(p, file.path(d, "copy.sqlite"), receipt_dir = d)
  change_return(d, "DELETE FROM rois")
  st <- compare_return(p, d)
  expect_false(st$changes$allowed)
  expect_error(at_commit_mobile(p, st, 1, "X", resolve = 1, delete = 1),
               class = "at_conflict_error")
})
