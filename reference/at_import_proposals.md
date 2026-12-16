# Import registered observations and review individual proposals

A project is bound to one recording, frame and slot. The transform
matrix maps zero-based source pixel centres into that frame. ROI
vertices use pixel edges, so a half-pixel translation surrounds the
transformation. Only explicit decisions can release an observation.
Editing a parent marks descendants stale. Rejected observations are
retained in the audit history.

## Usage

``` r
at_import_proposals(project, records, transforms)

at_review_observation(project, id, decision, revision, reviewer, roi = NULL)

at_review_export(project)
```

## Arguments

- project:

  An annotation project.

- records:

  List of records with id, recording_id, slot (one-based), frame_id,
  track_id, transform_id, model_id, visibility, layer and roi. Optional
  parent_id references an earlier observation in this project.

- transforms:

  Named list keyed by transform_id, each containing recording_id,
  frame_id, slot, revision, verified and an invertible 3 by 3 affine
  matrix in homogeneous coordinates. Supply reviewed transforms only.

- id:

  Observation ID.

- decision:

  One of accept, correct, reject or abstain.

- revision:

  Current
  [`at_annotation_revision()`](https://cttir.github.io/hyperannotatR/reference/at_annotation_revision.md)
  of the project.

- reviewer:

  Pseudonymous reviewer identifier.

- roi:

  Replacement ROI in target coordinates for a correction.

## Value

Updated project, or a list of positively reviewed records with ROI
geometry and current revision. Export refuses unresolved observations.
