test_that("mask coverage keeps unmatched labels, empty masks and unresolved decisions", {
  x <- list(vessel = matrix(c(TRUE, TRUE, FALSE), 1),
            tissue = matrix(c(TRUE, FALSE, FALSE), 1),
            organ = matrix(c(FALSE, FALSE, TRUE), 1))
  g <- c(vessel = "s", tissue = "s", organ = "s")
  ref <- c(other = 1, organ = 1)
  a <- at_compare_mask_counts(x, g, ref, "exclusive")
  expect_identical(a$label, c(names(x), "other"))
  expect_identical(a$status, c("missing_reference", "empty_without_reference",
                               "count_match", "missing_mask"))
  expect_equal(a$original, c(2, 1, 1, NA))
  expect_equal(a$retained, c(1, 0, 1, NA))
  expect_equal(a$reference, c(NA, NA, 1, 1))
  expect_true(all(a$grid == "s"))
  expect_true(all(nchar(a$sha256[1:3]) == 64L))
  expect_true(is.na(a$sha256[4]))
  b <- at_compare_mask_counts(x, g, c(organ = 2, tissue = 0), "full")
  expect_identical(b$status, c("missing_reference", "count_mismatch", "count_mismatch"))
  expect_equal(b$original, b$retained)
  x$vessel[3] <- NA
  u <- at_compare_mask_counts(x, g, c(organ = 1), "exclusive")
  expect_identical(u$status, c("missing_reference", "empty_without_reference", "unresolved"))
  expect_equal(u$unknown, c(0, 0, 1))
  x$tissue[] <- NA
  n <- at_compare_mask_counts(x, g, numeric(), "full")
  expect_equal(n$status[2], "missing_reference")
  expect_equal(n$unknown[2], 3)
})

test_that("inventories require one grid, exact keys and integer counts", {
  z <- list(a = matrix(TRUE), b = matrix(FALSE))
  g <- c(a = "s", b = "s")
  expect_error(at_compare_mask_counts(z, g, numeric()), class = "at_validation_error")
  expect_error(at_compare_mask_counts(z, g, c(a = 1), "f"), class = "at_validation_error")
  for (r in list(1, c(a = -1), c(a = NA_real_), c(a = Inf), c(a = 0.1),
                 c(a = 1, a = 0), matrix(1), c(" " = 2), factor("a"), list(a = 1))) {
    expect_error(at_compare_mask_counts(z, g, r, "full"), class = "at_validation_error")
  }
  expect_error(at_compare_mask_counts(z, c(a = "s", b = "x"), c(a = 1), "full"),
               class = "at_validation_error")
  expect_identical(at_compare_mask_counts(z, g, c(b = 0), "full")$status,
                   c("missing_reference", "empty"))
})
