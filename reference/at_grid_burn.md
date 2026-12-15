# A rating grid for burn depth assessment

The default grid for burn wound images: an object-of-interest layer
naming the body region (ICD-10 T20 to T25), one clinical layer of burn
areas (grades 1, 2a, 2b, 3, unclear, and unburned reference skin) and
one technical layer (areas not captured orthogonally, reflections,
shadows, blood, ointment, dressings or instruments, hair, blur,
saturation).

## Usage

``` r
at_grid_burn(context_enabled = TRUE)
```

## Arguments

- context_enabled:

  Passed to
  [`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md);
  `TRUE` by default so the time of the image relative to admission can
  be revealed.

## Value

An
[`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md).

## See also

Other grids:
[`at_feedback()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md),
[`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md),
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
at_grid_table(at_grid_burn())
#> # A tibble: 21 × 8
#>    layer              layer_kind within label           code  colour style order
#>  * <chr>              <chr>      <chr>  <chr>           <chr> <chr>  <chr> <int>
#>  1 Object of interest object     NA     T20 head and n… t20_… #0096… outl…     1
#>  2 Object of interest object     NA     T21 trunk       t21_… #E639… outl…     2
#>  3 Object of interest object     NA     T22 shoulder a… t22_… #7B2C… outl…     3
#>  4 Object of interest object     NA     T23 wrist and … t23_… #F77F… outl…     4
#>  5 Object of interest object     NA     T24 hip and lo… t24_… #2A9D… outl…     5
#>  6 Object of interest object     NA     T25 ankle and … t25_… #D628… outl…     6
#>  7 Burn areas (ROI)   clinical   NA     grade 1         grad… #F6C9… fill…     1
#>  8 Burn areas (ROI)   clinical   NA     grade 2a        grad… #E887… fill…     2
#>  9 Burn areas (ROI)   clinical   NA     grade 2b        grad… #B843… fill…     3
#> 10 Burn areas (ROI)   clinical   NA     grade 3         grad… #5A1E… fill…     4
#> # ℹ 11 more rows
```
