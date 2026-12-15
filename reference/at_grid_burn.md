# A rating grid for burn depth assessment

The default grid for burn wound images: one clinical layer of burn areas
(grades 1, 2a, 2b, 3, unclear, and unburned reference skin) and one
technical layer (areas not captured orthogonally, reflections, shadows,
blood, ointment, dressings or instruments, hair, blur, saturation).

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
#> # A tibble: 15 × 8
#>    layer             layer_kind within label            code  colour style order
#>  * <chr>             <chr>      <chr>  <chr>            <chr> <chr>  <chr> <int>
#>  1 Burn areas (ROI)  clinical   NA     grade 1          grad… #F6C9… fill…     1
#>  2 Burn areas (ROI)  clinical   NA     grade 2a         grad… #E887… fill…     2
#>  3 Burn areas (ROI)  clinical   NA     grade 2b         grad… #B843… fill…     3
#>  4 Burn areas (ROI)  clinical   NA     grade 3          grad… #5A1E… fill…     4
#>  5 Burn areas (ROI)  clinical   NA     grade unclear    grad… #9A9A… fill…     5
#>  6 Burn areas (ROI)  clinical   NA     unburned refere… unbu… #5B9E… fill…     6
#>  7 Technical aspects technical  NA     not captured or… not_… #0072… hatc…     1
#>  8 Technical aspects technical  NA     specular reflec… spec… #56B4… hatc…     2
#>  9 Technical aspects technical  NA     shadow           shad… #009E… hatc…     3
#> 10 Technical aspects technical  NA     blood            blood #CC79… hatc…     4
#> 11 Technical aspects technical  NA     ointment         oint… #5E3C… hatc…     5
#> 12 Technical aspects technical  NA     dressing or ins… dres… #1B7F… hatc…     6
#> 13 Technical aspects technical  NA     hair             hair  #6666… hatc…     7
#> 14 Technical aspects technical  NA     out of focus     out_… #B257… hatc…     8
#> 15 Technical aspects technical  NA     saturation       satu… #3D7A… hatc…     9
```
