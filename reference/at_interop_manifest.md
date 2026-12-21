# Build a partner interop manifest

Describe hyperannotatR objects for a partner such as qupflowR without
exposing local paths: images are identified by content hash (`image_id`)
and file basename; annotations by string ROI ids and an
[`at_annotation_revision()`](https://cttir.github.io/hyperannotatR/reference/at_annotation_revision.md);
masks by type, integer dtype, background, dimensions, level and legend.
The coordinate convention, band/wavelength table, HSI value semantics,
plane, calibration and transform digests are recorded explicitly. QuPath
hierarchy and native ROI shapes, which hyperannotatR does not model, are
reported as `"unknown"` or `"approximated"`, never invented.

## Usage

``` r
at_interop_manifest(
  x,
  destination = NULL,
  hash_sources = TRUE,
  call = rlang::caller_env()
)
```

## Arguments

- x:

  An
  [annot_project](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md),
  [annot_session](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md),
  [annot_image](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md),
  [annot_layer](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md),
  [annot_roi](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md)
  or `annot_mask`.

- destination:

  Optional path: an existing directory (the manifest is written as
  `manifest.json` inside it) or a `.json` file path. An existing file is
  never overwritten.

- hash_sources:

  Logical; hash image source files (needed for a content-derived
  `image_id`). Default `TRUE`.

- call:

  The calling environment, for error reporting.

  In a session manifest every ROI and layer record carries the
  `entry_id` of its queue entry, so entries that share an image stay
  separate. An ROI whose `review_status` attribute is not one of
  `"unreviewed"`, `"reviewed"`, `"rejected"` or `"staged"` is refused
  (`REVIEW_STATUS_INVALID`).

## Value

The manifest (a list of class `at_interop_manifest`); invisibly when
`destination` is given.

## See also

[`at_export_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_export_qupflowr.md),
[`at_interop_capabilities()`](https://cttir.github.io/hyperannotatR/reference/at_interop_capabilities.md)

Other interop:
[`at_annotation_revision()`](https://cttir.github.io/hyperannotatR/reference/at_annotation_revision.md),
[`at_commit_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_commit_qupflowr.md),
[`at_export_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_export_qupflowr.md),
[`at_import_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_import_qupflowr.md),
[`at_interop_capabilities()`](https://cttir.github.io/hyperannotatR/reference/at_interop_capabilities.md),
[`at_stage_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_stage_qupflowr.md)

## Examples

``` r
m <- at_interop_manifest(at_example_project())
#> Warning: URL 'https://downloads.openmicroscopy.org/bio-formats/7.3.0/artifacts/bioformats_package.jar': Timeout of 100 seconds was reached
#> Warning: cannot remove file '/home/runner/.cache/R/RBioFormats/bioformats_package_7.3.0.jar', reason 'No such file or directory'
#> Warning: URL 'https://downloads.openmicroscopy.org/bio-formats/7.3.0/artifacts/bioformats_package.jar': Timeout of 100 seconds was reached
#> Warning: cannot remove file '/home/runner/.cache/R/RBioFormats/bioformats_package_7.3.0.jar', reason 'No such file or directory'
#> Warning: URL 'https://downloads.openmicroscopy.org/bio-formats/7.3.0/artifacts/bioformats_package.jar': Timeout of 100 seconds was reached
#> Warning: cannot remove file '/home/runner/.cache/R/RBioFormats/bioformats_package_7.3.0.jar', reason 'No such file or directory'
m$annotations$annotation_revision
#> [1] "sha256:285adace363a3aedc9868919ce0e80790d2ca5d76faf12ded54675326844f1db"
m$images[[1]]$image_id
#> [1] "sha256:3fa00078c93c3a7d"
```
