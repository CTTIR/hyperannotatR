# Import a label set from a standard format

Builds a rating grid from the label definitions of other annotation
tools:

## Usage

``` r
at_grid_import(
  path,
  format = c("auto", "coco", "labelstudio", "cvat"),
  technical = character(),
  layer = "labels",
  name = "Imported grid",
  call = rlang::caller_env()
)
```

## Arguments

- path:

  The file to import.

- format:

  `"auto"` (guess from the content), `"coco"`, `"labelstudio"` or
  `"cvat"`.

- technical:

  Character vector of layer names to mark as technical.

- layer:

  Layer name for formats without layers (CVAT, COCO without
  supercategory).

- name:

  The new grid's name.

- call:

  The calling environment, for error reporting.

## Value

An
[`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md)
with the default feedback questionnaire.

## Details

- `"coco"`: the `categories` of a COCO JSON file. Each `supercategory`
  becomes a layer (`layer` when absent) and each `name` a label.

- `"labelstudio"`: a Label Studio labeling configuration (XML). Each
  `PolygonLabels`, `RectangleLabels`, `BrushLabels`, `KeyPointLabels`,
  `EllipseLabels` or `Labels` tag becomes a layer named by its `name`
  attribute; each `Label` its `value`, with `background` as colour.

- `"cvat"`: a CVAT label list (JSON array, or an object with `labels`).
  Labels become a layer named `layer`; colours are kept.

## See also

Other grids:
[`at_feedback()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md),
[`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md),
[`at_grid_burn()`](https://cttir.github.io/hyperannotatR/reference/at_grid_burn.md),
[`at_grid_catalogue()`](https://cttir.github.io/hyperannotatR/reference/at_grid_catalogue.md),
[`at_grid_context_item()`](https://cttir.github.io/hyperannotatR/reference/at_grid_context_item.md),
[`at_grid_dir_save()`](https://cttir.github.io/hyperannotatR/reference/at_grid_dir_save.md),
[`at_grid_feedback_default()`](https://cttir.github.io/hyperannotatR/reference/at_grid_feedback_default.md),
[`at_grid_layer()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layer.md),
[`at_grid_layers()`](https://cttir.github.io/hyperannotatR/reference/at_grid_layers.md),
[`at_grid_question()`](https://cttir.github.io/hyperannotatR/reference/at_grid_question.md),
[`at_grid_read()`](https://cttir.github.io/hyperannotatR/reference/at_grid_read.md),
[`at_grid_table()`](https://cttir.github.io/hyperannotatR/reference/at_grid_table.md),
[`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
[`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md),
[`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)

## Examples

``` r
path <- tempfile(fileext = ".json")
writeLines('{"categories": [{"id": 1, "name": "2a", "supercategory": "burn"},
  {"id": 2, "name": "glare", "supercategory": "artefact"}]}', path)
at_grid_import(path, technical = "artefact")
#> <annot_grid> Imported grid, version 1
#>   burn [clinical]: 1 label
#>   artefact [technical]: 1 label
#>   feedback: 4 questions; clinical context: off
unlink(path)
```
