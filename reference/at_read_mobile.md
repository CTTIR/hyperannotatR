# Read a mobile annotation snapshot

Inspect one closed `annotatr-mobile-v1` SQLite file without changing it
or applying annotations to a project. Reading also works for older
snapshots and standalone mobile queues without a transfer identifier.

## Usage

``` r
at_read_mobile(path, call = rlang::caller_env())
```

## Arguments

- path:

  Path to a regular, closed SQLite database.

- call:

  The calling environment, for error reporting.

## Value

An `annot_mobile` list containing `metadata` (named character),
`transfer_id` (a string or `NULL`), and the ordered data frames
`images`, `layers`, `labels`, `rois` and `previews`. The `rois` table
retains `geometry_json` and adds a `geometry` list of `sf` simple
features in level-zero pixels, with `NULL` for an empty geometry. The
`previews` table returns each entry ID, width, height and SHA-256
`digest` only.

## Details

Requires **DBI** and **RSQLite**. The reader checks the six tables,
their relationships, the pixel convention, review states and geometry.
It checks PNG headers, dimensions and chunk checksums without decoding
pixels. Text and identifiers from a snapshot remain untrusted data.

Limits include 1 GiB per database, 20,000 images, 500,000 ROIs and 64
MiB of text in total. Each image may contain up to 512 layers, 4,096
classes, 10,000 ROIs and 8 MiB of geometry. One geometry is limited to 2
MiB.

## See also

[`at_export_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_export_mobile.md)

## Examples

``` r
f <- tempfile(fileext = ".sqlite")
at_export_mobile(at_project(at_example_image("cube")), f)
at_read_mobile(f)$images
#>     entry_id queue_position status width height n_bands
#> 1 entry-0001              1   <NA>   128    128      40
unlink(f)
```
