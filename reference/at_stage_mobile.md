# Compare and accept changes from a mobile snapshot

Stage a closed SQLite return against the private export receipt and the
current R object. Inspect the changes before accepting individual IDs.

## Usage

``` r
at_commit_mobile(
  x,
  stage,
  accept = integer(),
  reviewer,
  resolve = integer(),
  delete = integer(),
  save = FALSE,
  .save = NULL,
  call = rlang::caller_env()
)

at_stage_mobile(x, path, receipt_dir = NULL, call = rlang::caller_env())
```

## Arguments

- x:

  The original
  [annot_session](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md)
  or
  [annot_project](https://cttir.github.io/hyperannotatR/reference/hyperannotatR-classes.md)
  with current edits.

- stage:

  Unmodified result of `at_stage_mobile()`.

- accept:

  Integer IDs from `stage$changes` to apply. Unselected rows are
  recorded as skipped. Accept dependent layers and labels explicitly.

- reviewer:

  Non-empty name of the person approving these changes.

- resolve:

  Accepted conflict IDs requiring a second decision.

- delete:

  Accepted deletion IDs requiring a second decision.

- save:

  If true, checkpoint the complete session in its output directory after
  checking the on-disk generation. The default returns an updated copy
  in memory. Save standalone projects with
  [`at_save_project()`](https://cttir.github.io/hyperannotatR/reference/at_save_project.md).

- .save:

  Optional session checkpoint callback for the annotation app.

- call:

  The calling environment, for error reporting.

- path:

  Path to the returned SQLite file. Keep it until commit.

- receipt_dir:

  Trusted directory used for
  [`at_export_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_export_mobile.md).
  Defaults to `file.path(x$out_dir, "mobile-receipts")` for sessions.
  Use a private location outside device uploads. The directory holds R
  objects.

## Value

`at_stage_mobile()` returns an `annot_mobile_stage` list with `base`,
`mobile`, `current` snapshots and a `changes` table with integer `id`,
`action`, `reason`, `allowed` and `conflict`. For a repeat return,
`receipt` contains the earlier decision. `at_commit_mobile()` returns
the updated object. Its `meta$mobile_returns` records decisions, the
reviewer, hashes and the previous layers of affected entries.

## Details

An ordinary export without a receipt can only be inspected with
[`at_read_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_read_mobile.md).
A transfer closes after one successful commit. A new comparison of the
same return yields the existing receipt. Use a new export for a
different return or for previously skipped edits.

Changes to locked or registered observations are blocked. A new label
affects only its project. A correction cannot inherit an old
confirmation. Pending decisions stay pending when the image is marked
complete. Review the original image before accepting a mobile decision.
The receipt is a link to a local baseline, not proof of the sender's
identity.

## See also

[`at_export_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_export_mobile.md),
[`at_read_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_read_mobile.md)

## Examples

``` r
dir <- tempfile()
s <- at_session(at_example_path("cube"), labels = "tissue", out_dir = dir)
f <- file.path(dir, "copy.sqlite")
at_export_mobile(s, f, receipt_dir = file.path(dir, "mobile-receipts"))
# After the edited file has been returned, inspect the differences.
stage <- at_stage_mobile(s, f)
stage$changes
#>  [1] id       entry_id action   layer    roi_id   label    reason   allowed 
#>  [9] conflict before   incoming current 
#> <0 rows> (or 0-length row.names)
unlink(dir, recursive = TRUE)
```
