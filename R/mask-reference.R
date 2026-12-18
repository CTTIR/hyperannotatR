#' Compare registered label areas with a reference table
#'
#' Audit one annotator on one acquisition at a time. A missing row is
#' explained by an empty region only when the chosen mask policy leaves
#' no positives and no unknown pixels. A count match requires complete
#' membership. It does not establish agreement of locations or spectra.
#'
#' @param layers,grid Registered class masks and their verified grid IDs
#'   as in [at_resolve_masks()]. Use one mask per class.
#' @param reference Named numeric vector of non-negative integer pixel
#'   counts from this acquisition and annotator, keyed by exact label.
#'   Use `numeric()` for an empty table.
#' @param policy Required. Use `"full"` for original masks or `"exclusive"`
#'   to exclude pixels assigned to a second class by this annotator.
#'   Choose according to the study protocol before examining agreement.
#' @return A data frame with one row per mask followed by any additional
#'   reference labels. Counts of positive pixels before and after the
#'   policy are `original` and `retained`. `unknown` counts unresolved
#'   pixels after applying the policy. `status` distinguishes `count_match`,
#'   `count_mismatch`, `missing_mask`, `missing_reference`, `unresolved`,
#'   `empty` and `empty_without_reference`. An absent reference takes
#'   precedence over unresolved membership. The original mask SHA-256,
#'   grid and policy accompany the counts.
#' @examples
#' x <- list(a = matrix(c(TRUE, TRUE), 1), b = matrix(c(TRUE, FALSE), 1))
#' id <- c(a = "scan42", b = "scan42")
#' at_compare_mask_counts(x, id, c(a = 1), "exclusive")
#' @export
at_compare_mask_counts <- function(layers, grid, reference, policy = NULL) {
  if (!identical(policy, "full") && !identical(policy, "exclusive")) {
    .at_fail("Choose full or exclusive.", code = "MASK_POLICY_REQUIRED")
  }
  keys <- names(reference)
  if (!is.numeric(reference) || is.object(reference) || !is.null(dim(reference)) ||
      (length(reference) > 0L && is.null(keys)) || anyNA(keys) ||
      anyDuplicated(keys) || any(!nzchar(trimws(keys))) ||
      any(!is.finite(reference)) || any(reference < 0) ||
      any(reference > 2^53 - 1) || any(reference != floor(reference))) {
    .at_fail("Supply a named vector of exact pixel counts.", code = "MASK_INPUT_INVALID")
  }
  resolved <- at_resolve_masks(layers, grid, "union")
  ids <- names(layers)
  labels <- c(ids, setdiff(keys, ids))
  ref <- unname(reference[match(labels, keys)])
  original <- retained <- unknown <- rep(NA_real_, length(labels))
  state <- rep("missing_mask", length(labels))
  for (i in seq_along(ids)) {
    m <- layers[[i]]
    original[i] <- sum(m, na.rm = TRUE)
    if (policy == "exclusive") {
      for (other in setdiff(ids, ids[i])) m <- m & !layers[[other]]
    }
    retained[i] <- sum(m, na.rm = TRUE)
    unknown[i] <- sum(is.na(m))
    state[i] <- if (is.na(ref[i])) {
      if (retained[i] == 0 && unknown[i] == 0) "empty_without_reference" else "missing_reference"
    } else if (unknown[i] > 0) {
      "unresolved"
    } else if (ref[i] != retained[i]) {
      "count_mismatch"
    } else if (ref[i] == 0) {
      "empty"
    } else {
      "count_match"
    }
  }
  data.frame(label = labels, original = original, retained = retained,
             unknown = unknown, reference = ref, status = state,
             grid = resolved$grid, policy = policy,
             sha256 = unname(resolved$sha256[labels]), row.names = NULL)
}
