# Read a bounded stored Cubert slot or explicitly scale a native tile

Reuse an open cuvis.r session for multiple calls. Reads refer to
physical slots including gaps. This route never selects a compressed
replacement or reprocesses a measurement. It preserves frame flags and
quality planes. The legacy image backend still materialises a single
measurement.

## Usage

``` r
at_read_slot(source, slot, rows, cols, bands)

at_physical_tile(
  image,
  xrange = NULL,
  yrange = NULL,
  bands = NULL,
  calibration = NULL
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

- image:

  An annotation image or a result from at_read_slot.

- xrange, yrange:

  Inclusive ranges for an annotation image.

- calibration:

  List with positive scale multiplier, optional offset, value_unit
  (reflectance or radiance), verified flag and evidence string.

## Value

A stored slot record including status and quality, or a calibrated array
with units, flags, calibration digest and source quality attributes.
