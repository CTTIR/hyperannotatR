# Define one layer of a rating grid

Define one layer of a rating grid

## Usage

``` r
at_grid_layer(
  name,
  labels = character(),
  kind = c("clinical", "technical", "object"),
  colours = NULL,
  within = NULL,
  call = rlang::caller_env()
)
```

## Arguments

- name:

  Single string; the layer name, unique within the grid.

- labels:

  Character vector of label names (the layer's vocabulary).

- kind:

  `"clinical"` (drawn as filled areas), `"technical"` (drawn hatched
  with a dashed outline, on top of clinical layers) or `"object"` (the
  object of interest, such as the body region, drawn as an outline below
  the others; see
  [`at_grid_catalogue()`](https://cttir.github.io/hyperannotatR/reference/at_grid_catalogue.md)
  for standard labels).

- colours:

  `NULL`, or a character vector of colours, one per label or named by
  label. Missing colours are filled from a palette for the kind.

- within:

  `NULL`, or a single string `"layer > label"` naming the region inside
  which this layer is meant to be drawn (documentation for raters;
  recorded with the grid).

- call:

  The calling environment, for error reporting.

## Value

A list of class `annot_grid_layer`.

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
[`at_grid_layers()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layers.md),
[`at_grid_question()`](https://cttir.github.io/hyperannotatR/reference/at_grid_question.md),
[`at_grid_read()`](https://cttir.github.io/hyperannotatR/reference/at_grid_read.md),
[`at_grid_table()`](https://cttir.github.io/hyperannotatR/reference/at_grid_table.md),
[`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md),
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
at_grid_layer("Technical aspects", c("specular reflection", "shadow"),
              kind = "technical")
#> $name
#> [1] "Technical aspects"
#> 
#> $kind
#> [1] "technical"
#> 
#> $labels
#> [1] "specular reflection" "shadow"             
#> 
#> $colours
#> specular reflection              shadow 
#>           "#0072B2"           "#56B4E9" 
#> 
#> $within
#> NULL
#> 
#> attr(,"class")
#> [1] "annot_grid_layer"
```
