skip_if_not_installed("DBI")
skip_if_not_installed("RSQLite")

.mobile_test_edit <- function(path, sql, params = NULL) {
  con <- DBI::dbConnect(RSQLite::SQLite(), path)
  on.exit(DBI::dbDisconnect(con))
  DBI::dbExecute(con, "PRAGMA foreign_keys=OFF")
  invisible(DBI::dbExecute(con, sql, params = params))
}

.mobile_test_code <- function(path) tryCatch(at_read_mobile(path), error = identity)$code

test_that("a mobile snapshot is read without altering its source", {
  path <- file.path(withr::local_tempdir(), "M\u00fcller #1.sqlite")
  p <- at_project(small_image(), list(at_layer("empty"), at_layer("L")))
  line <- rbind(c(1, 0), c(5, 2))
  ring <- rbind(c(0, 0), c(1, 0), c(0, 1), c(0, 0))
  shapes <- list(sf::st_point(c(3.125, 4)), sf::st_multipoint(line),
                 sf::st_linestring(line), sf::st_multilinestring(list(line, line + 8)),
                 donut_roi()$geometry[[1]], sf::st_multipolygon(list(list(ring), list(ring + 3))))
  for (i in seq_along(shapes)) {
    r <- at_roi_from_sf(shapes[[i]], paste0("L", i), id = paste0("r", i),
                        level = if (i == 1) 1L else 0L)
    p <- at_add_roi(p, "L", r)
  }
  empty <- new_annot_roi(.empty_polygon_sfc(), "empty", "empty", 0L)
  at_export_mobile(at_add_roi(p, "L", empty), path)
  before <- tools::md5sum(path)
  x <- at_read_mobile(path)
  expect_s3_class(x, "annot_mobile")
  expect_identical(x$metadata[["contract"]], "annotatr-mobile-v1")
  expect_null(x$transfer_id)
  expect_identical(x$images$entry_id, "entry-0001")
  expect_identical(x$images$status, NA_character_)
  expect_identical(x$layers$layer, c("empty", "L"))
  expect_identical(x$labels$label, c(paste0("L", 1:6), "empty"))
  expect_identical(x$rois$source_level, c(1L, rep(0L, 6L)))
  expect_identical(as.numeric(x$rois$geometry[[1]]), c(6.25, 8))
  expect_identical(x$rois$geometry[2:6], shapes[2:6])
  expect_null(x$rois$geometry[[7]])
  expect_true(is.na(x$rois$geometry_json[7]))
  expect_named(x$previews, c("entry_id", "width", "height", "digest"))
  expect_identical(nrow(x$previews), 0L)
  expect_identical(tools::md5sum(path), before)
  expect_identical(list.files(dirname(path)), basename(path))
})

test_that("scope, ordinal order, empty tables and mobile-only metadata are preserved", {
  path <- withr::local_tempfile(fileext = ".sqlite")
  s <- at_session(rep(at_example_path("cube"), 3), labels = c("b", "a"))
  s <- at_set_status(at_set_status(s, 1L, "flagged"), 3L, "flagged")
  at_export_mobile(s, path, scope = "flagged")
  .mobile_test_edit(path, "UPDATE images SET queue_position=4 WHERE queue_position=1")
  .mobile_test_edit(path, "INSERT INTO metadata VALUES('producer','etabli-contour')")
  .mobile_test_edit(path, "UPDATE metadata SET value='mobile' WHERE key='annotatR_version'")
  key <- "0123456789abcdef0123456789abcdef"
  .mobile_test_edit(path, "INSERT INTO metadata VALUES('transfer_id',?)", list(key))
  x <- at_read_mobile(path)
  expect_identical(x$transfer_id, key)
  expect_identical(x$metadata[["producer"]], "etabli-contour")
  expect_identical(x$images$entry_id, s$manifest$entry_id[c(3, 1)])
  expect_identical(x$layers$entry_id, x$images$entry_id)
  expect_identical(x$labels$label, rep(c("b", "a"), 2))
  expect_identical(x$rois$geometry, list())
  expect_identical(nrow(x$rois), 0L)
})

test_that("preview pixels are validated, hashed and discarded", {
  skip_if_not_installed("magick")
  path <- withr::local_tempfile(fileext = ".sqlite")
  at_export_mobile(at_project(at_example_image("cube")), path, include_previews = TRUE)
  x <- at_read_mobile(path)
  con <- DBI::dbConnect(RSQLite::SQLite(), path, flags = RSQLite::SQLITE_RO)
  bytes <- DBI::dbGetQuery(con, "SELECT png FROM previews")$png[[1]]
  DBI::dbDisconnect(con)
  expect_named(x$previews, c("entry_id", "width", "height", "digest"))
  expect_identical(x$previews$digest, .sha256_bytes(bytes))
  .mobile_test_edit(path, "UPDATE previews SET width=width+1")
  expect_identical(.mobile_test_code(path), "MOBILE_PREVIEW")
  .mobile_test_edit(path, "UPDATE previews SET width=width-1,png=substr(png,1,80)")
  expect_identical(.mobile_test_code(path), "MOBILE_PREVIEW")
})

test_that("untrusted schema, sidecars and corrupt files do not become snapshots", {
  path <- withr::local_tempfile(fileext = ".sqlite")
  writeBin(charToRaw("unrecognised"), path)
  expect_identical(.mobile_test_code(path), "MOBILE_SCHEMA")
  at_export_mobile(demo_project(), path, overwrite = TRUE)
  for (suffix in c("-journal", "-wal", "-shm")) {
    side <- paste0(path, suffix)
    file.create(side)
    expect_identical(.mobile_test_code(path), "SQLITE_SIDECAR")
    unlink(side)
  }
  for (sql in c("CREATE VIEW surprise AS SELECT * FROM rois",
                "CREATE TRIGGER t AFTER INSERT ON layers BEGIN DELETE FROM rois; END",
                "CREATE TABLE extra(id TEXT)", "ALTER TABLE labels ADD COLUMN x TEXT",
                "CREATE INDEX unexpected_expression ON layers(length(layer))",
                "PRAGMA user_version=9")) {
    copy <- withr::local_tempfile(fileext = ".sqlite")
    file.copy(path, copy)
    .mobile_test_edit(copy, sql)
    expect_identical(.mobile_test_code(copy), "MOBILE_SCHEMA", info = sql)
  }
  .mobile_test_edit(path, "DROP TABLE previews")
  .mobile_test_edit(path, paste(
    "CREATE TABLE previews(entry_id TEXT NOT NULL, width INTEGER NOT NULL,",
    "height INTEGER NOT NULL, png BLOB NOT NULL)"
  ))
  expect_identical(.mobile_test_code(path), "MOBILE_SCHEMA")
})

test_that("malformed text, limits, foreign keys and invalid statuses fail closed", {
  original <- withr::local_tempfile(fileext = ".sqlite")
  at_export_mobile(demo_project(), original)
  for (sql in c(
    "INSERT INTO metadata VALUES('transfer_id','../../elsewhere')",
    "INSERT INTO metadata VALUES('export_scope','later')",
    "INSERT INTO metadata VALUES('extra','text'||char(0)||zeroblob(5000))",
    "UPDATE metadata SET value='up' WHERE key='y_axis'",
    "UPDATE images SET width=0", "UPDATE images SET n_bands=-1",
    "UPDATE images SET status='done'", "UPDATE rois SET review_status='done'",
    "UPDATE rois SET roi_id=char(65279)||roi_id", "UPDATE rois SET source=cast(x'ff' AS TEXT)",
    "UPDATE rois SET plane_c=-1", "UPDATE rois SET geometry_fidelity='guess'",
    "UPDATE layers SET visible=2", "UPDATE layers SET layer_order=1",
    "UPDATE labels SET colour='#xxffff'", "UPDATE rois SET label='missing'",
    "UPDATE rois SET roi_order=1", "DELETE FROM images",
    "UPDATE rois SET geometry_json=cast(zeroblob(2097153) AS TEXT)"
  )) {
    path <- withr::local_tempfile(fileext = ".sqlite")
    file.copy(original, path)
    .mobile_test_edit(path, sql)
    expect_true(.mobile_test_code(path) %in% c("MOBILE_DATA", "MOBILE_LIMIT"), info = sql)
  }
})

test_that("geometry parsing accepts only bounded valid numeric GeoJSON", {
  path <- withr::local_tempfile(fileext = ".sqlite")
  at_export_mobile(demo_project(), path)
  for (geom in c(
    "file:///missing.json", "{}", "[[[[[[[]]]]]]]",
    '{"type":"Point","coordinates":["1",0]}',
    '{"type":"Point","coordinates":[true,0]}',
    '{"type":"Point","coordinates":[1e999,0]}',
    '{"type":"LineString","coordinates":[[1,2],[3,4,0]]}',
    '{"type":"Polygon","coordinates":[[[0,0],[1,1],[1,0],[0,1],[0,0]]]}',
    '{"type":"Polygon","coordinates":[[[0,0],[1,1],[1,0],[0,1]]]}'
  )) {
    .mobile_test_edit(path, "UPDATE rois SET geometry_json=?", list(geom))
    expect_identical(.mobile_test_code(path), "MOBILE_GEOMETRY", info = geom)
  }
})
