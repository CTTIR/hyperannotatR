# The mobile reader accepts data from the two v1 writers (R and the app).
# SQL identifiers, column types and limits come entirely from this file.
.mobile_columns <- list(
  metadata = c(key = "TEXT", value = "TEXT"),
  images = c(entry_id = "TEXT", queue_position = "INTEGER", status = "TEXT",
             width = "INTEGER", height = "INTEGER", n_bands = "INTEGER"),
  layers = c(entry_id = "TEXT", layer = "TEXT", layer_order = "INTEGER",
             z = "INTEGER", visible = "INTEGER", locked = "INTEGER", pattern = "TEXT",
             fill_alpha = "REAL", stroke_width = "REAL"),
  labels = c(entry_id = "TEXT", layer = "TEXT", label = "TEXT",
             label_order = "INTEGER", colour = "TEXT"),
  rois = c(entry_id = "TEXT", roi_id = "TEXT", layer = "TEXT", label = "TEXT",
           roi_order = "INTEGER", source = "TEXT", review_status = "TEXT",
           locked = "INTEGER", plane_c = "INTEGER", plane_z = "INTEGER",
           plane_t = "INTEGER", source_level = "INTEGER",
           geometry_fidelity = "TEXT", geometry_json = "TEXT"),
  previews = c(entry_id = "TEXT", width = "INTEGER", height = "INTEGER", png = "BLOB")
)

.mobile_row_limit <- c(metadata = 256L, images = 20000L, layers = 200000L,
                       labels = 1000000L, rois = 500000L, previews = 20000L)
.mobile_nullable <- c("status", "plane_c", "geometry_json")
.mobile_text_limit <- c(key = 256L, value = 4096L, entry_id = 512L, status = 32L,
                        layer = 1024L, pattern = 16L, label = 1024L, colour = 7L,
                        roi_id = 1024L, source = 128L, review_status = 32L,
                        geometry_fidelity = 16L, geometry_json = 2097152L)

.mobile_require <- function(ok, code = "MOBILE_DATA") {
  if (isTRUE(ok)) return(invisible(NULL))
  msg <- switch(code,
    MOBILE_SCHEMA = "Expected a closed annotatr-mobile-v1 SQLite database.",
    MOBILE_LIMIT = "The mobile snapshot exceeds the supported size limits.",
    MOBILE_GEOMETRY = "Invalid mobile GeoJSON geometry.",
    MOBILE_PREVIEW = "Invalid mobile PNG preview.",
    "Invalid values or inconsistent references in the mobile snapshot."
  )
  .at_fail(msg, code = code)
}

.mobile_check_file <- function(path, call) {
  .check_string(path, call = call)
  if (!isTRUE(fs::is_file(path)) || .is_symlink(path)) {
    .at_abort("Select an existing, regular SQLite file.",
              class = "io", code = "INVALID_PATH", call = call)
  }
  path <- normalizePath(path, winslash = "/", mustWork = TRUE)
  if (any(.export_exists(paste0(path, c("-journal", "-wal", "-shm"))))) {
    .at_abort("Close the SQLite database before reading it.",
              class = "io", code = "SQLITE_SIDECAR", call = call)
  }
  .mobile_require(file.size(path) <= 1024^3, "MOBILE_LIMIT")
  # Reject WAL mode before connecting. Even read-only access to a WAL file
  # can otherwise require shared memory alongside the upload.
  header <- readBin(path, "raw", 20L)
  .mobile_require(length(header) == 20L &&
    identical(header[1:16], c(charToRaw("SQLite format 3"), as.raw(0))) &&
    all(header[19:20] == as.raw(1)), "MOBILE_SCHEMA")
  path
}

.mobile_check_schema <- function(con) {
  query <- function(sql) DBI::dbGetQuery(con, sql)
  .mobile_require(identical(query("PRAGMA user_version")[[1]], 1L) &&
    identical(query("PRAGMA encoding")[[1]], "UTF-8") &&
    identical(query("PRAGMA trusted_schema")[[1]], 0L), "MOBILE_SCHEMA")
  # Refuse views, triggers, virtual tables and user-defined index expressions.
  # R writes an ordinary draw-order index and Contour writes a unique one.
  tables <- query(paste(
    "SELECT type, name, rootpage FROM sqlite_schema",
    "WHERE type <> 'index' OR (sql IS NOT NULL AND NOT (",
    "name='roi_draw_order' AND tbl_name='rois' AND lower(replace(sql,' ','')) IN",
    "('createindexroi_draw_orderonrois(entry_id,layer,roi_order)',",
    "'createuniqueindexroi_draw_orderonrois(entry_id,layer,roi_order)')))",
    "LIMIT 7"
  ))
  .mobile_require(nrow(tables) == 6L && all(tables$type == "table") &&
    all(tables$rootpage > 0) && setequal(tables$name, names(.mobile_columns)),
    "MOBILE_SCHEMA")
  for (table in names(.mobile_columns)) {
    expected <- .mobile_columns[[table]]
    primary <- switch(table, metadata = "key", layers = c("entry_id", "layer"),
                      labels = c("entry_id", "layer", "label"),
                      rois = c("entry_id", "roi_id"), "entry_id")
    fields <- query(sprintf("PRAGMA table_xinfo(%s)", table))
    .mobile_require(identical(fields$name, names(expected)) &&
      identical(toupper(fields$type), unname(expected)) &&
      all(fields$pk == match(fields$name, primary, nomatch = 0L)) &&
      all(fields$notnull == !fields$name %in% .mobile_nullable) &&
      all(is.na(fields$dflt_value)) &&
      all(fields$hidden == 0L), "MOBILE_SCHEMA")
  }
  .mobile_require(identical(query("PRAGMA quick_check(1)")[[1]], "ok"), "MOBILE_SCHEMA")
}

# Reject wrong storage classes, embedded NULs and leading byte order marks
# before SQLite can turn different identifiers into the same R string.
.mobile_column_check <- function(name, type) {
  condition <- switch(type,
    TEXT = {
      max_bytes <- .mobile_text_limit[[name]] * if (name == "geometry_json") 1 else 4
      sprintf(paste0("typeof(%1$s)='text' AND length(cast(%1$s AS BLOB))<=%2$d ",
                     "AND instr(%1$s,char(0))=0 AND substr(%1$s,1,1)<>char(65279)"),
              name, max_bytes)
    },
    INTEGER = sprintf("typeof(%1$s)='integer' AND %1$s BETWEEN 0 AND 2147483647", name),
    REAL = sprintf("typeof(%s)='real'", name),
    BLOB = "typeof(png)='blob' AND length(png) BETWEEN 57 AND 4194304"
  )
  if (name %in% .mobile_nullable) {
    condition <- paste0(name, " IS NULL OR (", condition, ")")
  }
  paste0("(", condition, ")")
}

.mobile_check_sizes <- function(con) {
  text_bytes <- 0
  for (table in names(.mobile_columns)) {
    cols <- .mobile_columns[[table]]
    from <- paste("FROM", table, "NOT INDEXED")
    query <- function(sql) DBI::dbGetQuery(con, sql)[[1]]
    n <- query(paste("SELECT count(*)", from))
    .mobile_require(n <= .mobile_row_limit[[table]], "MOBILE_LIMIT")
    checks <- mapply(.mobile_column_check, names(cols), cols, USE.NAMES = FALSE)
    invalid <- paste0("SELECT 1 ", from, " WHERE NOT (",
                      paste(checks, collapse = " AND "), ") LIMIT 1")
    .mobile_require(!length(query(invalid)))
    # Bound total text before materialising any tables. Preview bytes are
    # streamed separately and never returned.
    lengths <- sprintf("coalesce(length(cast(%s AS BLOB)),0)", names(cols)[cols == "TEXT"])
    bytes <- paste0("SELECT coalesce(sum(", paste(lengths, collapse = "+"), "),0) ", from)
    text_bytes <- text_bytes + as.numeric(query(bytes))
    .mobile_require(text_bytes <= 64 * 1024^2, "MOBILE_LIMIT")
  }
}

.mobile_table <- function(con, table) {
  columns <- setdiff(names(.mobile_columns[[table]]), "png")
  sql <- sprintf("SELECT %s FROM %s NOT INDEXED", paste(columns, collapse = ","), table)
  out <- DBI::dbGetQuery(con, sql)
  for (key in intersect(columns, names(.mobile_text_limit))) {
    values <- out[[key]]
    values <- values[!is.na(values)]
    .mobile_require(all(validUTF8(values)) &&
      all(nchar(values) <= .mobile_text_limit[[key]]) &&
      (key == "value" || all(nzchar(values))))
  }
  out
}

.mobile_metadata <- function(meta) {
  .mobile_require(!anyDuplicated(meta$key))
  values <- stats::setNames(meta$value, meta$key)
  expected <- c(contract = "annotatr-mobile-v1", coordinate_schema = .coordinate_schema,
                coordinate_level = "0", unlist(.coordinate_convention()))
  .mobile_require(all(values[names(expected)] == expected) &&
    "annotatR_version" %in% names(values) && nzchar(values[["annotatR_version"]]))
  if ("transfer_id" %in% names(values)) {
    .mobile_require(grepl("^[0-9a-f]{32}\\z", values[["transfer_id"]], perl = TRUE))
  }
  if ("export_scope" %in% names(values)) {
    .mobile_require(values[["export_scope"]] %in% c("all", "current", "complete", "flagged"))
  }
  values
}

# Link by parent row number plus one character field. This avoids delimiter
# collisions in arbitrary layer and class names and preserves sparse ordinals.
.mobile_order <- function(images, layers, labels, rois) {
  .mobile_require(nrow(images) > 0L && !anyDuplicated(images$entry_id) &&
    !anyDuplicated(images$queue_position) && all(images$queue_position > 0L) &&
    all(is.na(images$status) | images$status %in% .session_statuses) &&
    all(images$width > 0L & images$height > 0L & images$n_bands > 0L))
  .mobile_require(all(layers$visible %in% 0:1) && all(layers$locked %in% 0:1) &&
    all(layers$pattern %in% c("solid", "hatched", "outline")) &&
    all(layers$fill_alpha >= 0 & layers$fill_alpha <= 1) &&
    all(layers$stroke_width >= 0 & layers$stroke_width <= 4096))
  .mobile_require(all(grepl("^#[0-9a-fA-F]{6}\\z", labels$colour, perl = TRUE)))
  .mobile_require(all(rois$review_status %in% .review_states) &&
    all(rois$locked %in% 0:1) && all(rois$geometry_fidelity %in% c("exact", "approximated")))

  image_index <- function(x, limit) {
    i <- match(x$entry_id, images$entry_id)
    .mobile_require(!anyNA(i))
    .mobile_require(all(tabulate(i) <= limit), "MOBILE_LIMIT")
    i
  }
  sort_rows <- function(x, parent, position) {
    .mobile_require(!anyNA(parent) && all(position > 0L) &&
      !anyDuplicated(paste(parent, position)))
    out <- x[order(parent, position), , drop = FALSE]
    rownames(out) <- NULL
    out
  }
  images <- images[order(images$queue_position), , drop = FALSE]
  rownames(images) <- NULL
  layers <- sort_rows(layers, image_index(layers, 512L), layers$layer_order)
  layer_keys <- paste(match(layers$entry_id, images$entry_id), layers$layer)
  .mobile_require(!anyDuplicated(layer_keys))
  label_parent <- match(paste(image_index(labels, 4096L), labels$layer), layer_keys)
  label_keys <- paste(label_parent, labels$label)
  .mobile_require(!anyDuplicated(label_keys))
  labels <- sort_rows(labels, label_parent, labels$label_order)
  roi_image <- image_index(rois, 10000L)
  roi_parent <- match(paste(roi_image, rois$layer), layer_keys)
  .mobile_require(!anyDuplicated(paste(roi_image, rois$roi_id)) &&
    all(paste(roi_parent, rois$label) %in% label_keys))
  if (nrow(rois)) {
    sizes <- nchar(rois$geometry_json, type = "bytes")
    sizes[is.na(sizes)] <- 0L
    .mobile_require(all(rowsum(as.numeric(sizes), roi_image) <= 8 * 1024^2), "MOBILE_LIMIT")
  }
  rois <- sort_rows(rois, roi_parent, rois$roi_order)
  list(images = images, layers = layers, labels = labels, rois = rois)
}

.mobile_sfg <- function(json) {
  if (is.na(json)) return(NULL)
  check <- function(ok) .mobile_require(ok, "MOBILE_GEOMETRY")
  # GeoJSON here consists of a single object and at most four nested
  # arrays. Reject excessive nesting and container counts before parsing.
  bytes <- as.integer(charToRaw(json))
  check(sum(bytes == 123L) == 1L && sum(bytes == 125L) == 1L &&
    sum(bytes == 34L) == 6L && !any(bytes == 92L) &&
    length(gregexpr('"[a-zA-Z]+"', json, perl = TRUE)[[1]]) == 3L)
  marks <- bytes[bytes == 91L | bytes == 93L]
  check(length(marks) <= 500000L)
  depth <- cumsum(ifelse(marks == 91L, 1L, -1L))
  check(all(depth >= 0L & depth <= 4L))
  # parse_json takes literal JSON only. fromJSON may dereference a path.
  g <- jsonlite::parse_json(json, simplifyVector = FALSE)
  check(is.list(g) && length(g) == 2L && setequal(names(g), c("type", "coordinates")) &&
          .is_string(g[["type"]]))
  coords <- g[["coordinates"]]
  dimensions <- NULL
  array_of <- function(x, min = 1L) {
    check(is.list(x) && is.null(names(x)) && length(x) >= min)
  }
  point <- function(x) {
    array_of(x, 2L)
    if (is.null(dimensions)) dimensions <<- length(x)
    check(length(x) == dimensions && dimensions <= 3L &&
            all(vapply(x, is.numeric, logical(1))))
    p <- as.numeric(unlist(x, use.names = FALSE))
    check(all(is.finite(p) & abs(p) <= 2147483647))
    p
  }
  line <- function(x, min = 2L) {
    array_of(x, min)
    check(length(x[[1]]) %in% 2:3)
    t(vapply(x, point, numeric(length(x[[1]]))))
  }
  rings <- function(x) {
    array_of(x)
    lapply(x, function(ring) {
      m <- line(ring, 4L)
      check(identical(m[1L, ], m[nrow(m), ]))
      m
    })
  }
  array_of(coords)
  switch(g[["type"]],
    Point = sf::st_point(point(coords)),
    MultiPoint = sf::st_multipoint(line(coords, 1L)),
    LineString = sf::st_linestring(line(coords)),
    MultiLineString = sf::st_multilinestring(lapply(coords, line)),
    Polygon = sf::st_polygon(rings(coords)),
    MultiPolygon = sf::st_multipolygon(lapply(coords, rings)),
    check(FALSE)
  )
}

.mobile_geometries <- function(json) {
  tryCatch({
    result <- lapply(json, .mobile_sfg)
    # Reject invalid topology without silently repairing or reordering rings.
    for (dim in c("XY", "XYZ")) {
      group <- result[vapply(result, inherits, logical(1), what = dim)]
      if (length(group)) {
        valid <- sf::st_is_valid(sf::st_sfc(group), NA_on_exception = TRUE)
        .mobile_require(all(valid), "MOBILE_GEOMETRY")
      }
    }
    result
  }, error = function(e) .mobile_require(FALSE, "MOBILE_GEOMETRY"))
}

# Validate the PNG envelope and chunk checksums without decompressing or
# displaying untrusted pixels. No other image or executable format is opened.
.mobile_png_digest <- function(bytes, width, height) {
  check <- function(ok) .mobile_require(ok, "MOBILE_PREVIEW")
  uint <- function(i) sum(as.numeric(bytes[i + 0:3]) * 256^(3:0))
  check(is.raw(bytes) && identical(bytes[1:8], as.raw(c(137, 80, 78, 71, 13, 10, 26, 10))) &&
    width > 0 && width <= 768 && height > 0 && height <= 768 &&
    uint(9L) == 13L && identical(bytes[13:16], charToRaw("IHDR")) &&
    uint(17L) == width && uint(21L) == height &&
    all(bytes[27:28] == as.raw(0)) && as.integer(bytes[29L]) <= 1L)
  i <- 9L
  pixels <- FALSE
  for (chunk in seq_len(4096L)) {
    check(i + 11L <= length(bytes))
    size <- uint(i)
    end <- i + size + 11L
    check(end <= length(bytes))
    type <- bytes[i + 4:7]
    check(!identical(type, charToRaw("acTL")) &&
      (i == 9L || !identical(type, charToRaw("IHDR"))))
    crc <- digest::digest(bytes[(i + 4L):(end - 4L)], "crc32", serialize = FALSE)
    check(identical(crc, paste(as.character(bytes[(end - 3L):end]), collapse = "")))
    if (identical(type, charToRaw("IDAT")) && size > 0) pixels <- TRUE
    if (identical(type, charToRaw("IEND"))) {
      check(pixels && size == 0L && end == length(bytes))
      return(.sha256_bytes(bytes))
    }
    i <- end + 1L
  }
  check(FALSE)
}

.mobile_previews <- function(con, ids) {
  previews <- .mobile_table(con, "previews")
  parent <- match(previews$entry_id, ids)
  .mobile_require(!anyNA(parent) && !anyDuplicated(parent))
  previews$digest <- character(nrow(previews))
  if (!nrow(previews)) return(previews)
  cursor <- DBI::dbSendQuery(con, "SELECT entry_id,png FROM previews NOT INDEXED")
  on.exit(DBI::dbClearResult(cursor))
  for (i in seq_len(nrow(previews))) {
    row <- DBI::dbFetch(cursor, n = 1L)
    .mobile_require(identical(row$entry_id, previews$entry_id[i]))
    previews$digest[i] <- .mobile_png_digest(row$png[[1]], previews$width[i], previews$height[i])
  }
  previews <- previews[order(parent), , drop = FALSE]
  rownames(previews) <- NULL
  previews
}

.mobile_read_snapshot <- function(path) {
  con <- DBI::dbConnect(RSQLite::SQLite(), path, flags = RSQLite::SQLITE_RO,
                        loadable.extensions = FALSE, synchronous = NULL, bigint = "numeric")
  on.exit(DBI::dbDisconnect(con))
  DBI::dbExecute(con, "PRAGMA trusted_schema=OFF")
  DBI::dbExecute(con, "PRAGMA query_only=ON")
  DBI::dbExecute(con, "PRAGMA ignore_check_constraints=ON")
  DBI::dbBegin(con)
  on.exit(DBI::dbRollback(con), add = TRUE, after = FALSE)
  .mobile_check_schema(con)
  .mobile_check_sizes(con)
  metadata <- .mobile_metadata(.mobile_table(con, "metadata"))
  out <- .mobile_order(.mobile_table(con, "images"), .mobile_table(con, "layers"),
                       .mobile_table(con, "labels"), .mobile_table(con, "rois"))
  out$rois$geometry <- .mobile_geometries(out$rois$geometry_json)
  out$previews <- .mobile_previews(con, out$images$entry_id)
  key <- if ("transfer_id" %in% names(metadata)) metadata[["transfer_id"]]
  structure(c(list(metadata = metadata, transfer_id = key), out), class = "annot_mobile")
}

#' Read a mobile annotation snapshot
#'
#' Inspect one closed `annotatr-mobile-v1` SQLite file without changing it or
#' applying annotations to a project. Reading also works for older snapshots
#' and standalone mobile queues without a transfer identifier.
#'
#' @param path Path to a regular, closed SQLite database.
#' @param call The calling environment, for error reporting.
#'
#' @details
#' Requires **DBI** and **RSQLite**. The reader checks the six tables, their
#' relationships, the pixel convention, review states and geometry. It
#' checks PNG headers, dimensions and chunk checksums without decoding pixels.
#' Text and identifiers from a snapshot remain untrusted data.
#'
#' Limits include 1 GiB per database, 20,000 images, 500,000 ROIs and 64 MiB
#' of text in total. Each image may contain up to 512 layers, 4,096 classes,
#' 10,000 ROIs and 8 MiB of geometry. One geometry is limited to 2 MiB.
#'
#' @return An `annot_mobile` list containing `metadata` (named character),
#'   `transfer_id` (a string or `NULL`), and the ordered data frames `images`,
#'   `layers`, `labels`, `rois` and `previews`. The `rois` table retains
#'   `geometry_json` and adds a `geometry` list of `sf` simple features in
#'   level-zero pixels, with `NULL` for an empty geometry. The `previews`
#'   table returns each entry ID, width, height and SHA-256 `digest` only.
#' @seealso [at_export_mobile()]
#' @export
#' @examplesIf requireNamespace("DBI", quietly = TRUE) && requireNamespace("RSQLite", quietly = TRUE)
#' f <- tempfile(fileext = ".sqlite")
#' at_export_mobile(at_project(at_example_image("cube")), f)
#' at_read_mobile(f)$images
#' unlink(f)
at_read_mobile <- function(path, call = rlang::caller_env()) {
  if (!requireNamespace("DBI", quietly = TRUE) || !requireNamespace("RSQLite", quietly = TRUE)) {
    .at_abort("Install {.pkg DBI} and {.pkg RSQLite} to read mobile snapshots.",
              class = "dependency", code = "MISSING_PACKAGE", call = call)
  }
  path <- .mobile_check_file(path, call)
  tryCatch(.mobile_read_snapshot(path), error = function(e) {
    if (inherits(e, "at_error")) rlang::cnd_signal(e)
    .mobile_require(FALSE, "MOBILE_SCHEMA")
  })
}
