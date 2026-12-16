# Create a local registration record for a reviewed observation

Returns only the identities and geometry digest needed for the optional
qupflowR lossless mask protocol. No path, timestamp, reviewer or source
pixels are included. Keep the expected record on the trusted side.

## Usage

``` r
at_registered_record(
  project,
  id,
  source_sha256,
  interpretation_sha256,
  native_dims,
  transform
)
```

## Arguments

- project:

  An annotation project.

- id:

  Observation ID.

- source_sha256, interpretation_sha256:

  Verified lowercase SHA-256 digests of the source and interpretation.

- native_dims:

  Source width and height in pixels.

- transform:

  The same named transform entry used for proposal import.

## Value

An hsi-registration-v1 list for local R validation.
