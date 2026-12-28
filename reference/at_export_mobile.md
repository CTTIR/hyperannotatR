# Export annotations to a mobile SQLite database

Write one offline snapshot for an app that reads SQLite. The file is
unencrypted. Check identifiers, layer names, labels and any preview
pixels before sharing it. Image filenames, paths, authors, free-form
attributes, clinical context, edit logs and raw cubes are excluded.

## Usage

``` r
at_export_mobile(
  x,
  path,
  scope = c("all", "current", "complete", "flagged"),
  include_previews = FALSE,
  overwrite = FALSE,
  call = rlang::caller_env(),
  receipt_dir = NULL
)
```

## Arguments

- x:

  An
  [annot_project](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md)
  or
  [annot_session](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md).

- path:

  Output file, for example `"annotations.sqlite"`.

- scope:

  For a session, export `"all"` entries (default), the `"current"`
  entry, or just `"complete"` or `"flagged"` entries. A project accepts
  `"all"` or `"current"`. An empty selection raises an error.

- include_previews:

  Embed natural-colour PNGs from the default canvas view, at most 768
  pixels on the longest side. Requires **magick** and readable image
  pixels. Defaults to `FALSE`.

- overwrite:

  Replace a closed file after successful export. Defaults to `FALSE`.
  Close all readers and writers before replacing a database.

- call:

  The calling environment, for error reporting.

- receipt_dir:

  Optional private directory for a return to R. Pass
  `file.path(x$out_dir, "mobile-receipts")` for a session. A standalone
  project needs a stable, explicit `entry_id`. Keep the receipt on the
  trusted R host. It includes private annotation attributes and must
  never be sent to a device. The default `NULL` writes only SQLite.

## Value

The output path, invisibly.

## Details

Requires **DBI** and **RSQLite**. The exporter writes all selected
entries in one transaction, checks the database, then publishes the
closed file. Unvisited entries use the session's project checkpoint or
image and layer template. Failure on any entry cancels the entire
export.

The schema has `PRAGMA user_version = 1`. The `metadata` table holds key
and value pairs including `contract = annotatr-mobile-v1` and the
coordinate convention. Join tables by `entry_id`, adding `layer` and
`label` as needed.

- `images` holds queue position, status, width, height and band count. A
  standalone project has a NULL status and uses `entry-0001` when it has
  no safe entry ID. Repeated images in a session keep distinct IDs.

- `layers` includes empty and hidden layers. Draw in ascending order of
  `z`, `layer_order`, then `rois.roi_order`. `labels` includes unused
  labels and their colours. Boolean flags are integers (0 or 1).

- `rois` is keyed by `(entry_id, roi_id)`. `geometry_json` is a GeoJSON
  geometry in level-0 pixel coordinates, or SQL NULL for an empty
  geometry. Origin is top left, x increases rightwards and y downwards.
  `source_level` records the original pyramid level. Plane indices are
  zero-based. Unknown source strings become `"other"`. A missing review
  status becomes `"unreviewed"`. Export never confirms proposals.
  Registered observations require positive, current review under
  [`at_review_export()`](https://cttir.github.io/hyperannotatR/reference/at_import_proposals.md).

- `previews` is empty unless requested. Its `png` column contains binary
  PNG data. Scale x by preview width divided by image width and y by
  preview height divided by image height to overlay the ROIs.

## See also

[`at_read_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_read_mobile.md),
[`at_stage_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_stage_mobile.md),
[`at_commit_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_stage_mobile.md)

## Examples

``` r
p <- at_project(at_example_image("cube"), at_layer("tissue"))
p <- at_add_roi(p, "tissue", at_roi_rect(2, 4, 8, 12, "region"))
path <- tempfile(fileext = ".sqlite")
at_export_mobile(p, path)
db <- DBI::dbConnect(RSQLite::SQLite(), path, flags = RSQLite::SQLITE_RO)
DBI::dbGetQuery(db, "SELECT entry_id, label, geometry_json FROM rois")
#>     entry_id  label
#> 1 entry-0001 region
#>                                                          geometry_json
#> 1 {"type":"Polygon","coordinates":[[[2,4],[8,4],[8,12],[2,12],[2,4]]]}
DBI::dbDisconnect(db)
unlink(path)
```
