# Define a feedback question

A question of the structured feedback form that opens when a rater flags
an image in the annotation app.

## Usage

``` r
at_grid_question(
  id,
  text,
  options,
  multiple = FALSE,
  call = rlang::caller_env()
)
```

## Arguments

- id:

  Single string; a stable identifier (letters, digits, `_`).

- text:

  The question as shown to raters.

- options:

  Character vector of answer options.

- multiple:

  Logical; whether several options may be chosen.

- call:

  The calling environment, for error reporting.

## Value

A list of class `annot_grid_question`.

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
[`at_grid_read()`](https://cttir.github.io/hyperannotatR/reference/at_grid_read.md),
[`at_grid_table()`](https://cttir.github.io/hyperannotatR/reference/at_grid_table.md),
[`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md),
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
at_grid_question("use", "Use this image in the analysis?", c("yes", "no"))
#> $id
#> [1] "use"
#> 
#> $text
#> [1] "Use this image in the analysis?"
#> 
#> $options
#> [1] "yes" "no" 
#> 
#> $multiple
#> [1] FALSE
#> 
#> attr(,"class")
#> [1] "annot_grid_question"
```
