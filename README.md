
<!-- README.md is generated from README.Rmd. Please edit that file -->

# hyperannotatR <picture class="cttir-readme-logo"><source class="cttir-logo-dark-source" media="(prefers-color-scheme: dark)" srcset="man/figures/logo-with-name-dark.png" /><img src="man/figures/logo-with-name.png" align="right" alt="hyperannotatR logo" width="120" height="139" /></picture>

<!-- badges: start -->

[![R-CMD-check](https://github.com/CTTIR/hyperannotatR/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/CTTIR/hyperannotatR/actions/workflows/R-CMD-check.yaml)
[![pkgdown](https://github.com/CTTIR/hyperannotatR/actions/workflows/pkgdown.yaml/badge.svg)](https://cttir.github.io/hyperannotatR/)
[![Codecov test
coverage](https://codecov.io/gh/CTTIR/hyperannotatR/graph/badge.svg)](https://app.codecov.io/gh/CTTIR/hyperannotatR)
[![License:
MIT](https://img.shields.io/badge/license-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Lifecycle:
experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
[![Zenodo DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.21889921.svg)](https://doi.org/10.5281/zenodo.21889921)
<!-- badges: end -->

[Version 1.0.0 on Zenodo](https://doi.org/10.5281/zenodo.21889921) · 31 December 2026

[CTTIR](https://cttir.github.io/website/) · [Hyperspectral
imaging](https://cttir.github.io/website/projects/hsi-tissue-characterization/)
· [hyperloom](https://github.com/CTTIR/hyperloom)

**hyperannotatR** provides multi-layer region-of-interest annotation for
hyperspectral imaging (HSI), including spectral cubes, band views,
spectral extraction, and associated display rasters. ROI geometries,
masks, resumable sessions and exports support HSI annotation and
classification.

Cell and nucleus annotation, segmentation, correction, training and
review for microscopy belong to **segmantR**. Its independent drawing
canvas and mask workflow do not require hyperannotatR. Generic raster
and geometry APIs remain available for HSI previews and interchange
compatibility.

The R package was renamed from `annotatR` to `hyperannotatR`; load it
with `library(hyperannotatR)`. The `at_*` function names and saved
object classes are retained. The hosted source repository is
`CTTIR/hyperannotatR`.

## Installation

Use R 4.1 or newer. Source installs need GDAL, GEOS, PROJ and udunits
for the spatial packages. The PNG examples need ImageMagick through `magick`, and TIFF
export needs `tiff`. Install the app dependencies explicitly when using
the interactive workflow:

``` r
install.packages("pak")
pak::pak("CTTIR/hyperannotatR")
install.packages(c("magick", "tiff", "shiny", "bslib", "htmlwidgets",
                   "htmltools", "shinyjs", "zip"))
```

The GitHub command installs the current development branch. To reproduce
version 1.0.0, download `hyperannotatR_1.0.0.tar.gz` from
[Zenodo](https://doi.org/10.5281/zenodo.21889921) and run `R CMD INSTALL hyperannotatR_1.0.0.tar.gz`
after installing its dependencies. OME-TIFF additionally needs Java and
the Bioconductor package `RBioFormats`. See `vignette("images-and-backends")`
for backend requirements.

## Quickstart

Measure three bands in one rectangular region of a synthetic 40-band
ENVI cube. The region uses image pixel coordinates. `n_valid` counts
finite samples contributing to each mean.

``` r
library(hyperannotatR)
cube <- at_example_image("cube")
region <- at_layer("regions", labels = "target")
project <- at_project(cube, region) |>
  at_add_roi("regions", at_roi_rect(24, 24, 52, 52, label = "target"))
samples <- at_extract(project, bands = c(1, 20, 40))
samples[, c("band", "wavelength", "unit", "value", "n_valid")]
#> # A tibble: 3 × 5
#>    band wavelength unit   value n_valid
#>   <int>      <dbl> <chr>  <dbl>   <int>
#> 1     1       450  nm    13499.     784
#> 2    20       669. nm    13276.     784
#> 3    40       900  nm    13693.     784
if (interactive()) at_annotate(project)
```

In **Annotate**, select **Inspect spectrum** and click inside the
rectangle. Compare the pixel and region spectra in **Summary**. Use a
persistent `out_dir` for work you want to keep after R exits.

## Guides

| Guide | What you will learn |
|----|----|
| [First project](https://github.com/CTTIR/hyperannotatR/blob/main/vignettes/hyperannotatR.Rmd) | Compare region spectra and verify a plotted value against the source tile. |
| [Annotation app](https://github.com/CTTIR/hyperannotatR/blob/main/vignettes/shiny-workflow.Rmd) | Rehearse a correction, check dependent proposals and resume a queue. |
| [Image readers](https://github.com/CTTIR/hyperannotatR/blob/main/vignettes/images-and-backends.Rmd) | Check band metadata, window sizes and acquisition profiles. |
| [Annotation model](https://github.com/CTTIR/hyperannotatR/blob/main/vignettes/annotation-model.Rmd) | Connect pixel coordinates, labels and pyramid levels. |
| [Masks](https://github.com/CTTIR/hyperannotatR/blob/main/vignettes/masks.Rmd) | Choose an overlap rule and read the label legend. |
| [File exchange](https://github.com/CTTIR/hyperannotatR/blob/main/vignettes/interop.Rmd) | Carry regions between R, GeoJSON and QuPath. |
| [Partner workflows](https://github.com/CTTIR/hyperannotatR/blob/main/vignettes/partner-interop.Rmd) | Stage imports, register a reviewed frame and test its whole footprint. |
| [Reproducible analysis](https://github.com/CTTIR/hyperannotatR/blob/main/vignettes/reproducible-analysis.Rmd) | Trace pixel samples and regional spectra to saved annotations. |
| [Video workflows](https://github.com/CTTIR/hypervideoR/blob/main/vignettes/hypervideoR.Rmd) | Keep original slots, validity and timing with image windows. |

## Draw and export a labelled mask

``` r
library(hyperannotatR)

# Read a bundled example image and build a project with one annotation layer.
img <- at_example_image("tissue")
proj <- at_project(img, at_layer("regions", labels = c("tumour", "stroma")))

# Add regions of interest.
proj <- proj |>
  at_add_roi("regions", at_roi_rect(120, 150, 260, 290, label = "tumour")) |>
  at_add_roi("regions", at_roi_circle(400, 120, 60, label = "stroma"))

as.data.frame(at_rois(proj)[, c("roi_id", "label", "area_px")])
#>          roi_id  label  area_px
#> 1 roi_000000002 tumour 19600.00
#> 2 roi_000000003 stroma 11291.57

# Rasterise to a labelled mask (the "Schablone") and write it with a legend.
mask <- at_mask(proj, type = "labelled")
path <- tempfile(fileext = ".tif")
at_write_mask(mask, path)             # also writes <path>.legend.json
```

``` r
at_plot_overlay(proj)
```

<img src="man/figures/README-overlay-1.png" alt="Tissue image with a tumour rectangle and a stroma circle outlined on top, each in its label colour." width="100%" />

## Supported formats

| Format | Backend | Package required | Pyramid | Spectral |
|----|----|----|----|----|
| PNG / JPEG | `raster` | magick | no | no |
| TIFF, incl. pyramidal and multi-channel | `tiff` | tiff | yes | multiplex |
| qptiff, OME-TIFF | `ometiff` | RBioFormats + xml2, windowed reads | yes | multiplex |
| Cubert `.cu3s` | `cuvis` | cuvis.r + CUVIS SDK | no | yes |
| ENVI cube (BSQ/BIL/BIP) | `envi` | base R, windowed reads | no | yes |
| Diaspective Vision TIVITA | `tivita` | base R, declared profile or sidecar | no | yes |

A TIFF is treated as spectral only when wavelengths are declared.
`at_bands()`, `at_hsi_meta()` and `at_read_stats()` report band
wavelengths and gaps, value units, calibration and transform digests,
and the bytes actually read. The ENVI, TIVITA and OME readers read
windows from the file; the raster, TIFF and Cubert backends decode the
whole image when it is opened, so it must fit in memory.
`at_image_capabilities()` reports which applies to an image.
`hyperannotatR.max_read_bytes` limits window/NPY array allocations and
mask grids; it does not bound eager TIFF decoding or total process
memory.

For Cubert recordings, `at_read_slot()` requests selected rows, columns
and bands from one original slot through cuvis.r. Check status and
quality before using a frame. For TIVITA, confirm the acquisition
profile and row direction before transferring any ROI. Review registered
proposals before training and keep repeated frames from the same subject
in one split.

Saved file-backed projects retain references to their source files. Keep
the header, payload and any TIVITA profile sidecar together; changed or
ambiguous inputs need deliberate `at_relink_source()` revalidation. File
signatures use size and modification time, not content hashes.

The `raster` backend converts samples to a 0–255 display convention and
does not preserve original high-bit-depth intensities. The quantitative
TIFF, OME and ENVI readers keep raw samples; format and optional-reader
limits are documented in `vignette("images-and-backends")`. Extraction
never applies plot contrast stretches. It reports selected, finite and
nonfinite counts, with an explicit `nonfinite` policy and declared
spectral units.

## The mask workflow

A **mask** is the central output artefact: a binary, labelled, or
multi-class integer raster derived from your annotations, exportable at
any pyramid level and self-describing via a sidecar JSON legend. Masks
feed segmentation, classification, and spectral-extraction pipelines in
Python, ImageJ, QuPath, or R. See `vignette("masks")` for the
pixel-coverage contract and downstream consumption.

Mask allocation checks use a conservative 32-byte-per-pixel estimate
against the shared byte budget. Aggregate multi-layer stacks and native
geometry allocations are not covered by that per-grid estimate.

## The annotation app

``` r
# Launch the batch annotation app over a queue of images:
at_annotate(at_example_session(5))
```

Iterate through an image queue, draw multi-layer ROIs, watch the mask
render live, and export everything in one pass — with resumable sessions
and keyboard-first throughput. `at_app()` returns the same app as a
`shiny.appobj` for embedding and testing.

Reference layers can collect repeated pixel lengths and record assumed
physical lengths, with global defaults and image-specific overrides.
Estimated mm/pixel values remain explicitly provisional; they do not
change geometry coordinates or establish measured physical calibration.
See `vignette("shiny-workflow")`.

## Working with qupflowR

hyperannotatR exchanges annotations with the qupflowR package through a
versioned, hash-inventoried contract. `at_interop_capabilities()`
reports which profiles this installation supports; the file (I0) and R
API (I1) profiles are supported, while direct app control (I2) and
embedding (I3) stay *planned* until they are qualified against a real
qupflowR client.

``` r
dest <- file.path(tempdir(), "handoff")
receipt <- at_export_qupflowr(proj, dest)            # QuPath GeoJSON, masks, manifest, integrity
report <- at_import_qupflowr(dest)                    # verified, namespaced, never runs analysis
patch <- at_stage_qupflowr(proj, report)              # diff; reviewed ROIs become conflicts
committed <- at_commit_qupflowr(patch, idempotency_key = "review-42")
```

`at_training_export()` writes leakage-free, grouped deep-learning
datasets with integer masks and full provenance, and
`at_training_import()` stages model predictions for review. An optional
loopback control service (`at_control_start()`, protocol
`annotatr-control-v1`) lets a partner process read state and events and
send typed commands to a running app. See `vignette("partner-interop")`.

## Related work

Unlike QuPath, the ImageJ ROI Manager, napari, or Annotorious,
hyperannotatR is R-native and script-first, focuses on hyperspectral
cubes and their display rasters, and treats the batch **mask** export as
a first-class, reproducible artefact.

## Citation

> Heller R, Alhalabi OT, Holst J, Schulz T, Rathenborg A, Achatz G,
> Forstmeier V (2026). *hyperannotatR: Region-of-Interest Annotation for
> Hyperspectral Data* (version 1.0.0). Zenodo.
> <https://doi.org/10.5281/zenodo.21889921>

## Acknowledgements

hyperannotatR builds on [Shiny](https://shiny.posit.co/), the
[`sf`](https://r-spatial.github.io/sf/) and
[`stars`](https://r-spatial.github.io/stars/) packages.

## Use of LLM tools

Where applicable, LLM tools were used for narrowly defined,
non-authorial tasks: copyediting, prose refinement, Markdown/LaTeX
formatting, boilerplate scaffolding (such as CI configurations and build
scripts), and code refactoring. Tools included [Chat
AI](https://kisski.gwdg.de/leistungen/2-02-llm-service/), the KISSKI
(GWDG) service, and self-hosted **Mistral Small (24B, Apache-2.0)**
served through a local **vLLM architecture** on an Ubuntu Linux
workstation with Intel processors and NVIDIA GPUs. Self-hosted use also
includes models that were further trained (fine-tuned) or weight-edited
in-house for specific tasks. All self-hosted models ran locally, with no
data sent to third parties.

All scientific claims, methodological choices, analyses, interpretations
and conclusions remain the authors’ own. Where applicable, LLM-generated
material must be reviewed and revised before inclusion, and references
must be verified against their DOI, arXiv ID or ISBN.

Local software setup: vLLM with Python/PyTorch, plus R and RStudio.

## Branding

Editable R sources and regeneration instructions are in
[tools/branding](https://github.com/CTTIR/hyperannotatR/tree/main/tools/branding).
