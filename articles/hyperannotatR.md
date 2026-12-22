# Get started with hyperannotatR

![hyperannotatR logo](figures/logo.svg)![hyperannotatR
logo](figures/logo-dark.svg)

The Zenodo DOI `10.5281/zenodo.21889921` is reserved for `hyperannotatR`
and will resolve after publication.

**CTTIR · Hyperspectral imaging** ·
[hyperannotatR](https://github.com/CTTIR/hyperannotatR) ·
[Suite](https://github.com/CTTIR/hyperloom)

hyperannotatR supports the delineation, organisation and export of
regions of interest (ROIs) across ordinary images, whole-slide
microscopy and hyperspectral data cubes. Every annotation is stored as a
validated simple-feature geometry in image pixel coordinates, so it
survives round-trips to GeoJSON, QuPath and TIFF, and can be rasterised
into the integer masks that downstream segmentation and classification
pipelines expect.

The following five-minute example illustrates the complete workflow.
Starting with an image supplied with the package, we create a small
project, add two regions and inspect them in a table and a plot. We then
summarise the regions and write a labelled mask to disk. The example can
be run as supplied, using only the bundled data and without network
access. The mask is exported to a temporary directory. The common `at_`
prefix facilitates exploration of the functions by tab completion.

## An example image

The package bundles three small example assets, reachable through
[`at_example_image()`](https://cttir.github.io/hyperannotatR/reference/at_example_image.md):
a `"tissue"` RGB raster, a four-channel `"multiplex"` pyramid, and a
40-band spectral `"cube"`. The same tissue image is used throughout.

``` r

img <- at_example_image("tissue")
img
#> <annot_image> example_tissue.png
#> backend: "raster"  |  dtype: "uint8"
#> size: 512 x 512 px  |  levels: 1  |  bands: 3
#> pixel size: 1 x 1 px
```

An `annot_image` is a handle over a pluggable backend: it carries the
image’s metadata and serves pixels through
[`at_tile()`](https://cttir.github.io/hyperannotatR/reference/at_tile.md).
The following accessors describe the image:

``` r

at_dims(img)
#> [1] 512 512
at_n_bands(img)
#> [1] 3
at_is_spectral(img)
#> [1] FALSE
at_bands(img)
#> # A tibble: 3 × 7
#>   index name  wavelength unit   fwhm order wavelength_status
#>   <int> <chr>      <dbl> <chr> <dbl> <int> <chr>            
#> 1     1 R             NA NA       NA     1 missing          
#> 2     2 G             NA NA       NA     2 missing          
#> 3     3 B             NA NA       NA     3 missing
```

The 512 by 512 RGB image comprises three bands and has no spectral axis.
A multiplex image or a cube would report several bands, wavelengths and,
frequently, multiple pyramid levels. The same accessors are used in each
case, allowing a common annotation workflow across data types.
Throughout hyperannotatR, the origin is at the top-left corner, `y`
increases downwards and the centre of pixel `(i, j)` is located at
`(j - 0.5, i - 0.5)`. This convention determines where each ROI is
placed.

## Building a project

A *layer* groups ROIs that share a purpose and a controlled set of
labels; a *project* pairs an image with one or more layers plus
provenance. An empty layer is created and passed to
[`at_project()`](https://cttir.github.io/hyperannotatR/reference/at_project.md).

``` r

regions <- at_layer("regions", labels = c("tumour", "immune"))
project <- at_project(img, regions, name = "quick tour")
project
#> <annot_project> quick tour
#> image: "example_tissue.png"
#> layers: 1  |  ROIs: 0
#>   regions: 0 ROIs, labels "tumour" and "immune"
```

Every project mutator is a pure function. It returns a modified copy,
leaving the input unchanged. The individual steps can therefore be
combined safely and their effects examined separately.

## Adding some regions

Two ROIs are then drawn and added to the `regions` layer with
[`at_add_roi()`](https://cttir.github.io/hyperannotatR/reference/at_add_roi.md).
A rectangle is given by its corners, a circle by a centre and radius;
both accept a `label` drawn from the layer’s vocabulary. The native pipe
keeps the flow readable.

``` r

project <- project |>
  at_add_roi("regions", at_roi_rect(120, 150, 260, 290, label = "tumour")) |>
  at_add_roi("regions", at_roi_circle(400, 400, 60, label = "immune"))
project
#> <annot_project> quick tour
#> image: "example_tissue.png"
#> layers: 1  |  ROIs: 2
#>   regions: 2 ROIs, labels "tumour" and "immune"
```

Each addition is recorded in the project’s edit log, so the provenance
of the finished annotation set is always available.

## Inspecting the annotations

[`at_rois()`](https://cttir.github.io/hyperannotatR/reference/at_rois.md)
returns a tidy tibble with one row per ROI. Geometry, area and centroid
are reported at pyramid level 0. The `sf` geometry column is omitted
here to examine the remaining attributes.

``` r

roi_tbl <- at_rois(project)
sf::st_drop_geometry(roi_tbl)[, c("roi_id", "layer", "label", "geom_type",
                                  "level", "area_px", "n_vertices")]
#> # A tibble: 2 × 7
#>   roi_id        layer   label  geom_type level area_px n_vertices
#>   <chr>         <chr>   <chr>  <chr>     <int>   <dbl>      <int>
#> 1 roi_000000001 regions tumour POLYGON       0  19600           5
#> 2 roi_000000002 regions immune POLYGON       0  11292.         65
```

The circle is stored as a polygon with many vertices. As hyperannotatR
retains each ROI as a simple feature, areas, overlaps and set operations
are computed on the stored geometry. To select a subset,
[`at_rois()`](https://cttir.github.io/hyperannotatR/reference/at_rois.md)
accepts the arguments `layer` and `label`. The counts and areas for each
label are summarised from the same table by
[`at_summary()`](https://cttir.github.io/hyperannotatR/reference/at_summary.md)
and can be checked before the mask is created.

``` r

at_summary(project)
#> <annot_summary> quick tour
#> layers: 1  |  ROIs: 2
#>   "immune": 1 ROI, area 11291.6 px
#>   "tumour": 1 ROI, area 19600 px
```

## Seeing them in context

[`at_plot_overlay()`](https://cttir.github.io/hyperannotatR/reference/at_plot_overlay.md)
draws the ROI outlines on top of the image and returns a `ggplot`
object. Referencing it on its own line renders the figure.

``` r

at_plot_overlay(project)
```

![Tissue image with a tumour rectangle and immune circle drawn on
top.](hyperannotatR_files/figure-html/overlay-1.png)

## Rasterising to a mask

The core deliverable is a *mask*: an integer raster that segmentation
and classification code can consume directly.
[`at_mask()`](https://cttir.github.io/hyperannotatR/reference/at_mask.md)
offers three flavours — a `"binary"` foreground mask, a `"labelled"`
mask with one value per ROI, and a `"multiclass"` mask with one value
per label class. A labelled mask is constructed.

``` r

m <- at_mask(project, type = "labelled")
m
#> <annot_mask> labelled  |  512 x 512 px  |  level 0
#> values: 2
#> # A tibble: 2 × 6
#>   value label  layer   roi_id         n_px colour 
#>   <int> <chr>  <chr>   <chr>         <int> <chr>  
#> 1     1 tumour regions roi_000000001 19600 #999999
#> 2     2 immune regions roi_000000002 11296 #E69F00
```

By default (`touches = FALSE`), a pixel is filled if its centre lies
within the polygon. A half-open rule resolves ties so that shared edges
are never counted twice. With `touches = TRUE`, any pixel touched by the
polygon is included. For overlapping ROIs, the `overlap` argument
determines the value assigned to a pixel. By default, the last region
drawn takes precedence. The alternatives include `"first"`, `"max"`,
`"min"` and `"error"`. The option `"bitor"` combines power-of-two class
codes bitwise, allowing overlapping classes to be recovered from a
multiclass mask. The mask includes a self-describing legend. Its
underlying integer matrix can be tabulated directly.

``` r

at_mask_legend(m)
#> # A tibble: 2 × 6
#>   value label  layer   roi_id         n_px colour 
#>   <int> <chr>  <chr>   <chr>         <int> <chr>  
#> 1     1 tumour regions roi_000000001 19600 #999999
#> 2     2 immune regions roi_000000002 11296 #E69F00
table(as.integer(m))
#> 
#>      0      1      2 
#> 231248  19600  11296
```

## Compare two regions in a spectral cube

A single display band can hide spectral differences. In the bundled
40-band cube, draw two nonoverlapping rectangles of equal area. The
first covers columns and rows 25 through 52 in R. The second uses the
same rows and columns 65 through 92. These are synthetic data. Both
regions share one acquisition.

``` r

check_roi <- function(...) {
  if (!all(...)) {
    cli::cli_abort("The annotation check failed.", class = "roi_example_error")
  }
}
spectral <- at_example_image("cube")
paired <- at_project(spectral, at_layer("targets")) |>
  at_add_roi("targets", at_roi_rect(24, 24, 52, 52, "left")) |>
  at_add_roi("targets", at_roi_rect(64, 24, 92, 52, "right"))
curves <- at_extract(paired, bands = 1:40)
check_roi(nrow(curves) == 80L, curves$n_valid == 28L * 28L)
left <- curves[curves$label == "left", ]
right <- curves[curves$label == "right", ]
check_roi(identical(left$band, right$band))
```

Independently verify one plotted point with a direct window read. The
`xrange` and `yrange` arguments take inclusive, one-based indices.

``` r

patch <- at_tile(spectral, xrange = c(25, 52), yrange = c(25, 52),
                 bands = 20L)
check_roi(abs(mean(patch) - left$value[left$band == 20L]) < 1e-8)
```

``` r

local({
  old <- par(mar = c(4.6, 6.0, 2.7, 0.6), bg = "white")
  on.exit(par(old))
  colours <- c("#1565c0", "#00796b")
  matplot(left$wavelength, cbind(left$value, right$value), type = "l",
          col = colours, lwd = 2, lty = 1:2, xlab = "Wavelength (nm)",
          ylab = "", las = 1)
  mtext("Mean stored value", side = 2, line = 4.6)
  legend("top", c("Left", "Right"), col = colours, lty = 1:2,
         inset = -0.18, xpd = NA,
         lwd = 2, bty = "n", horiz = TRUE)
})
```

![Two spectra across 40 synthetic bands with different responses in the
left and right
rectangles.](hyperannotatR_files/figure-html/paired-spectra-1.png)

Mean stored values for two equal areas. The horizontal axis uses the
fixture’s own band table.

A wavelength label describes the horizontal axis. A physical vertical
axis requires independent value calibration. Keep the two region means
paired when comparing repeated observations from the same acquisition.

## Writing the mask to disk

Finally, the mask is written to a temporary directory. By default,
[`at_write_mask()`](https://cttir.github.io/hyperannotatR/reference/at_write_mask.md)
writes a 16-bit TIFF and an accompanying `<path>.legend.json` file. The
latter records the mapping of integer values to labels, the pyramid
level and the dimensions.

``` r

out_path <- file.path(tempdir(), "quick_tour_mask.tiff")
at_write_mask(m, out_path, overwrite = TRUE)
list.files(tempdir(), pattern = "quick_tour_mask")
#> [1] "quick_tour_mask.tiff"             "quick_tour_mask.tiff.legend.json"
```

The raster and its legend are available for subsequent processing or for
reloading with
[`at_read_mask()`](https://cttir.github.io/hyperannotatR/reference/at_read_mask.md).

The workflow comprises reading, annotation, inspection, rasterisation
and export. The **Images and backends** vignette describes how
hyperannotatR reads pyramids and spectral cubes and how to register a
custom backend.
