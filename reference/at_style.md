# Layer style

Construct a style specification for an
[annot_layer](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md).

## Usage

``` r
at_style(
  colour = NULL,
  fill_alpha = 0.3,
  stroke_width = 2,
  visible = TRUE,
  locked = FALSE,
  z = 1L,
  pattern = c("solid", "hatched", "outline"),
  call = rlang::caller_env()
)
```

## Arguments

- colour:

  Either `NULL` (default; the Okabe-Ito colourblind-safe palette is
  cycled over the layer's labels), a single colour recycled across
  labels, or a named character vector mapping labels to colours. The
  style is stored with the resolved mapping so colours are stable across
  sessions; the original specification is kept too, so labels added
  later follow it.

- fill_alpha:

  Fill opacity in `[0, 1]`. Default `0.3`.

- stroke_width:

  Stroke width in pixels. Default `2`.

- visible:

  Logical; whether the layer is drawn. Default `TRUE`.

- locked:

  Logical; whether the layer is protected from edits. Default `FALSE`.

- z:

  Integer draw order (higher is drawn later, on top). Affects mask
  overlap resolution. Default `1`.

- pattern:

  `"solid"` (default) fills ROIs with their colour; `"hatched"` fills
  them with diagonal lines and draws a dashed outline, so they stay
  readable on top of filled layers (technical layers of a rating grid);
  `"outline"` draws a strong line with a light halo and the label as a
  name tag, with little fill (object-of-interest layers).

- call:

  The calling environment, for error reporting.

## Value

A named list of class `annot_style`.

## References

Wong B (2011). "Points of view: Color blindness." *Nature Methods*,
8(6), 441. [doi:10.1038/nmeth.1618](https://doi.org/10.1038/nmeth.1618)
. Figure 2 shows the eight-colour palette of Okabe and Ito; the default
palette here uses its seven hues after a neutral grey (`#999999`) in
place of black.

## See also

Other layers:
[`at_layer()`](https://cttir.github.io/hyperannotatR/reference/at_layer.md),
[`at_layer_add()`](https://cttir.github.io/hyperannotatR/reference/at_layer_add.md),
[`at_layer_n()`](https://cttir.github.io/hyperannotatR/reference/at_layer_n.md),
[`at_layer_remove()`](https://cttir.github.io/hyperannotatR/reference/at_layer_remove.md),
[`at_layer_rois()`](https://cttir.github.io/hyperannotatR/reference/at_layer_rois.md)

## Examples

``` r
at_style(fill_alpha = 0.5, z = 2)
#> <annot_style>
#> colour: default palette
#> fill alpha: 0.5  |  stroke width: 2
#> visible: TRUE  |  locked: FALSE  |  z: 2
```
