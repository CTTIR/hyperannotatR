# Export a DNN training dataset

Tile annotated images into a portable training dataset with integer
masks, deterministic grouped splits and a complete provenance manifest.
Splits are assigned per group (by default per image, or by
`subject_id`/`sample_id` from `groups`), so tiles of one group never
occur in two splits. Masks are written as integer TIFF (or NPY) with
background `0`; class codes are shared across the dataset and instance
ids are only produced for `mask_type = "instance"`. Tiles that do not
fit the image are excluded as partial; empty and ambiguous (overlapping
labels) tiles are counted and handled by policy. Image bytes are
excluded unless `include_images = TRUE`.

## Usage

``` r
at_training_export(
  x,
  destination,
  split = NULL,
  tile_size = 256L,
  overlap = 0L,
  level = 0L,
  mask_type = c("labelled", "instance", "binary"),
  bands = NULL,
  include_images = FALSE,
  seed = 1L,
  group_by = c("image_id", "sample_id", "subject_id"),
  groups = NULL,
  fractions = c(train = 0.7, validation = 0.15, test = 0.15),
  label_map = NULL,
  empty_tiles = c("keep", "exclude"),
  mask_format = c("tiff", "npy"),
  normalization = NULL,
  overwrite = FALSE,
  call = rlang::caller_env()
)
```

## Arguments

- x:

  An
  [annot_session](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md)
  (materialised entries) or
  [annot_project](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md).

- destination:

  New dataset directory.

- split:

  Optional explicit assignment: a named list (`train`, `validation`,
  `test`) of group ids. With `group_by = "image_id"` entry ids
  (`"entry-0001"`) or entry names are accepted too and mapped to their
  image's group. `NULL` assigns groups by `fractions` and `seed`.

- tile_size:

  Tile edge length in pixels at `level`.

- overlap:

  Tile overlap in pixels (`0 <= overlap < tile_size`).

- level:

  Pyramid level.

- mask_type:

  `"labelled"`, `"instance"` or `"binary"`.

- bands:

  Band indices recorded (and written with `include_images`); every entry
  must have them. With `include_images = TRUE` all entries must share
  the same band table (`BAND_MISMATCH` otherwise).

- include_images:

  Logical; also write float32 NPY image tiles.

- seed:

  Split seed (recorded).

- group_by:

  Group column used for splitting: `"image_id"` (default), `"sample_id"`
  or `"subject_id"`.

- groups:

  Optional data frame with `entry_id` (the session's entry id, or the
  queue-position id `"entry-NNNN"`; else `name`) plus `subject_id`
  and/or `sample_id` columns (character).

- fractions:

  Named split fractions. Split names (here and in `split`) are used as
  directory names and must consist of letters, digits, `.`, `_` or `-`.

- label_map:

  Optional named integer class codes (`label = code`, codes `>= 1`);
  defaults to first-seen label order.

- empty_tiles:

  `"keep"` (default) or `"exclude"` tiles without foreground.

- mask_format:

  `"tiff"` (default) or `"npy"`.

- normalization:

  Optional list describing value normalisation applied downstream
  (recorded, not applied).

- overwrite:

  Logical; replace an existing dataset directory.

- call:

  The calling environment, for error reporting.

## Value

An `at_training_export` list: `destination`, `dataset_digest`,
`manifest`, `files` and `checks` (from
[`at_training_check()`](https://cttir.github.io/hyperannotatR/reference/at_training_check.md)).

## Details

`mask_type` uses training terminology: `"labelled"` is a semantic
class-code mask (hyperannotatR `"multiclass"`), `"instance"` has one id
per ROI (hyperannotatR `"labelled"`), `"binary"` marks foreground. The
mapping is recorded in the manifest.

Vendor annotations, predictions, propagated ROIs and entries with any
explicit review status must have `review_status = "reviewed"` before
export. Ordinary manual ROIs without a review status remain eligible.
Registered sequences require explicit subject grouping.

## See also

[`at_training_check()`](https://cttir.github.io/hyperannotatR/reference/at_training_check.md),
[`at_training_import()`](https://cttir.github.io/hyperannotatR/reference/at_training_import.md)

Other training:
[`at_training_check()`](https://cttir.github.io/hyperannotatR/reference/at_training_check.md),
[`at_training_import()`](https://cttir.github.io/hyperannotatR/reference/at_training_import.md)

## Examples

``` r
sess <- at_example_session(2)
for (i in 1:2) sess$projects[[i]] <- at_example_project()
ds <- at_training_export(sess, file.path(tempdir(), "train-example"), tile_size = 256,
                         overwrite = TRUE)
#> Warning: URL 'https://downloads.openmicroscopy.org/bio-formats/7.3.0/artifacts/bioformats_package.jar': Timeout of 100 seconds was reached
#> Warning: cannot remove file '/home/runner/.cache/R/RBioFormats/bioformats_package_7.3.0.jar', reason 'No such file or directory'
#> Warning: URL 'https://downloads.openmicroscopy.org/bio-formats/7.3.0/artifacts/bioformats_package.jar': Timeout of 100 seconds was reached
#> Warning: cannot remove file '/home/runner/.cache/R/RBioFormats/bioformats_package_7.3.0.jar', reason 'No such file or directory'
#> Warning: URL 'https://downloads.openmicroscopy.org/bio-formats/7.3.0/artifacts/bioformats_package.jar': Timeout of 100 seconds was reached
#> Warning: cannot remove file '/home/runner/.cache/R/RBioFormats/bioformats_package_7.3.0.jar', reason 'No such file or directory'
ds$manifest$counts$tiles
#> [1] 8
# Both example entries show the same picture, so they form one image
# group and land in one split: tiles of one image never leak across splits.
ds$manifest$counts$images_by_split
#> $train
#> [1] 2
#> 
#> $validation
#> [1] 0
#> 
#> $test
#> [1] 0
#> 
```
