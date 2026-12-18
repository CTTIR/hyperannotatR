test_that("a missing stored cube never triggers reconstruction", {
  state <- new.env()
  state$reads <- 0L
  state$available <- FALSE
  local_mocked_bindings(
    .cuvis_status = function() list(available = TRUE),
    .cuvis_fn = function(name) switch(name,
      cuvis_init = function() NULL,
      cuvis_session = function(path) list(count = 1L),
      cuvis_get_measurement = function(session, measurement) list(),
      cuvis_channels = function(m) {
        data.frame(key = if (state$available) "cube" else "view", type = "image")
      },
      cuvis_get_cube = function(m) {
        state$reads <- state$reads + 1L
        cli::cli_abort("buffer absent", class = "test_missing_buffer")
      },
      cli::cli_abort("Unexpected SDK call", class = "test_unexpected_call")
    )
  )
  err <- tryCatch(.cuvis_read("sensor.cu3s"), error = identity)
  expect_s3_class(err, "at_io_error")
  expect_identical(err$code, "IMAGE_UNAVAILABLE")
  expect_match(conditionMessage(err), "physical slot")
  expect_identical(state$reads, 0L)
  state$available <- TRUE
  err <- tryCatch(.cuvis_read("sensor.cu3s"), error = identity)
  expect_identical(err$code, "IMAGE_UNAVAILABLE")
  expect_match(conditionMessage(err), "buffer absent")
  expect_identical(state$reads, 1L)
})

test_that("raw reconstruction uses physical slots and keeps before and after flags", {
  mock <- function(source, slot, rows, cols, bands, mode) {
    if (slot == 2L) return(list(status = "missing", slot = slot))
    if (mode == "stored") return(list(status = "unavailable"))
    list(status = "ok", values = array(7:8, c(1L, 2L, 1L)),
         before = list(measurement_flags = 80L),
         after = list(processing_mode = if (slot == 3L) 2L else 0L),
         frame_flags = 8L, quality = matrix(c(0L, 1L), 1L),
         provenance = list(mode = mode, effective_references_verified = FALSE))
  }
  local_mocked_bindings(.cuvis_fn = function(name) mock)
  get <- function(...) at_read_slot(list(), 1L, 1, 1:2, 1, ...)
  expect_identical(get()$status, "unavailable")
  for (bad in list("r", "reflectance", NA_character_, c("raw", "stored"), NULL)) {
    expect_error(get(mode = bad), "stored")
  }
  expect_error(get(mode = "raw", quality_layout = list()), "layout")
  tile <- get(mode = "raw")
  expect_identical(tile$before$measurement_flags, 80L)
  expect_identical(tile$frame_flags, 8L)
  expect_identical(tile$provenance$mode, "raw")
  expect_identical(tile$quality, matrix(c(0L, 1L), 1L))
  expect_identical(attr(tile$values, "storage_unit"), "counts")
  expect_identical(at_read_slot(list(), 2L, 1, 1:2, 1, mode = "raw")$status, "missing")
  expect_error(at_read_slot(list(), 3L, 1, 1:2, 1, mode = "raw"), "raw")
  cal <- list(verified = TRUE, value_unit = "reflectance", scale = 1, evidence = "test")
  expect_error(at_physical_tile(tile, calibration = cal, policy = "exploratory"),
               "disagree")
})
