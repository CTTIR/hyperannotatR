# Write a rating grid to JSON or XLSX

Write a rating grid to JSON or XLSX

## Usage

``` r
at_grid_write(grid, path, format = NULL, call = rlang::caller_env())
```

## Arguments

- grid:

  An
  [`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md).

- path:

  Output file; the format follows the extension (`.json` or `.xlsx`)
  unless `format` is given.

- format:

  `NULL`, `"json"` or `"xlsx"`.

- call:

  The calling environment, for error reporting.

## Value

`path`, invisibly.

## Details

The XLSX file has four sheets: `labels` (one row per label, as
[`at_grid_table()`](https://cttir.github.io/hyperannotatR/reference/at_grid_table.md)),
`feedback` (one row per answer option), `context` (one row per clinical
context item) and `grid` (name, version, clinical context and
provenance). It can be edited in a spreadsheet and read back with
[`at_grid_read()`](https://cttir.github.io/hyperannotatR/reference/at_grid_read.md).
XLSX needs the `openxlsx` package.

## See also

Other grids:
[`at_feedback()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md),
[`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md),
[`at_grid_burn()`](https://cttir.github.io/hyperannotatR/reference/at_grid_burn.md),
[`at_grid_catalogue()`](https://cttir.github.io/hyperannotatR/reference/at_grid_catalogue.md),
[`at_grid_context_item()`](https://cttir.github.io/hyperannotatR/reference/at_grid_context_item.md),
[`at_grid_dir_save()`](https://cttir.github.io/hyperannotatR/reference/at_grid_dir_save.md),
[`at_grid_feedback_default()`](https://cttir.github.io/hyperannotatR/reference/at_grid_feedback_default.md),
[`at_grid_import()`](https://cttir.github.io/hyperannotatR/reference/at_grid_import.md),
[`at_grid_layer()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layer.md),
[`at_grid_layers()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layers.md),
[`at_grid_question()`](https://cttir.github.io/hyperannotatR/reference/at_grid_question.md),
[`at_grid_read()`](https://cttir.github.io/hyperannotatR/reference/at_grid_read.md),
[`at_grid_table()`](https://cttir.github.io/hyperannotatR/reference/at_grid_table.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md),
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
path <- tempfile(fileext = ".json")
at_grid_write(at_grid_burn(), path)
at_grid_read(path)
#> <annot_grid> Burn depth, version 1
#>   Object of interest [object]: 6 labels
#>   Burn areas (ROI) [clinical]: 6 labels
#>   Technical aspects [technical]: 9 labels
#>   feedback: 4 questions; clinical context: on
unlink(path)
```
