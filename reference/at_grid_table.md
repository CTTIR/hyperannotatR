# A rating grid as a table

A rating grid as a table

## Usage

``` r
at_grid_table(grid)
```

## Arguments

- grid:

  An
  [`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md).

## Value

A tibble with one row per label: `layer`, `layer_kind`, `within`,
`label`, `code`, `colour`, `style` (`"filled"`, `"hatched"` or
`"outline"`) and `order`.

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
[`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md),
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
at_grid_table(at_grid_burn())
#> # A tibble: 21 × 8
#>    layer              layer_kind within label           code  colour style order
#>  * <chr>              <chr>      <chr>  <chr>           <chr> <chr>  <chr> <int>
#>  1 Object of interest object     NA     T20 head and n… t20_… #1F4E… outl…     1
#>  2 Object of interest object     NA     T21 trunk       t21_… #2E75… outl…     2
#>  3 Object of interest object     NA     T22 shoulder a… t22_… #7030… outl…     3
#>  4 Object of interest object     NA     T23 wrist and … t23_… #0078… outl…     4
#>  5 Object of interest object     NA     T24 hip and lo… t24_… #3857… outl…     5
#>  6 Object of interest object     NA     T25 ankle and … t25_… #7F60… outl…     6
#>  7 Burn areas (ROI)   clinical   NA     grade 1         grad… #F6C9… fill…     1
#>  8 Burn areas (ROI)   clinical   NA     grade 2a        grad… #E887… fill…     2
#>  9 Burn areas (ROI)   clinical   NA     grade 2b        grad… #B843… fill…     3
#> 10 Burn areas (ROI)   clinical   NA     grade 3         grad… #5A1E… fill…     4
#> # ℹ 11 more rows
```
