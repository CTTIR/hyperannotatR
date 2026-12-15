# Create a rating grid

A rating grid fixes the annotation scheme that every rater of a study
works with: its layers in two dimensions (clinical and technical), their
labels and colours, the feedback questionnaire shown when an image is
flagged, and whether optional clinical context may be revealed.

## Usage

``` r
at_grid(
  layers = list(),
  name = "Rating grid",
  version = 1L,
  feedback = at_grid_feedback_default(),
  context_enabled = FALSE,
  context_title = "Clinical context",
  context_items = NULL,
  modified_by = NULL,
  modified_at = NULL,
  call = rlang::caller_env()
)
```

## Arguments

- layers:

  A list of
  [`at_grid_layer()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layer.md)
  objects.

- name:

  Single string; the grid's name.

- version:

  Positive integer; incremented each time the grid is saved as a new
  version.

- feedback:

  A list of
  [`at_grid_question()`](https://cttir.github.io/hyperannotatR/reference/at_grid_question.md)
  objects.

- context_enabled:

  Logical; whether raters may reveal clinical context per image
  (collapsed by default; each reveal is logged).

- context_title:

  Heading of the clinical context panel.

- context_items:

  A list of
  [`at_grid_context_item()`](https://cttir.github.io/hyperannotatR/reference/at_grid_context_item.md)
  objects: which context items are offered, in which order, with which
  labels, and which need a confirmation. `NULL` (not configured) offers
  every item in the session's context data under its own name, without
  confirmation; an empty list offers none.

- modified_by, modified_at:

  Who saved this version and when (string and POSIXct or ISO 8601
  string); `NULL` when unknown.

- call:

  The calling environment, for error reporting.

## Value

An object of class `annot_grid`.

## See also

Other grids:
[`at_feedback()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md),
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
g <- at_grid(list(
  at_grid_layer("Burn areas", c("grade 2a", "grade 2b")),
  at_grid_layer("Technical aspects", "specular reflection", kind = "technical")
))
g
#> <annot_grid> Rating grid, version 1
#>   Burn areas [clinical]: 2 labels
#>   Technical aspects [technical]: 1 label
#>   feedback: 4 questions; clinical context: off
```
