skip_if_not_installed("shiny")
skip_if_not_installed("DBI")
skip_if_not_installed("RSQLite")

test_that("mobile download uses the live project and scope without saving", {
  sess <- at_session(rep(at_example_path("cube"), 2), labels = "test",
                     autosave = FALSE)
  sess$projects[[1]] <- at_current(sess)
  sess <- at_set_status(sess, 1, "flagged")
  live <- at_add_roi(at_current(at_goto(sess, 2)), "annotations",
                     at_roi_rect(0, 0, 4, 4, label = "test"))
  rv <- shiny::reactiveValues(session = sess, cursor = 2L, project = live)
  .state_init(rv)
  shiny::testServer(mod_export_server, args = list(id = "e", rv = rv), {
    rv$saved <- "unsaved"
    session$setInputs(scope = "current")
    expect_match(output$mobile_action$html, "Download SQLite")
    path <- output$mobile
    expect_match(path, "\\.sqlite$")
    db <- DBI::dbConnect(RSQLite::SQLite(), path, flags = RSQLite::SQLITE_RO)
    expect_identical(DBI::dbReadTable(db, "images")$entry_id, rv$entry_id)
    expect_setequal(DBI::dbReadTable(db, "rois")$roi_id,
                    at_rois(rv$project)$roi_id)
    DBI::dbDisconnect(db)

    session$setInputs(scope = "flagged")
    db <- DBI::dbConnect(RSQLite::SQLite(), output$mobile,
                         flags = RSQLite::SQLITE_RO)
    expect_identical(DBI::dbReadTable(db, "images")$entry_id,
                     sess$manifest$entry_id[1])
    DBI::dbDisconnect(db)
    expect_identical(rv$session, sess)
    expect_identical(rv$saved, "unsaved")
    expect_false(dir.exists(file.path(sess$out_dir, "export")))

    session$setInputs(scope = "complete")
    expect_match(output$mobile_action$html, "No images")
    expect_false(grepl("Download SQLite", output$mobile_action$html))
  })
})

test_that("mobile previews require an explicit selection", {
  skip_if_not_installed("magick")
  sess <- at_session(at_example_path("cube"))
  rv <- shiny::reactiveValues(session = sess, cursor = 1L,
                              project = at_current(sess))
  .state_init(rv)
  shiny::testServer(mod_export_server, args = list(id = "e", rv = rv), {
    session$setInputs(scope = "current")
    count_previews <- function(path) {
      db <- DBI::dbConnect(RSQLite::SQLite(), path, flags = RSQLite::SQLITE_RO)
      on.exit(DBI::dbDisconnect(db))
      nrow(DBI::dbReadTable(db, "previews"))
    }
    expect_identical(count_previews(output$mobile), 0L)
    session$setInputs(mobile_previews = TRUE)
    expect_identical(count_previews(output$mobile), 1L)
  })
})

test_that("a mobile snapshot keeps another tab's completion and edits together", {
  sess <- at_session(at_example_path("cube"), labels = "test", autosave = FALSE)
  sess$projects[[1]] <- at_current(sess)
  rv <- shiny::reactiveValues(session = sess, cursor = 1L, store = .app_store(sess),
                              project = sess$projects[[1]])
  .state_init(rv)
  shiny::testServer(mod_export_server, args = list(id = "e", rv = rv), {
    newest <- at_add_roi(rv$project, "annotations", square_roi())
    .app_store_put(rv, 1L, newest)
    .app_store_status(rv, 1L, "complete")
    session$setInputs(scope = "complete")
    db <- DBI::dbConnect(RSQLite::SQLite(), output$mobile,
                         flags = RSQLite::SQLITE_RO)
    expect_identical(DBI::dbReadTable(db, "images")$status, "complete")
    expect_identical(DBI::dbReadTable(db, "rois")$roi_id, at_rois(newest)$roi_id)
    DBI::dbDisconnect(db)
    expect_equal(nrow(at_rois(rv$project)), 0L)
  })
})
