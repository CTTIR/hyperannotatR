# Partner interoperability capabilities

Report what this hyperannotatR installation can exchange with a partner
package such as qupflowR, and how far each capability has been
qualified. Profiles follow the partner contract: I0 file interchange, I1
public R API, I2 the local control service (`annotatr-control-v1`) and
I3 the embeddable app object from
[`at_app()`](https://cttir.github.io/hyperannotatR/reference/at_app.md).
A profile is `"supported"` only with implementation, runtime
dependencies and qualification evidence; implemented profiles that have
not passed their tests against a real partner client are `"planned"`;
profiles whose optional runtime is missing are `"unavailable"`. Every
entry carries a `reason` when it is not supported.

## Usage

``` r
at_interop_capabilities(
  target = c("package", "hsi", "app", "control"),
  call = rlang::caller_env()
)
```

## Arguments

- target:

  One or more of `"package"`, `"hsi"`, `"app"`, `"control"`.

- call:

  The calling environment, for error reporting.

## Value

A list of class `at_capabilities` with `schema`, `schema_version`,
`annotatr_version`, `r_version`, `source_revision`, `consumer`,
`profiles` (I0-I3), `limits`, and the requested sections `package`,
`hsi`, `app`, `control`, plus `digest`: the SHA-256 of the canonical
JSON of the report without `digest` itself.

## See also

[`at_interop_manifest()`](https://cttir.github.io/hyperannotatR/reference/at_interop_manifest.md),
[`at_control_capabilities()`](https://cttir.github.io/hyperannotatR/reference/at_control_capabilities.md)

Other interop:
[`at_annotation_revision()`](https://cttir.github.io/hyperannotatR/reference/at_annotation_revision.md),
[`at_commit_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_commit_qupflowr.md),
[`at_export_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_export_qupflowr.md),
[`at_import_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_import_qupflowr.md),
[`at_interop_manifest()`](https://cttir.github.io/hyperannotatR/reference/at_interop_manifest.md),
[`at_stage_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_stage_qupflowr.md)

## Examples

``` r
caps <- at_interop_capabilities()
#> Warning: URL 'https://downloads.openmicroscopy.org/bio-formats/7.3.0/artifacts/bioformats_package.jar': Timeout of 100 seconds was reached
#> Warning: cannot remove file '/home/runner/.cache/R/RBioFormats/bioformats_package_7.3.0.jar', reason 'No such file or directory'
#> Warning: URL 'https://downloads.openmicroscopy.org/bio-formats/7.3.0/artifacts/bioformats_package.jar': Timeout of 100 seconds was reached
#> Warning: cannot remove file '/home/runner/.cache/R/RBioFormats/bioformats_package_7.3.0.jar', reason 'No such file or directory'
#> Warning: URL 'https://downloads.openmicroscopy.org/bio-formats/7.3.0/artifacts/bioformats_package.jar': Timeout of 100 seconds was reached
#> Warning: cannot remove file '/home/runner/.cache/R/RBioFormats/bioformats_package_7.3.0.jar', reason 'No such file or directory'
caps$profiles$I0$status
#> [1] "supported"
caps$digest
#> [1] "eb84767f5b84a2deac0467cb3b160d0ee615e57416cc60d97a82b76d0797479b"
```
