# Turn a rating grid into annotation layers

Object layers become outlines drawn first (below everything else),
clinical layers filled layers, and technical layers hatched layers with
a dashed outline drawn on top. Each layer records its dimension in its
metadata.

## Usage

``` r
at_grid_layers(grid)
```

## Arguments

- grid:

  An
  [`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md).

## Value

A list of
[annot_layer](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md)
objects, usable as `layers` of
[`at_session()`](https://cttir.github.io/hyperannotatR/reference/at_session.md)
or
[`at_annotate()`](https://cttir.github.io/hyperannotatR/reference/at_annotate.md).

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
[`at_grid_question()`](https://cttir.github.io/hyperannotatR/reference/at_grid_question.md),
[`at_grid_read()`](https://cttir.github.io/hyperannotatR/reference/at_grid_read.md),
[`at_grid_table()`](https://cttir.github.io/hyperannotatR/reference/at_grid_table.md),
[`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md),
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
vapply(at_grid_layers(at_grid_burn()), `[[`, "", "name")
#> [1] "Object of interest" "Burn areas (ROI)"   "Technical aspects" 
```
