skip_if_not_installed("shiny")
skip_if_not_installed("DBI")
skip_if_not_installed("RSQLite")

.return_state <- function(dir) {
  s <- at_session(at_example_path("cube"), labels = c("a", "b"),
                  out_dir = dir, autosave = FALSE)
  p <- at_add_roi(at_current(s), "annotations", at_roi_rect(0, 0, 3, 3, "a", id = "r"))
  s$projects[[1]] <- p
  rv <- .app_state(s, store = .app_store(s))
  .state_init(rv, .app_load_project)
  shiny::isolate({
    .state_adopt(rv, p)
    rv$display_ready <- TRUE
    rv$save_callback <- .app_save_checkpoint
  })
  rv
}

.return_file <- function(path) {
  data.frame(name = "Contour.sqlite", size = file.size(path),
             type = "application/vnd.sqlite3", datapath = path)
}

.return_event <- function(rv, ...) {
  c(.state_stamp(rv), list(payload = list(...)))
}

test_that("only writable, independent Shiny downloads create return receipts", {
  for (mode in c("read_only", "controlled", "writable")) {
    dir <- withr::local_tempdir()
    rv <- .return_state(dir)
    if (mode != "writable") rv[[mode]] <- TRUE
    shiny::testServer(mod_export_server, args = list(id = "e", rv = rv), {
      session$setInputs(scope = "all")
      db <- DBI::dbConnect(RSQLite::SQLite(), output$mobile, flags = RSQLite::SQLITE_RO)
      keys <- DBI::dbReadTable(db, "metadata")$key
      DBI::dbDisconnect(db)
      expect_identical("transfer_id" %in% keys, mode == "writable")
      expect_identical(dir.exists(file.path(dir, "mobile-receipts")), mode == "writable")
    })
  }
})

test_that("review starts unchecked and separately confirms conflicts and removals", {
  changes <- data.frame(id = 1:4, action = c("edit", "delete", "edit", "delete"),
                        allowed = c(TRUE, TRUE, FALSE, TRUE),
                        conflict = c(TRUE, FALSE, TRUE, TRUE))
  expect_error(.app_mobile_choices(changes, NULL), "Select")
  expect_error(.app_mobile_choices(changes, c("2", "3")), "unavailable")
  expect_error(.app_mobile_choices(changes, c("2", "1.5")), "unavailable")
  choice <- .app_mobile_choices(changes, c("1", "2", "4"))
  expect_identical(choice$accept, c(1L, 2L, 4L))
  expect_identical(choice$resolve, c(1L, 4L))
  expect_identical(choice$delete, c(2L, 4L))
  expect_setequal(choice$confirm, c("resolve-1", "resolve-4", "delete-2", "delete-4"))
})

test_that("the return panel cannot write through a disabled or stale tab", {
  dir <- withr::local_tempdir()
  rv <- .return_state(dir)
  path <- withr::local_tempfile(fileext = ".sqlite")
  writeLines("not a database", path)
  shiny::testServer(mod_mobile_return_server, args = list(id = "m", rv = rv), {
    session$setInputs(upload = .return_file(path))
    expect_null(staged())
    expect_match(output$message, "failed")
    for (flag in c("read_only", "controlled")) {
      rv[[flag]] <- TRUE
      session$setInputs(upload = .return_file(path))
      expect_null(staged())
      expect_false(grepl("type=\"file\"", output$upload_ui$html))
      rv[[flag]] <- FALSE
    }
    store <- rv$store
    store$mobile_tabs <- shiny::reactiveVal(2L)
    expect_match(.app_mobile_block(rv), "other")
    store$mobile_tabs(1L)
    store$generation <- store$generation + 1
    expect_match(.app_mobile_block(rv), "reload")
    expect_false(file.exists(file.path(dir, "_session.rds")))
  })
})

test_that("mobile edits are compared, explicitly selected and committed once", {
  dir <- withr::local_tempdir()
  rv <- .return_state(dir)
  path <- withr::local_tempfile(fileext = ".sqlite")
  at_export_mobile(shiny::isolate(rv$session), path,
                   receipt_dir = file.path(dir, "mobile-receipts"))
  db <- DBI::dbConnect(RSQLite::SQLite(), path)
  DBI::dbExecute(db, "UPDATE rois SET label='b' WHERE roi_id='r'")
  DBI::dbDisconnect(db)
  shiny::testServer(mod_mobile_return_server, args = list(id = "m", rv = rv), {
    session$setInputs(upload = .return_file(path))
    expect_equal(nrow(staged()$changes), 1L)
    expect_match(output$review$html, "edit")
    expect_false(grepl("checked=", output$review$html))
    session$setInputs(inspect = "1")
    expect_match(output$detail$html, "Current")
    expect_s3_class(.app_mobile_plot(staged(), 1L), "ggplot")
    request <- function() .return_event(rv, token = token(), reviewer = "Reviewer")
    session$setInputs(check = request())
    expect_null(pending())
    expect_false(file.exists(file.path(dir, "_session.rds")))
    do.call(session$setInputs, stats::setNames(list("1", request()),
                                             c(paste0("accept_", token()), "check")))
    expect_false(is.null(pending()))
    session$setInputs(commit = .return_event(rv, token = "stale"))
    expect_false(file.exists(file.path(dir, "_session.rds")))
    rv$history <- list(old = list())
    rv$undo <- rv$redo <- list(list())
    apply <- .return_event(rv, token = pending()$token)
    session$setInputs(commit = apply)
    expect_null(staged())
    expect_null(pending())
    expect_equal(at_rois(rv$project)$label, "b")
    expect_identical(rv$session, rv$store$session)
    expect_identical(rv$session_generation, rv$store$generation)
    expect_length(rv$history, 0L)
    expect_length(rv$undo, 0L)
    expect_length(rv$redo, 0L)
    expect_equal(at_rois(at_current(at_load_session(file.path(dir, "_session.rds"))))$label, "b")
    generation <- rv$session_generation
    session$setInputs(commit = apply)
    expect_identical(rv$session_generation, generation)
  })
})

test_that("a mobile removal requires a second decision and survives a failed save", {
  dir <- withr::local_tempdir()
  rv <- .return_state(dir)
  path <- withr::local_tempfile(fileext = ".sqlite")
  at_export_mobile(shiny::isolate(rv$session), path,
                   receipt_dir = file.path(dir, "mobile-receipts"))
  db <- DBI::dbConnect(RSQLite::SQLite(), path)
  DBI::dbExecute(db, "DELETE FROM rois")
  DBI::dbDisconnect(db)
  shiny::testServer(mod_mobile_return_server, args = list(id = "m", rv = rv), {
    s <- rv$session
    request <- function() {
      session$setInputs(upload = .return_file(path))
      ev <- .return_event(rv, token = token(), reviewer = "Reviewer")
      do.call(session$setInputs, stats::setNames(list("1", ev),
                                               c(paste0("accept_", token()), "check")))
    }
    request()
    expect_identical(pending()$confirm, "delete-1")
    apply <- .return_event(rv, token = pending()$token)
    session$setInputs(commit = apply)
    expect_false(is.null(pending()))
    expect_identical(rv$session, s)
    rv$save_callback <- function(...) .at_fail("simulated failure", class = "io")
    do.call(session$setInputs, stats::setNames(list("delete-1", apply),
      c(paste0("confirm_", pending()$token), "commit")))
    expect_match(output$message, "Commit failed")
    expect_identical(rv$session, s)
    expect_identical(rv$store$session, s)
    expect_false(file.exists(file.path(dir, "_session.rds")))
    rv$save_callback <- .app_save_checkpoint
    request()
    store <- rv$store
    store$mobile_tabs <- shiny::reactiveVal(2L)
    session$setInputs(commit = .return_event(rv, token = pending()$token))
    expect_false(file.exists(file.path(dir, "_session.rds")))
  })
})

test_that("a return for other entries invalidates old gestures on the displayed image", {
  rv <- .return_state(withr::local_tempdir())
  shiny::isolate({
    old <- .state_stamp(rv)
    .app_mobile_adopt(rv, rv$session)
    expect_false(.state_matches(rv, old))
    expect_false(rv$display_ready)
  })
})

test_that("the mobile viewer escapes labels and shows protected changes without selectors", {
  rv <- .return_state(withr::local_tempdir())
  shiny::testServer(mod_mobile_return_server, args = list(id = "m", rv = rv), {
    rows <- data.frame(id = 1L, entry_id = rv$entry_id, layer = "<script>unsafe</script>",
                       label = "<b>new</b>", roi_id = NA_character_, action = "label",
                       allowed = FALSE, conflict = TRUE, before = "-", current = "-",
                       incoming = "<b>new</b>", reason = "Protected")
    origin(c(.state_stamp(rv), list(generation = rv$session_generation)))
    staged(list(changes = rows, base = list(), current = list(), mobile = list()))
    session$setInputs(inspect = "1")
    html <- paste(output$review$html, output$detail$html)
    expect_match(html, "Protected")
    expect_match(html, "&lt;b&gt;new")
    expect_false(grepl("<script>unsafe|<b>new|Review selection", html))
  })
})
