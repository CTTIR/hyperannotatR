#' Resolve repeated binary annotations on one registered grid
#'
#' Declare the policy before comparing with reference spectra. Reviewers
#' can mark unknown pixels with `NA`. For a union, one positive vote suffices.
#' For an intersection, one negative vote suffices. Otherwise an unknown
#' vote leaves an incomplete decision unknown. A selected layer keeps its
#' own missing pixels. No resizing or registration occurs.
#'
#' @param layers Named list of logical matrices for one grid, in display
#'   order. Each name identifies one annotation layer.
#' @param grid Named character vector in layer order. Supply the verified
#'   acquisition and grid identifier for each mask, including its transform
#'   and orientation. Equal identifiers are a caller assertion.
#' @param policy Choose `"select"`, `"union"` or `"intersection"` for repeated
#'   views of one class. For mutually exclusive classes from one annotator,
#'   `"exclusive"` keeps membership in the named class only where every
#'   other class is absent. Shared positives are excluded from all classes.
#' @param layer Exact layer name for `"select"` or `"exclusive"` only.
#' @return A list with `mask`, observed vote count `support`, `disagree`,
#'   `overlap` (at least two positives, unknown if incomplete and unproven),
#'   input `layers`, `grid`, `policy`, `layer` and named SHA-256 digests of
#'   the serialized input matrices. Disagreement is true if both values
#'   occur and unknown if fewer than two votes are present.
#' @examples
#' x <- list(primary = matrix(c(TRUE, FALSE), 1),
#'           review = matrix(c(TRUE, NA), 1))
#' id <- c(primary = "scan42-display", review = "scan42-display")
#' at_resolve_masks(x, id, "select", "review")$mask
#' @export
at_resolve_masks <- function(layers, grid, policy = NULL, layer = NULL) {
  invalid <- function(msg) .at_fail(msg, code = "MASK_INPUT_INVALID")
  ids <- names(layers)
  if (!is.list(layers) || is.object(layers) || !length(layers) ||
      !is.null(dim(layers)) || is.null(ids) || anyNA(ids) ||
      any(!nzchar(trimws(ids))) || anyDuplicated(ids)) {
    invalid("Supply a list with unique layer names.")
  }
  if (!is.character(grid) || !is.null(dim(grid)) ||
      !identical(names(grid), ids) || anyNA(grid) ||
      length(unique(grid)) != 1L || !nzchar(trimws(grid[[1L]]))) {
    invalid("Declare the same verified grid for each layer in order.")
  }
  shape <- dim(layers[[1L]])
  ok <- function(x) {
    is.matrix(x) && is.logical(x) && !is.object(x) && length(x) > 0L &&
      identical(dim(x), shape) &&
      identical(dimnames(x), dimnames(layers[[1L]]))
  }
  if (!all(vapply(layers, ok, logical(1)))) {
    invalid("Use nonempty logical matrices with identical grids.")
  }
  if (is.null(policy)) {
    .at_fail("Choose a mask policy.", code = "MASK_POLICY_REQUIRED")
  }
  scalar <- function(x) {
    is.character(x) && is.null(dim(x)) && length(x) == 1L && !is.na(x)
  }
  choices <- c("select", "union", "intersection", "exclusive")
  if (!scalar(policy) || !policy %in% choices) {
    invalid("Choose select, union, intersection or exclusive.")
  }
  if (policy %in% c("select", "exclusive")) {
    if (!scalar(layer) || !layer %in% ids) invalid("Name one exact layer.")
    mask <- layers[[layer]]
    if (policy == "exclusive") {
      for (other in setdiff(ids, layer)) mask <- mask & !layers[[other]]
    }
  } else {
    if (!is.null(layer)) invalid("This policy takes no layer name.")
    mask <- if (policy == "union") Reduce(`|`, layers) else Reduce(`&`, layers)
  }
  support <- positive <- matrix(0L, shape[1L], shape[2L],
                                dimnames = dimnames(layers[[1L]]))
  for (x in layers) {
    support <- support + !is.na(x)
    positive <- positive + (!is.na(x) & x)
  }
  disagree <- positive > 0L & positive < support
  disagree[support < 2L] <- NA
  overlap <- positive > 1L
  overlap[!overlap & support < length(layers)] <- NA
  sha <- vapply(layers, digest::digest, character(1), algo = "sha256",
                serializeVersion = 2L)
  list(mask = mask, support = support, disagree = disagree,
       overlap = overlap, layers = layers,
       grid = grid[[1L]], policy = policy, layer = layer, sha256 = sha)
}
