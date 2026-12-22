# The image backend system: a registry mapping backend names to reader
# implementations, plus the universal tile accessor and image reader that
# everything upstream uses. New formats register without touching core code.

# The registry is a package-private environment. Availability of a backend's
# optional dependencies is checked lazily at read time, never at load time, so a
# missing optional package never breaks package loading.
.backend_registry <- new.env(parent = emptyenv())

# Detection priority: more specific backends are tried before general ones so a
# .tif that is really an OME-TIFF is not claimed by the plain raster backend.
.backend_priority <- c("envi", "cuvis", "tivita", "ometiff", "tiff", "raster")

new_annot_backend <- function(name, read_fn, tile_fn, detect_fn, available_fn,
                              description, extensions, capabilities = list(), close_fn = NULL) {
  structure(
    list(
      name         = name,
      read_fn      = read_fn,
      tile_fn      = tile_fn,
      detect_fn    = detect_fn,
      available_fn = available_fn,
      description  = description,
      extensions   = extensions,
      capabilities = capabilities,
      close_fn     = close_fn
    ),
    class = "annot_backend"
  )
}

#' Register an image backend
#'
#' Backends are how hyperannotatR reads image formats. Each supplies functions to
#' read an image's metadata, fetch tiles, detect whether it can read a file, and
#' report whether its optional dependencies are installed.
#'
#' @param name Single string backend name (unique).
#' @param read_fn `function(path, ...)` returning an [annot_image].
#' @param tile_fn `function(img, level, xrange, yrange, bands)` returning a
#'   numeric array `[y, x, band]`.
#' @param detect_fn `function(path)` returning `TRUE` if the backend can read the
#'   file.
#' @param available_fn `function()` returning `TRUE` if the backend's
#'   dependencies are installed.
#' @param description Single string human-readable description.
#' @param extensions Character vector of file extensions the backend handles.
#' @param capabilities Additive list declaring metadata_only, window_read,
#'   samples and io. Omitted capabilities are unknown. Readers can override
#'   these per image in meta$capabilities.
#' @param close_fn Optional function(img) releasing runtime resources.
#' @param call The calling environment, for error reporting.
#'
#' @return The registered `annot_backend`, invisibly.
#' @family backends
#' @seealso [at_backend_list()], [at_read_image()]
#' @export
#' @examples
#' # A toy backend for a ".const" file that stores only a size and a fill
#' # value; the tile function synthesises the pixels on request.
#' const_read <- function(path, ...) {
#'   spec <- readRDS(path)
#'   structure(
#'     list(source = path, backend = "const", dims = c(spec$width, spec$height),
#'          n_levels = 1L, level_dims = list(c(spec$width, spec$height)),
#'          n_bands = 1L, band_names = "Band 1", pixel_size = c(1, 1),
#'          pixel_unit = "px", dtype = "double",
#'          handle = list(value = spec$value), meta = list()),
#'     class = "annot_image"
#'   )
#' }
#' const_tile <- function(img, level, xrange, yrange, bands) {
#'   array(img$handle$value, dim = c(diff(yrange) + 1L, diff(xrange) + 1L, 1L))
#' }
#' at_backend_register(
#'   "const", read_fn = const_read, tile_fn = const_tile,
#'   detect_fn = function(path) endsWith(path, ".const"),
#'   available_fn = function() TRUE,
#'   description = "Constant-value demo backend", extensions = "const"
#' )
#' path <- tempfile(fileext = ".const")
#' saveRDS(list(width = 8L, height = 6L, value = 0.5), path)
#' img <- at_read_image(path)
#' at_dims(img)
#' dim(at_tile(img, xrange = c(1, 4), yrange = c(1, 3)))
#' unlink(path)
at_backend_register <- function(name, read_fn, tile_fn, detect_fn, available_fn,
                                description = "", extensions = character(),
                                call = rlang::caller_env(),
                                capabilities = list(metadata_only = NA, window_read = NA,
                                                    samples = "unqualified", io = "unknown"),
                                close_fn = NULL) {
  .check_string(name, call = call)
  fns <- list(read_fn = read_fn, tile_fn = tile_fn, detect_fn = detect_fn,
              available_fn = available_fn)
  not_fn <- names(fns)[!vapply(fns, is.function, logical(1))]
  if (length(not_fn) > 0L) {
    .at_abort("{.arg {not_fn}} must be function{?s}.", call = call)
  }
  if (!is.list(capabilities)) {
    .at_abort("{.arg capabilities} must be a list.", call = call)
  }
  if (!is.null(close_fn) && !is.function(close_fn)) {
    .at_abort("{.arg close_fn} must be a function or {.code NULL}.", call = call)
  }
  b <- new_annot_backend(name, read_fn, tile_fn, detect_fn, available_fn,
                         description, as.character(extensions), capabilities, close_fn)
  assign(name, b, envir = .backend_registry)
  invisible(b)
}

#' List registered image backends
#'
#' @param call The calling environment, for error reporting.
#' @return A [tibble::tibble] with columns `name` (character), `description`
#'   (character), `extensions` (character, comma-separated), and `available`
#'   (logical), plus metadata_only and window_read (logical; NA when unknown).
#'   A 0-row tibble with these columns when nothing is registered.
#' @family backends
#' @export
#' @examples
#' at_backend_list()
at_backend_list <- function(call = rlang::caller_env()) {
  nms <- ls(.backend_registry, sorted = TRUE)
  if (length(nms) == 0L) {
    return(tibble::tibble(
      name = character(0), description = character(0),
      extensions = character(0), available = logical(0), metadata_only = logical(0),
      window_read = logical(0)
    ))
  }
  tibble::tibble(
    name        = nms,
    description = vapply(nms, function(n) .backend_registry[[n]]$description, character(1)),
    extensions  = vapply(nms, function(n) paste(.backend_registry[[n]]$extensions, collapse = ", "), character(1)),
    available   = vapply(nms, function(n) isTRUE(tryCatch(.backend_registry[[n]]$available_fn(), error = function(e) FALSE)), logical(1)),
    metadata_only = vapply(nms, function(n) .backend_registry[[n]]$capabilities[["metadata_only"]] %||% NA, logical(1)),
    window_read = vapply(nms, function(n) .backend_registry[[n]]$capabilities[["window_read"]] %||% NA, logical(1))
  )
}

#' Get a registered backend
#'
#' @param name Single string backend name.
#' @param call The calling environment, for error reporting.
#' @return The `annot_backend` object.
#' @family backends
#' @export
#' @examples
#' envi <- at_backend_get("envi")
#' envi$extensions
at_backend_get <- function(name, call = rlang::caller_env()) {
  .check_string(name, call = call)
  if (!exists(name, envir = .backend_registry, inherits = FALSE)) {
    cli::cli_abort(
      c(
        "No backend named {.val {name}}.",
        "i" = "Registered backends: {.val {ls(.backend_registry, sorted = TRUE)}}."
      ),
      call = call
    )
  }
  get(name, envir = .backend_registry, inherits = FALSE)
}

#' Detect the backend for a file
#'
#' @param path Single string file path.
#' @param call The calling environment, for error reporting.
#' @return The name of the first available backend (in priority order) that can
#'   read `path`. Errors informatively if none can.
#' @family backends
#' @export
#' @examples
#' at_backend_detect(at_example_path("cube"))
at_backend_detect <- function(path, call = rlang::caller_env()) {
  .check_string(path, call = call)
  registered <- ls(.backend_registry, sorted = FALSE)
  order <- c(intersect(.backend_priority, registered), setdiff(registered, .backend_priority))
  matched <- character()
  for (n in order) {
    b <- .backend_registry[[n]]
    can <- isTRUE(tryCatch(b$detect_fn(path), error = function(e) FALSE))
    if (can) {
      matched <- c(matched, n)
      if (isTRUE(tryCatch(b$available_fn(), error = function(e) FALSE))) {
        return(n)
      }
      if (n %in% c("tiff", "ometiff")) {
        .at_abort(
          c("Raw {n} capability requires its optional reader package(s), which are not installed or could not be loaded.",
            "i" = "See {.fn at_backend_list}; an explicit {.code backend = \"raster\"} selects display conversion."),
          class = "capability", code = "CAPABILITY_UNAVAILABLE", call = call
        )
      }
    }
  }
  if (length(matched) > 0L) {
    cli::cli_abort(
      c(
        "No available backend can read {.path {path}}.",
        "x" = "{cli::qty(length(matched))}The matching backend{?s} {?is/are} not installed: {.val {matched}}.",
        "i" = "Install the required optional package(s); see {.fn at_backend_list}."
      ),
      call = call
    )
  }
  cli::cli_abort(
    c(
      "No backend recognises {.path {path}}.",
      "i" = "Supported extensions are listed by {.fn at_backend_list}."
    ),
    call = call
  )
}

#' Read an image
#'
#' Read an image into a lightweight [annot_image] handle, auto-detecting the
#' backend from the file unless one is named.
#'
#' @param path Single string path to an image file.
#' @param backend Optional backend name; auto-detected when `NULL`.
#' @param ... Passed to the backend's reader. They must be plain serialisable
#'   values (numbers, strings, logicals and lists of them): they are recorded
#'   in the image's source descriptor so a saved project can reopen the file
#'   the same way.
#' @param call The calling environment, for error reporting.
#'
#' @return An [annot_image] whose `source` is the absolute path of the file,
#'   with a `source_descriptor` (path, backend, options, file signature) and a
#'   per-read cache identity.
#' @family images
#' @family backends
#' @seealso [at_backend_list()], [at_tile()]
#' @export
#' @examplesIf requireNamespace("magick", quietly = TRUE)
#' img <- at_read_image(at_example_path("tissue"))
#' at_dims(img)
at_read_image <- function(path, backend = NULL, ..., call = rlang::caller_env()) {
  .check_file(path, call = call)
  path <- normalizePath(path, mustWork = TRUE)
  reader_options <- list(...)
  if (!.serializable_options(reader_options)) {
    .at_abort(
      c("Reader options must be serializable values, not runtime handles or functions.",
        "i" = "Options are recorded with the image so a saved project can reopen it the same way."),
      call = call
    )
  }
  options_identity <- tryCatch(
    .identity_fingerprint(reader_options),
    error = function(e) {
      cli::cli_abort(
        c(
          "Reader options must be serializable.",
          "x" = "Could not record the options for {.path {path}}: {conditionMessage(e)}"
        ),
        call = call
      )
    }
  )
  if (is.null(backend)) {
    backend <- at_backend_detect(path, call = call)
  }
  b <- at_backend_get(backend, call = call)
  if (!isTRUE(tryCatch(b$available_fn(), error = function(e) FALSE))) {
    cli::cli_abort(
      c(
        "Backend {.val {backend}} is not available.",
        "x" = "Its required optional package(s) are not installed or could not be loaded."
      ),
      call = call
    )
  }
  img <- b$read_fn(path, ...)
  .check_image(img, arg = "backend result", call = call)
  .check_provenance_keys(img, "meta", "image source")
  .check_provenance_keys(img[["meta"]], "reader_contract", "image reader contract")
  generation <- .new_identity_id("read")
  img$source <- path
  img$source_descriptor <- list(
    schema_version = .source_schema,
    signature = .source_signature(path),
    files = (if (is.list(img[["handle"]])) img[["handle"]][["files"]]) %||%
      .composite_source_files(backend, path),
    path = path,
    backend = backend,
    options = reader_options,
    options_identity = options_identity,
    reader_contract = img[["meta"]][["reader_contract"]]
  )
  if (is.list(img[["meta"]]) && is.null(img[["meta"]][["capabilities"]])) {
    img[["meta"]][["capabilities"]] <- b[["capabilities"]]
  }
  img$read_generation <- generation
  img$cache_identity <- generation
  img
}

# Reopened pixel handles are no longer cached across calls (a stripped image
# is reopened from its source descriptor); kept as a no-op for callers that
# clear caches between tests.
.handle_cache_clear <- function() invisible(NULL)

# Companion inputs of composite sources, for readers that do not report them
# in `handle$files`: an ENVI cube is its header plus payload, a TIVITA cube its
# payload. Their signatures let a reopen detect a replaced companion file.
.composite_source_files <- function(backend, path) {
  if (identical(backend, "envi")) {
    p <- .envi_paths(path)
    if (is.na(p$dat) || !file.exists(p$hdr) || !file.exists(p$dat)) {
      return(NULL)
    }
    return(.persisted_source_files(c(header = p$hdr, payload = p$dat)))
  }
  if (identical(backend, "tivita")) {
    return(.persisted_source_files(c(payload = path)))
  }
  NULL
}

#' Read a tile from an image
#'
#' The single, format-independent tile accessor. Returns a numeric array with
#' dimensions `[y, x, band]` — always three-dimensional, even for a single band.
#'
#' @param img An [annot_image].
#' @param level Integer pyramid level. Default `0`.
#' @param xrange,yrange Optional integer `c(min, max)` pixel ranges (1-based,
#'   inclusive) at `level`. `NULL` (default) means the full extent.
#' @param bands Optional integer band indices. `NULL` (default) means all bands.
#' @param call The calling environment, for error reporting.
#'
#' @return A numeric array with dimensions `[y, x, band]`. An image whose
#'   pixel handle was not saved is reopened from its source descriptor; a
#'   missing or ambiguous source is an error with code `IMAGE_UNAVAILABLE` and
#'   a changed source `IMAGE_CHANGED` (see [at_inspect_source()] and
#'   [at_relink_source()]).
#' @family images
#' @family backends
#' @export
#' @examplesIf requireNamespace("magick", quietly = TRUE)
#' img <- at_example_image("tissue")
#' dim(at_tile(img, xrange = c(1, 16), yrange = c(1, 16)))
at_tile <- function(img, level = 0L, xrange = NULL, yrange = NULL, bands = NULL,
                    call = rlang::caller_env()) {
  .check_image(img, call = call)
  level <- .check_count(level, call = call)
  if (level > img$n_levels - 1L) {
    cli::cli_abort(
      c("{.arg level} exceeds the available pyramid levels.",
        "x" = "Level {level} requested; levels {.val {0:(img$n_levels - 1L)}} exist."),
      call = call
    )
  }
  d <- at_dims(img, level)
  xrange <- .validate_range(xrange, d[1], "xrange", call)
  yrange <- .validate_range(yrange, d[2], "yrange", call)
  if (!is.null(bands)) {
    if (!is.numeric(bands) || !length(bands) || any(!is.finite(bands)) ||
        any(bands != trunc(bands)) || any(bands < 1 | bands > img$n_bands)) {
      cli::cli_abort(
        c("{.arg bands} out of range.",
          "x" = "Bands must be finite whole indices in {.val {1:img$n_bands}}; got {.val {bands}}."),
        call = call
      )
    }
    bands <- as.integer(bands)
    if (any(bands < 1L) || any(bands > img$n_bands)) {
      cli::cli_abort(
        c("{.arg bands} out of range.",
          "x" = "Bands must be in {.val {1:img$n_bands}}; got {.val {bands}}."),
        call = call
      )
    }
  }
  n_out <- if (is.null(bands)) img$n_bands else length(bands)
  req_bytes <- 8 * (xrange[2] - xrange[1] + 1) * (yrange[2] - yrange[1] + 1) * n_out
  if (req_bytes > .max_tile_bytes()) {
    .at_abort(
      c("The requested tile needs {format(req_bytes, big.mark = ',')} bytes, over the limit.",
        "i" = "Request a smaller window or raise {.code options(hyperannotatR.max_tile_bytes = )}."),
      class = "limit", code = "TILE_TOO_LARGE",
      details = list(requested_bytes = req_bytes, limit_bytes = .max_tile_bytes()),
      call = call
    )
  }
  # Validate the current source before looking up cached pixels, but defer
  # reopening a closed reader until a cache miss actually needs its handle.
  img <- .reopen_image(img, require_pixels = TRUE, call = call, materialize = FALSE)
  key <- .tile_key(img, level, xrange, yrange, bands)
  cached <- .tile_cache_get(key)
  if (!is.null(cached)) {
    return(cached)
  }
  img <- .reopen_image(img, require_pixels = TRUE, call = call)
  b <- at_backend_get(img[["backend"]], call = call)
  arr <- b$tile_fn(img, level, xrange, yrange, bands)
  if (!.holds_pixel_arrays(img) && !is.null(img[["source_descriptor"]]) &&
      .source_status(img) != "available") {
    .at_abort(
      c("The image source changed during the window read.",
        "i" = "Revalidate it with {.fn at_relink_source}."),
      class = "io", code = "IMAGE_CHANGED", call = call
    )
  }
  if (is.null(arr) || !(is.numeric(arr) || is.logical(arr))) {
    .at_abort(
      c("No pixels are available for {.path {basename(img$source)}}.",
        "x" = "The {.val {img$backend}} backend returned {.cls {class(arr)[1]}} instead of a numeric array."),
      class = "io", code = "IMAGE_UNAVAILABLE", call = call
    )
  }
  file_bytes <- attr(arr, "file_bytes") %||% 0
  attr(arr, "file_bytes") <- NULL
  # Guarantee a 3D [y, x, band] array.
  if (length(dim(arr)) == 2L) {
    arr <- array(arr, dim = c(dim(arr), 1L))
  }
  want <- c(yrange[2] - yrange[1] + 1L, xrange[2] - xrange[1] + 1L, n_out)
  if (!identical(as.integer(dim(arr)), as.integer(want))) {
    .at_abort(
      c("The {.val {img$backend}} backend returned a tile of the wrong shape.",
        "x" = "Expected [y, x, band] = [{paste(want, collapse = ', ')}]; got [{paste(dim(arr), collapse = ', ')}]."),
      class = "io", code = "BACKEND_CONTRACT", call = call
    )
  }
  .read_stats_add(img, file_bytes = file_bytes, decoded_bytes = 8 * length(arr))
  .tile_cache_put(key, arr)
  arr
}

# Validate an optional pixel range against an extent; return c(min, max).
.validate_range <- function(range, extent, arg, call) {
  if (is.null(range)) {
    return(c(1L, extent))
  }
  if (!is.numeric(range) || length(range) != 2L || anyNA(range)) {
    cli::cli_abort(
      c("{.arg {arg}} must be a length-2 numeric range or {.code NULL}.",
        "x" = "You supplied {.cls {class(range)[1]}} of length {length(range)}."),
      call = call
    )
  }
  if (any(!is.finite(range)) || any(range != trunc(range)) ||
      any(abs(range) > .Machine$integer.max)) {
    .at_abort("Expected whole pixel indices.", code = "INVALID_RANGE", call = call)
  }
  range <- as.integer(range)
  if (range[1] < 1L || range[2] > extent || range[1] > range[2]) {
    cli::cli_abort(
      c("{.arg {arg}} is out of bounds.",
        "x" = "Requested [{range[1]}, {range[2]}] but the extent is [1, {extent}]."),
      call = call
    )
  }
  range
}
