#' Read a bounded stored Cubert slot or explicitly scale a native tile
#'
#' Reuse an open cuvis.r session for multiple calls. Reads refer to physical
#' slots including gaps. This route never selects a compressed replacement
#' or reprocesses a measurement. It preserves frame flags and quality planes.
#' The legacy image backend still materialises a single measurement.
#'
#' @param source An open cuvis.r session or a path.
#' @param slot One-based physical slot.
#' @param rows,cols,bands One-based selectors. Supply all three for slot
#'   reads. For an annotation image bands defaults to all bands.
#' @param image An annotation image or a result from at_read_slot.
#' @param xrange,yrange Inclusive ranges for an annotation image.
#' @param calibration List with positive scale multiplier, optional offset,
#'   value_unit (reflectance or radiance), verified flag and evidence string.
#' @return A stored slot record including status and quality, or a calibrated
#'   array with units, flags, calibration digest and source quality attributes.
#' @export
at_read_slot <- function(source, slot, rows, cols, bands) {
  slot <- .check_count(slot, min = 1L)
  for (x in list(rows, cols, bands)) {
    if (!is.numeric(x) || !length(x) || any(!is.finite(x) | x <= 0 |
        x != floor(x) | x > .Machine$integer.max)) {
      .at_abort("Expected whole positive slot selectors.", code = "INVALID_RANGE")
    }
  }
  if (8 * length(rows) * length(cols) * length(bands) > .max_tile_bytes()) {
    .at_abort("Requested slot window exceeds tile budget.", code = "TILE_TOO_LARGE")
  }
  read <- tryCatch(.cuvis_fn("cuvis_read_slot"), error = function(e) NULL)
  if (is.null(read)) {
    .at_abort("Install cuvis.r with physical slot support.", class = "capability",
              code = "CAPABILITY_UNAVAILABLE")
  }
  if (is.character(source)) {
    .cuvis_fn("cuvis_init")()
    source <- .cuvis_fn("cuvis_session")(source)
  }
  out <- read(source, slot, rows = rows, cols = cols, bands = bands, mode = "stored")
  if (identical(out$status, "ok")) {
    if (!identical(dim(out$values), c(length(rows), length(cols), length(bands)))) {
      .at_abort("Incompatible slot dimensions.", code = "BACKEND_CONTRACT")
    }
    attr(out$values, "storage_unit") <- "counts"
  }
  structure(out, class = c("annot_slot", "list"))
}

#' @rdname at_read_slot
#' @export
at_physical_tile <- function(image, xrange = NULL, yrange = NULL, bands = NULL,
                             calibration = NULL) {
  cal <- calibration
  scalar <- function(x) is.numeric(x) && length(x) == 1L && is.finite(x)
  if (!is.list(cal) || !isTRUE(cal$verified) || !.is_string(cal$evidence) ||
      !nzchar(cal$evidence) || !scalar(cal$scale) || cal$scale <= 0 ||
      !scalar(cal$offset %||% 0) || !.is_string(cal$value_unit) ||
      !cal$value_unit %in% c("reflectance", "radiance")) {
    .at_abort("Explicit verified calibration required.", code = "CALIBRATION_REQUIRED")
  }
  if (inherits(image, "annot_slot")) {
    if (!identical(image$status, "ok") || !is.null(xrange) || !is.null(yrange) ||
        !is.null(bands)) {
      .at_abort("Select an available slot window before conversion.", code = "INVALID_SLOT")
    }
    native <- image$values
    expected <- switch(as.character(image$after$processing_mode),
                       "2" = "reflectance", "3" = "radiance", "unknown")
    attr(native, "quality") <- image$quality
    attr(native, "frame_flags") <- image$frame_flags
  } else {
    .check_image(image)
    native <- at_tile(image, xrange = xrange, yrange = yrange, bands = bands)
    expected <- image$meta$quantity %||% at_hsi_meta(image)$value_unit
  }
  if (!identical(expected, cal$value_unit) || isTRUE(attr(native, "scale_applied"))) {
    .at_abort("Calibration and native quantity disagree.", code = "CALIBRATION_CONFLICT")
  }
  out <- native * cal$scale + (cal$offset %||% 0)
  attr(out, "storage_unit") <- NULL
  attr(out, "value_unit") <- cal$value_unit
  attr(out, "scale_applied") <- TRUE
  attr(out, "calibration_digest") <- .digest_json(cal)
  attr(out, "nonfinite") <- !is.finite(out)
  out
}
