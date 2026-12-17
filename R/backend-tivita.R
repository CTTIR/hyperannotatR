# Diaspective Vision TIVITA hyperspectral backend.
#
# Two on-disk shapes are supported:
#   * an ENVI-conformant export (a `.hdr` text header plus a binary cube), read
#     through the ENVI backend; and
#   * a bare TIVITA "SpecCube" (`*_SpecCube.dat`) read ONLY through an explicit
#     profile: dimensions, number of leading header values, value width,
#     endianness, axis order, wavelengths and value unit. The known layout
#     (640 x 480 x 100, three leading big-endian int32 header values,
#     500-995 nm in 5 nm steps, numpy C-order with the band axis varying
#     fastest, then rows y, then columns x) is shipped as a named, overridable
#     profile -- not as a universal device claim. A `<cube>.tivita.json`
#     sidecar can declare a different device profile; when the file size
#     matches no declared profile the read aborts instead of guessing.

.TIVITA_DEFAULT_PROFILE <- "tivita_640x480x100_v1"

#' Declare a TIVITA SpecCube layout profile
#'
#' A profile states everything needed to decode a bare `*_SpecCube.dat` file;
#' hyperannotatR never infers these from a file name. The default arguments describe
#' the documented 640 x 480 x 100-band layout (500-995 nm), which is a profile
#' like any other and can be replaced for a different device.
#'
#' @param name Profile identifier recorded in the image metadata.
#' @param width,height,bands Cube dimensions (columns x, rows y, bands).
#' @param header_values Number of leading values before the payload.
#' @param value_bytes Bytes per value (`4` for float32, `8` for float64).
#' @param endian `"big"` or `"little"`.
#' @param axis_order Storage order from slowest to fastest varying axis; only
#'   `"x,y,band"` (the numpy C-order TIVITA layout) is supported.
#' @param wavelengths Numeric band-centre wavelengths (length `bands`) or
#'   `NULL` when unknown.
#' @param wavelength_unit Wavelength unit, default `"nm"`.
#' @param row_order How image rows are stored: `"bottom_up"` (default; the
#'   first stored row is the bottom row of the camera image, as in TIVITA
#'   SpecCubes, which HyperGUI and the RGB export flip) or `"top_down"`. Pixels
#'   are always returned top-down, matching the RGB image of the acquisition.
#' @param value_unit What the values mean: one of `"raw"`, `"reflectance"`,
#'   `"radiance"`, `"intensity"`, `"absorbance"`, `"unknown"`.
#' @param call The calling environment, for error reporting.
#'
#' @return A list of class `at_tivita_profile`.
#' @family hsi
#' @family backends
#' @seealso [at_read_image()]
#' @export
#' @examples
#' at_tivita_profile()$bands
#' small <- at_tivita_profile("bench_4x3x2", width = 4, height = 3, bands = 2,
#'                            wavelengths = c(600, 700))
at_tivita_profile <- function(name = .TIVITA_DEFAULT_PROFILE, width = 640L, height = 480L,
                              bands = 100L, header_values = 3L, value_bytes = 4L,
                              endian = c("big", "little"), axis_order = "x,y,band",
                              wavelengths = seq(500, 995, by = 5), wavelength_unit = "nm",
                              value_unit = "reflectance", row_order = c("bottom_up", "top_down"),
                              call = rlang::caller_env()) {
  .check_string(name, call = call)
  width <- .check_count(width, min = 1L, call = call)
  height <- .check_count(height, min = 1L, call = call)
  bands <- .check_count(bands, min = 1L, call = call)
  header_values <- .check_count(header_values, min = 0L, call = call)
  value_bytes <- .check_count(value_bytes, min = 1L, call = call)
  if (!value_bytes %in% c(4L, 8L)) {
    .at_abort("{.arg value_bytes} must be 4 or 8.", call = call)
  }
  endian <- .check_choice(endian, c("big", "little"), call = call)
  if (!identical(axis_order, "x,y,band")) {
    .at_abort("Only the {.val x,y,band} TIVITA storage order is supported.",
              code = "PROFILE_UNSUPPORTED", call = call)
  }
  if (!is.null(wavelengths)) {
    wavelengths <- suppressWarnings(as.numeric(unlist(wavelengths)))
    if (length(wavelengths) != bands) {
      .at_abort("{.arg wavelengths} must have one value per band ({bands}); got {length(wavelengths)}.",
                code = "PROFILE_INVALID", call = call)
    }
  }
  value_unit <- .check_choice(value_unit, .value_units, call = call)
  row_order <- .check_choice(row_order, c("bottom_up", "top_down"), call = call)
  structure(
    list(name = name, width = width, height = height, bands = bands,
         header_values = header_values, value_bytes = value_bytes, endian = endian,
         axis_order = axis_order, wavelengths = wavelengths,
         wavelength_unit = wavelength_unit, value_unit = value_unit,
         row_order = row_order),
    class = "at_tivita_profile"
  )
}

.tivita_speccube_bytes <- function(profile) {
  (as.double(profile$width) * profile$height * profile$bands + profile$header_values) *
    profile$value_bytes
}

# The binary export can be named SpecCube.dat without an acquisition
# prefix. Only an exact named sibling identifies an acquisition log.
.tivita_companion_log <- function(path) {
  if (!grepl("_SpecCube[.]dat$", basename(path))) return(NA_character_)
  sub("_SpecCube[.]dat$", "_meta.log", path)
}

# Sidecar location for a SpecCube.
.tivita_sidecar <- function(path) {
  cand <- c(paste0(path, ".tivita.json"),
            sub("\\.dat$", ".tivita.json", path, ignore.case = TRUE))
  cand <- unique(cand[file.exists(cand)])
  if (length(cand)) cand[1] else NA_character_
}

# A sidecar is part of the decoding input. Also check discovery: a new,
# higher-priority sidecar must not silently replace the recorded profile.
.tivita_source_status <- function(img) {
  d <- img[["source_descriptor"]]
  if (!identical(d[["backend"]], "tivita")) return("available")
  if (!identical(img[["meta"]][["format"]], "SpecCube")) {
    return(if (all(c("header", "payload") %in% names(d[["files"]]))) "available" else "unresolved")
  }
  if (file.exists(.envi_paths(d[["path"]])$hdr)) return("changed")
  if (isTRUE(img$meta$standard_header)) {
    exists_now <- file.exists(.tivita_companion_log(d$path))
    if (exists_now != ("metadata" %in% names(d$files))) return("changed")
  }
  if (is.null(img[["meta"]][["profile_digest"]])) return("unresolved")
  source <- img[["meta"]][["profile_source"]]
  if (isTRUE(source %in% c("explicit", "arguments"))) return("available")
  selected <- .tivita_sidecar(d[["path"]])
  if (identical(source, "default_profile")) {
    return(if (is.na(selected)) "available" else "changed")
  }
  recorded <- d[["files"]][["profile"]]
  if (!identical(source, "sidecar") || is.null(recorded)) return("unresolved")
  if (is.na(selected)) return("missing")
  if (!identical(normalizePath(selected, winslash = "/"), recorded[["path"]])) return("changed")
  "available"
}

# Build and validate a profile from a sidecar JSON document.
.tivita_profile_from_sidecar <- function(file, call = rlang::caller_env()) {
  doc <- .read_json_doc(file, max_bytes = 1024^2, call = call)
  .schema_assert(doc, "annotatr-hsi-v1", "tivita-profile", what = "TIVITA sidecar", call = call)
  .check_major_version(doc$profile_version, 1L, "TIVITA sidecar", call = call)
  at_tivita_profile(
    name = doc$name, width = doc$width, height = doc$height, bands = doc$bands,
    header_values = doc$header_values, value_bytes = doc$value_bytes,
    endian = doc$endian, axis_order = doc$axis_order,
    wavelengths = if (is.null(doc$wavelengths)) NULL else unlist(doc$wavelengths),
    wavelength_unit = doc$wavelength_unit %||% "nm",
    value_unit = doc$value_unit %||% "unknown",
    row_order = doc$row_order %||% "bottom_up", call = call
  )
}

# TRUE for a named or bare SpecCube without a sibling ENVI header. An export that
# also ships a `.hdr` is left to the higher-priority envi backend, so the two
# never both claim a file.
.tivita_is_speccube <- function(path) {
  grepl("(^|_)SpecCube[.]dat$", basename(path), ignore.case = TRUE) &&
    !file.exists(.envi_paths(path)$hdr)
}

.tivita_read_speccube <- function(path, profile = NULL, nx = NULL, ny = NULL, nb = NULL,
                                  header = NULL, wavelengths = NULL, value_unit = NULL,
                                  ..., call = rlang::caller_env()) {
  source_of_profile <- "explicit"
  profile_files <- NULL
  legacy <- !is.null(nx) || !is.null(ny) || !is.null(nb) || !is.null(header)
  if (is.null(profile) && legacy) {
    # Legacy dimension arguments build an ad hoc profile. The canonical
    # 500-995 nm grid is applied only to 100-band cubes, as in hyperannotatR 0.1.
    nb <- nb %||% 100L
    wl <- wavelengths %||% (if (as.integer(nb) == 100L) seq(500, 995, by = 5) else NULL)
    profile <- at_tivita_profile(
      name = "custom", width = nx %||% 640L, height = ny %||% 480L, bands = nb,
      header_values = header %||% 3L, wavelengths = wl, call = call
    )
    source_of_profile <- "arguments"
  }
  if (is.null(profile)) {
    side <- .tivita_sidecar(path)
    if (!is.na(side)) {
      profile_files <- .persisted_source_files(c(profile = side))
      profile <- .tivita_profile_from_sidecar(side, call = call)
      source_of_profile <- "sidecar"
    } else {
      profile <- at_tivita_profile(call = call)
      source_of_profile <- "default_profile"
    }
  }
  if (!inherits(profile, "at_tivita_profile")) {
    .at_abort("{.arg profile} must come from {.fn at_tivita_profile}.", call = call)
  }
  expected <- .tivita_speccube_bytes(profile)
  size <- file.info(path)$size
  if (!isTRUE(size == expected)) {
    .at_abort(c(
      "{.path {basename(path)}} does not match the {.val {profile$name}} SpecCube profile.",
      "x" = "Expected a file size of {format(expected, scientific = FALSE)} bytes but found {size %||% NA}.",
      "i" = "Declare the device layout with {.fn at_tivita_profile} or a {.file <cube>.tivita.json} sidecar; hyperannotatR does not guess."
    ), code = "PROFILE_MISMATCH",
    details = list(profile = profile$name, expected_bytes = expected, actual_bytes = size),
    call = call)
  }
  standard <- identical(profile$name, .TIVITA_DEFAULT_PROFILE)
  files <- c(.persisted_source_files(c(payload = path)), profile_files)
  strict <- NULL
  qc <- NULL
  if (standard) {
    if (profile$endian != "big" || profile$header_values != 3L ||
        profile$value_bytes != 4L) {
      .at_abort("Incompatible standard SpecCube layout.", code = "PROFILE_MISMATCH")
    }
    header_vals <- readBin(path, "integer", n = 3L, size = 4L, endian = "big")
    dims <- c(profile$width, profile$height, profile$bands)
    if (!identical(header_vals, dims)) {
      .at_abort("Integer dimensions disagree with the SpecCube profile.",
                code = "PROFILE_MISMATCH", call = call)
    }
    log_path <- .tivita_companion_log(path)
    if (file.exists(log_path)) {
      files <- c(files, .persisted_source_files(c(metadata = log_path)))
    }
    # The companion package is optional for native display-only reads.
    companion <- tryCatch(getExportedValue("tivis.r", "tivis_profile"),
                          error = function(e) NULL)
    if (!is.null(companion)) {
      declaration <- unclass(profile)[c("width", "height", "bands", "row_order")]
      strict <- companion(path, declaration)
      qc <- getExportedValue("tivis.r", "tivis_read_window")(
        path, 1, 1, 1, strict)$qc
    }
    if (source_of_profile == "default_profile") {
      profile$value_unit <- strict$value_unit %||% "unknown"
    }
  } else {
    con <- file(path, "rb")
    on.exit(close(con))
    header_vals <- if (profile$header_values > 0L) {
      raw <- .window_read_raw(con, profile$header_values * profile$value_bytes, call = call)
      readBin(raw, "double", n = profile$header_values, size = profile$value_bytes,
              endian = profile$endian)
    } else numeric(0)
  }
  spectral <- !is.null(profile$wavelengths)
  new_annot_image(
    source = path, backend = "tivita",
    dims = c(profile$width, profile$height), n_levels = 1L,
    level_dims = list(c(profile$width, profile$height)),
    n_bands = profile$bands, band_names = NA_character_,
    wavelengths = if (spectral) profile$wavelengths else NULL,
    wavelength_unit = if (spectral) profile$wavelength_unit else NULL,
    pixel_size = c(1, 1), pixel_unit = "px",
    dtype = if (profile$value_bytes == 4L) "float32" else "float64",
    handle = list(dat = normalizePath(path), profile = unclass(profile), strict = strict, files = files),
    meta = list(
      vendor = "Diaspective Vision Tivita", format = "SpecCube",
      profile = profile$name, profile_source = source_of_profile,
      standard_header = standard, row_order = profile$row_order, acquisition_qc = qc,
      wavelength_evidence = if (source_of_profile == "default_profile") "nominal" else source_of_profile,
      unit_evidence = if (is.null(value_unit) && source_of_profile == "default_profile")
        strict$evidence$value_unit %||% "unavailable" else "declared",
      header_bytes = profile$header_values * profile$value_bytes,
      header_values = as.list(header_vals),
      byte_order = profile$endian, interleave = "tivita_x_y_band",
      axis_order = "y,x,band", value_unit = value_unit %||% profile$value_unit,
      window_read = TRUE, calibration = list(status = "missing"),
      reader_contract = list(axes = "yxb", samples = "raw-scalar-v1"),
      capabilities = .window_capabilities("binary"),
      calibration_digest = NA_character_,
      profile_digest = .digest_json(c(unclass(profile)[setdiff(names(profile), "wavelengths")],
                                      list(wavelengths = as.list(profile$wavelengths))))
    )
  )
}

# Windowed SpecCube read. Storage index of (x, y, band), zero-based:
# header + ((x * height + y) * bands + band) * value_bytes. Each column of the
# window is one contiguous run of ny * bands values.
.tivita_read_window <- function(dat, profile, xrange, yrange, bands) {
  nx <- xrange[2] - xrange[1] + 1L
  ny <- yrange[2] - yrange[1] + 1L
  .window_budget(nx, ny, length(bands))
  H <- as.double(profile$height)
  B <- as.double(profile$bands)
  vb <- profile$value_bytes
  hb <- profile$header_values * vb
  # SpecCubes store image rows bottom-up: the first stored row is the bottom
  # row of the camera image (HyperGUI and the RGB export flip it). Read the
  # matching stored rows and return them top-down, so y grows downward.
  bottom_up <- !identical(profile$row_order %||% "bottom_up", "top_down")
  y0 <- if (bottom_up) profile$height - yrange[2] + 1L else yrange[1]
  out <- array(NA_real_, dim = c(ny, nx, length(bands)))
  con <- file(dat, "rb")
  on.exit(close(con), add = TRUE)
  for (ix in seq_len(nx)) {
    x <- xrange[1] - 1 + ix - 1
    off <- hb + ((x * H + (y0 - 1)) * B) * vb
    seek(con, where = off, origin = "start", rw = "read")
    raw <- .window_read_raw(con, ny * profile$bands * vb)
    v <- readBin(raw, "double", n = ny * profile$bands, size = vb, endian = profile$endian)
    m <- matrix(v, nrow = profile$bands) # [band, y]
    rows <- t(m[bands, , drop = FALSE])
    out[, ix, ] <- if (bottom_up) rows[ny:1, , drop = FALSE] else rows
  }
  attr(out, "file_bytes") <- nx * ny * as.double(profile$bands) * vb
  .read_telemetry_add(decoded_bytes = 8 * length(out))
  out
}

.tivita_read <- function(path, ..., call = rlang::caller_env()) {
  p <- .envi_paths(path)
  if (!is.na(p$dat) && file.exists(p$dat) && file.exists(p$hdr)) {
    img <- .envi_read(path, ..., call = call)
    img$backend <- "tivita"
    img$meta$vendor <- "Diaspective Vision Tivita"
    return(img)
  }
  if (.tivita_is_speccube(path)) {
    return(.tivita_read_speccube(path, ..., call = call))
  }
  .at_abort(c(
    "Cannot read {.path {path}} as a Tivita cube.",
    "x" = "Expected an ENVI pair, {.file SpecCube.dat} or {.file *_SpecCube.dat}.",
    "i" = "Export the cube in ENVI format (a {.file .hdr} plus binary), which is supported."
  ), code = "FORMAT_UNRECOGNISED", call = call)
}

.tivita_tile <- function(img, level, xrange, yrange, bands) {
  if (!is.null(img$handle$profile)) {
    bs <- if (is.null(bands)) seq_len(img$n_bands) else bands
    if (!is.null(img$handle$strict)) {
      window <- getExportedValue("tivis.r", "tivis_read_window")
      w <- window(img$handle$dat, seq.int(yrange[1], yrange[2]),
                  seq.int(xrange[1], xrange[2]), bs, img$handle$strict, "display")
      attr(w$data, "file_bytes") <- w$bytes_read
      return(w$data)
    }
    return(.tivita_read_window(img$handle$dat, img$handle$profile, xrange, yrange, bs))
  }
  .envi_tile(img, level, xrange, yrange, bands)
}

# Auto-detect a bare SpecCube; ENVI-with-header exports go to the envi backend.
.tivita_detect <- function(path) .tivita_is_speccube(path)

.tivita_available <- function() TRUE
