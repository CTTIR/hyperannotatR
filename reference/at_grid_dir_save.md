# Save and load grid versions in a shared folder

Several app instances (one per rater) can share one rating grid through
a folder they can all write: each saved version is a file
`grid-v<version>.json`, and the newest is current.

## Usage

``` r
at_grid_dir_save(dir, grid)

at_grid_dir_load(dir)
```

## Arguments

- dir:

  The shared folder.

- grid:

  An
  [`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md)
  to save. Its version must be newer than the newest in `dir`.

## Value

`at_grid_dir_save()`: the path written, invisibly. `at_grid_dir_load()`:
the newest grid, or `NULL` when there is none.

## See also

Other grids:
[`at_feedback()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md),
[`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md),
[`at_grid_burn()`](https://cttir.github.io/hyperannotatR/reference/at_grid_burn.md),
[`at_grid_catalogue()`](https://cttir.github.io/hyperannotatR/reference/at_grid_catalogue.md),
[`at_grid_context_item()`](https://cttir.github.io/hyperannotatR/reference/at_grid_context_item.md),
[`at_grid_feedback_default()`](https://cttir.github.io/hyperannotatR/reference/at_grid_feedback_default.md),
[`at_grid_import()`](https://cttir.github.io/hyperannotatR/reference/at_grid_import.md),
[`at_grid_layer()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layer.md),
[`at_grid_layers()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layers.md),
[`at_grid_question()`](https://cttir.github.io/hyperannotatR/reference/at_grid_question.md),
[`at_grid_read()`](https://cttir.github.io/hyperannotatR/reference/at_grid_read.md),
[`at_grid_table()`](https://cttir.github.io/hyperannotatR/reference/at_grid_table.md),
[`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md),
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
dir <- tempfile()
at_grid_dir_save(dir, at_grid_burn())
at_grid_dir_load(dir)$version
#> [1] 1
unlink(dir, recursive = TRUE)
```
