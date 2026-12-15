# Define a clinical context item

One kind of clinical context raters may reveal per image, such as the
time after admission or the outcome. Each item gets its own button in
the app; every reveal is recorded with rater, item and time.

## Usage

``` r
at_grid_context_item(
  id,
  label = id,
  confirm = FALSE,
  call = rlang::caller_env()
)
```

## Arguments

- id:

  Single string; the item's key in the session's context data (see
  [`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md)).

- label:

  The button and heading text; defaults to `id`.

- confirm:

  Logical; whether the rater must confirm before the item is shown (for
  information that unblinds, such as the outcome).

- call:

  The calling environment, for error reporting.

## Value

A list of class `annot_grid_context_item`.

## See also

Other grids:
[`at_feedback()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md),
[`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md),
[`at_grid_burn()`](https://cttir.github.io/hyperannotatR/reference/at_grid_burn.md),
[`at_grid_catalogue()`](https://cttir.github.io/hyperannotatR/reference/at_grid_catalogue.md),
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
at_grid_context_item("outcome", "Outcome (unblinds)", confirm = TRUE)
#> $id
#> [1] "outcome"
#> 
#> $label
#> [1] "Outcome (unblinds)"
#> 
#> $confirm
#> [1] TRUE
#> 
#> attr(,"class")
#> [1] "annot_grid_context_item"
```
