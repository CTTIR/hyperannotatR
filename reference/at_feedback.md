# Feedback and clinical context reveals recorded in a session

`at_feedback()` returns the structured feedback raters saved when
flagging images; `at_context_log()` returns when raters revealed
clinical context.

## Usage

``` r
at_feedback(session)

at_context_log(session)
```

## Arguments

- session:

  An
  [annot_session](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md).

## Value

A tibble. For feedback: `entry_id`, `image`, `rater`, `recorded_at` (ISO
8601, UTC), `grid_version`, `answers` (JSON object of question id to
chosen options) and `note`. For the context log: `entry_id`, `image`,
`rater`, `item` (the context item revealed), `revealed_at`.

## See also

Other grids:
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
[`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md),
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
sess <- at_session(at_example_path("cube"))
at_feedback(sess)
#> # A tibble: 0 × 8
#> # ℹ 8 variables: entry_id <chr>, image <chr>, rater <chr>, recorded_at <chr>,
#> #   grid_version <int>, answers <chr>, note <chr>, attachments <chr>
at_context_log(sess)
#> # A tibble: 0 × 5
#> # ℹ 5 variables: entry_id <chr>, image <chr>, rater <chr>, item <chr>,
#> #   revealed_at <chr>
```
