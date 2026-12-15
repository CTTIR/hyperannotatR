# Clinical context for the images of a session

Attach optional clinical context to the images of a session, such as the
time of an image relative to admission or the outcome. Each item has its
own button in the app, is hidden by default, and every reveal is
recorded with rater, item and time
([`at_context_log()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md)).
Raters see context only when the session's grid allows it.

## Usage

``` r
at_session_context(session, context)
```

## Arguments

- session:

  An
  [annot_session](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md).

- context:

  Either a named character vector (one item; names are image names as in
  the session manifest's `name` column, values the text to show), or a
  named list of such vectors, one per item, named by the item's id (for
  example `list(time = ..., outcome = ...)`). Labels, order and
  confirmation of the items are set in the grid
  ([`at_grid_context_item()`](https://cttir.github.io/hyperannotatR/reference/at_grid_context_item.md)).
  Omit to read the stored context.

## Value

The session (or the stored named list of items).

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
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
sess <- at_session(at_example_path("cube"))
img <- sess$manifest$name
sess <- at_session_context(sess, list(
  time = stats::setNames("Day 2", img),
  outcome = stats::setNames("grade 2b", img)
))
names(at_session_context(sess))
#> [1] "time"    "outcome"
```
