# Read a bounded stored Cubert slot or explicitly scale a native tile

Reuse an open cuvis.r session for multiple calls. Reads refer to
physical slots including gaps. This route never selects a compressed
replacement or reprocesses a measurement. It preserves frame flags and
quality planes. The legacy image backend still materialises a single
measurement.

## Usage

``` r
at_read_slot(source, slot, rows, cols, bands, quality_layout = NULL)

at_physical_tile(
  image,
  xrange = NULL,
  yrange = NULL,
  bands = NULL,
  calibration = NULL,
  policy = c("strict", "exploratory")
)
```

## Arguments

- source:

  An open cuvis.r session or a path.

- slot:

  One-based physical slot.

- rows, cols, bands:

  One-based selectors. Supply all three for slot reads. For an
  annotation image bands defaults to all bands.

- quality_layout:

  Leave `NULL` for the SDK order. To use an independently established
  stored cube layout, pass the `metadata$layout` list from a source
  reviewed with `hypervideoR::hv_quality_layout()`. It must contain
  `quality_layout = "column_major"`, the recording's `source_sha256`,
  nonempty `evidence` and the matching `sdk` version. This option hashes
  the recording on each call. The reader selects quality codes on the
  full source grid before cropping. Only the quality order changes.

- image:

  An annotation image or a result from at_read_slot.

- xrange, yrange:

  Inclusive ranges for an annotation image.

- calibration:

  List with positive scale multiplier, optional offset, value_unit
  (reflectance or radiance), verified flag and evidence string.

- policy:

  Strict conversion requires a clear Cubert frame and a quality plane.
  It masks unsupported pixels. Exploratory conversion preserves all
  scaled values for inspection, including flagged counts. Inspect the
  `valid` attribute for three-state Cubert support. Both policies
  require verified calibration. TIVITA acquisition warnings block strict
  conversion.

## Value

A stored slot record including status and quality, or a calibrated array
with units, flags, calibration digest and source quality attributes.
