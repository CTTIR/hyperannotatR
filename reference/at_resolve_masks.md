# Resolve repeated binary annotations on one registered grid

Declare the policy before comparing with reference spectra. Reviewers
can mark unknown pixels with `NA`. For a union, one positive vote
suffices. For an intersection, one negative vote suffices. Otherwise an
unknown vote leaves an incomplete decision unknown. A selected layer
keeps its own missing pixels. No resizing or registration occurs.

## Usage

``` r
at_resolve_masks(layers, grid, policy = NULL, layer = NULL)
```

## Arguments

- layers:

  Named list of logical matrices for one grid, in display order. Each
  name identifies one annotation layer.

- grid:

  Named character vector in layer order. Supply the verified acquisition
  and grid identifier for each mask, including its transform and
  orientation. Equal identifiers are a caller assertion.

- policy:

  Choose `"select"`, `"union"` or `"intersection"` for repeated views of
  one class. For mutually exclusive classes from one annotator,
  `"exclusive"` keeps membership in the named class only where every
  other class is absent. Shared positives are excluded from all classes.

- layer:

  Exact layer name for `"select"` or `"exclusive"` only.

## Value

A list with `mask`, observed vote count `support`, `disagree`, `overlap`
(at least two positives, unknown if incomplete and unproven), input
`layers`, `grid`, `policy`, `layer` and named SHA-256 digests of the
serialized input matrices. Disagreement is true if both values occur and
unknown if fewer than two votes are present.

## Examples

``` r
x <- list(primary = matrix(c(TRUE, FALSE), 1),
          review = matrix(c(TRUE, NA), 1))
id <- c(primary = "scan42-display", review = "scan42-display")
at_resolve_masks(x, id, "select", "review")$mask
#>      [,1] [,2]
#> [1,] TRUE   NA
```
