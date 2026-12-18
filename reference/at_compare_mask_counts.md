# Compare registered label areas with a reference table

Audit one annotator on one acquisition at a time. A missing row is
explained by an empty region only when the chosen mask policy leaves no
positives and no unknown pixels. A count match requires complete
membership. It does not establish agreement of locations or spectra.

## Usage

``` r
at_compare_mask_counts(layers, grid, reference, policy = NULL)
```

## Arguments

- layers, grid:

  Registered class masks and their verified grid IDs as in
  [`at_resolve_masks()`](https://cttir.github.io/hyperannotatR/reference/at_resolve_masks.md).
  Use one mask per class.

- reference:

  Named numeric vector of non-negative integer pixel counts from this
  acquisition and annotator, keyed by exact label. Use
  [`numeric()`](https://rdrr.io/r/base/numeric.html) for an empty table.

- policy:

  Required. Use `"full"` for original masks or `"exclusive"` to exclude
  pixels assigned to a second class by this annotator. Choose according
  to the study protocol before examining agreement.

## Value

A data frame with one row per mask followed by any additional reference
labels. Counts of positive pixels before and after the policy are
`original` and `retained`. `unknown` counts unresolved pixels after
applying the policy. `status` distinguishes `count_match`,
`count_mismatch`, `missing_mask`, `missing_reference`, `unresolved`,
`empty` and `empty_without_reference`. An absent reference takes
precedence over unresolved membership. The original mask SHA-256, grid
and policy accompany the counts.

## Examples

``` r
x <- list(a = matrix(c(TRUE, TRUE), 1), b = matrix(c(TRUE, FALSE), 1))
id <- c(a = "scan42", b = "scan42")
at_compare_mask_counts(x, id, c(a = 1), "exclusive")
#>   label original retained unknown reference                  status   grid
#> 1     a        2        1       0         1             count_match scan42
#> 2     b        1        0       0        NA empty_without_reference scan42
#>      policy                                                           sha256
#> 1 exclusive f3dd50daa7ed931f4b6cc5e8121f87c2dee88df4d4b302b6299e3bb505186d03
#> 2 exclusive 3f50c70de6cc949dcf09f86a2cd3f8f42e2d9978eab7ce53c10875173b33de81
```
