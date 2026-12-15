# Use a rating grid in a session

Stores the grid with the session and makes its layers the template for
every image. Projects already opened gain missing layers and labels and
take the grid's styles; no ROI is removed.

## Usage

``` r
at_session_grid(session, grid)
```

## Arguments

- session:

  An
  [annot_session](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md).

- grid:

  An
  [`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md).

## Value

The session.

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
[`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md)

## Examples

``` r
sess <- at_session(rep(at_example_path("cube"), 2))
sess <- at_session_grid(sess, at_grid_burn())
at_session_grid(sess)
#> <annot_grid> Burn depth, version 1
#>   Object of interest [object]: 6 labels
#>   Burn areas (ROI) [clinical]: 6 labels
#>   Technical aspects [technical]: 9 labels
#>   feedback: 4 questions; clinical context: on
```
