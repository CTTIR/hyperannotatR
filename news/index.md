# Changelog

## hyperannotatR (development version)

- Return an edited SQLite copy to its original R session using
  [`at_read_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_read_mobile.md),
  [`at_stage_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_stage_mobile.md)
  and
  [`at_commit_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_stage_mobile.md).
  Pass a private `receipt_dir` to
  [`at_export_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_export_mobile.md)
  or download from a writable app session. Compare individual changes
  under Data, confirm conflicts and deletions separately and retain
  previous annotations in the receipt.

- Completing an image now leaves every proposal’s review state intact.
  Select a proposal under ROIs to confirm or reject it explicitly.
  Editing a reviewed shape or class invalidates its previous decision.

- [`at_export_mobile()`](https://cttir.github.io/hyperannotatR/reference/at_export_mobile.md)
  and the app’s Export tab write a single SQLite database for offline
  use. It contains layer styles, label colours, level-0 ROI geometry and
  review status. PNG previews are optional. The file is unencrypted and
  omits source filenames, paths and authors.

- `at_read_slot(mode = "raw")` explicitly reconstructs Cubert sensor
  counts. Image reads report a missing stored cube without selecting a
  preview or reprocessing the measurement.

- [`at_compare_mask_counts()`](https://cttir.github.io/hyperannotatR/reference/at_compare_mask_counts.md)
  identifies nonempty annotations with missing reference rows, records
  unresolved pixels and checks per-class counts.

- [`at_resolve_masks()`](https://cttir.github.io/hyperannotatR/reference/at_resolve_masks.md)
  requires an explicit policy for repeated class masks and retains
  missing votes, disagreement and layer identities. The exclusive policy
  removes pixels shared by competing classes.

- Read `SpecCube.dat` with or without a recording prefix, including in
  the batch queue. ENVI headers take precedence. Only a named recording
  can select a companion log, which must respect the app folder
  boundary.

- Run the reproducible analysis guide from any working directory. All
  eight synthetic inputs are installed and checked against independent
  fixtures.

- [`at_read_slot()`](https://cttir.github.io/hyperannotatR/reference/at_read_slot.md)
  accepts a reviewed Cubert quality layout for one recording and SDK
  version. The default keeps SDK order.

- Registered observations now invalidate every descendant across layers.
  Export requires a reviewed lineage and a complete native footprint.
  All eight guides add worked examples with executable checks.

- [`at_physical_tile()`](https://cttir.github.io/hyperannotatR/reference/at_read_slot.md)
  now requires a clear Cubert frame and a quality plane by default. It
  masks unsupported pixels and retains the quality codes. Use
  `policy = "exploratory"` to inspect flagged values after verified
  scaling. TIVITA tiles retain their original acquisition evidence.

- The annotation app groups the queue, drawing surface and layer
  settings into named regions. The queue moves above the canvas on
  smaller screens. The quickstart now measures three bands in the
  bundled ENVI cube.

- Training export refuses unresolved vendor, propagated and predicted
  ROIs before writing files. Explicit review states must be reviewed.
  Existing manual ROIs without a review state remain eligible.

- Validate the three integer dimensions of standard SpecCube files,
  preserve row direction in the spatial identity and distinguish missing
  mode evidence.

- Use
  [`at_read_slot()`](https://cttir.github.io/hyperannotatR/reference/at_read_slot.md)
  for bounded Cubert reads with quality planes and
  [`at_physical_tile()`](https://cttir.github.io/hyperannotatR/reference/at_read_slot.md)
  for a verified one-time conversion of native values.

- Registered proposals now support explicit review, stale revision
  refusal, dependent invalidation, review export and a local
  registration record. Sequence training requires subject grouping.

- Rating grids
  ([`at_grid()`](https://cttir.github.io/hyperannotatR/reference/at_grid.md))
  define the annotation scheme of a study in two dimensions: clinical
  layers drawn as filled areas and technical layers (for example areas
  not captured orthogonally, reflections, shadows) drawn hatched with a
  dashed outline on top.
  [`at_grid_burn()`](https://cttir.github.io/hyperannotatR/reference/at_grid_burn.md)
  is a ready grid for burn depth assessment. Grids are versioned,
  written and read as JSON or XLSX
  ([`at_grid_write()`](https://cttir.github.io/hyperannotatR/reference/at_grid_write.md),
  [`at_grid_read()`](https://cttir.github.io/hyperannotatR/reference/at_grid_read.md)),
  and label sets can be imported from COCO categories, Label Studio
  configurations and CVAT label lists
  ([`at_grid_import()`](https://cttir.github.io/hyperannotatR/reference/at_grid_import.md)).
  [`at_session_grid()`](https://cttir.github.io/hyperannotatR/reference/at_session_grid.md)
  applies a grid to a session without removing any ROI;
  [`at_grid_dir_save()`](https://cttir.github.io/hyperannotatR/reference/at_grid_dir_save.md)
  and
  [`at_grid_dir_load()`](https://cttir.github.io/hyperannotatR/reference/at_grid_dir_save.md)
  share grid versions between app instances.

- Grid layers come in three kinds: the object of interest (drawn as an
  outline below the rest, for example the body region), clinical
  findings and technical aspects.
  [`at_grid_catalogue()`](https://cttir.github.io/hyperannotatR/reference/at_grid_catalogue.md)
  provides standard labels for body regions: ICD-10 burns by region (T20
  to T25) and the AO/OTA bones and regions 1 to 9, in English or German;
  the Rating grid page can fill a new layer from them.
  [`at_grid_burn()`](https://cttir.github.io/hyperannotatR/reference/at_grid_burn.md)
  starts with such an object layer.

- Clinical context can hold several items per image (for example the
  time after admission and the outcome). Which items raters may reveal,
  their labels and whether a reveal needs confirmation (for unblinding
  information) are set in the grid
  ([`at_grid_context_item()`](https://cttir.github.io/hyperannotatR/reference/at_grid_context_item.md))
  and on the Rating grid page; each reveal is recorded with rater, item
  and time.

- Flag feedback can carry attachments.

- **TIVITA SpecCubes are now shown the right way up.** SpecCubes store
  image rows bottom-up; the reader previously returned them as stored,
  so the cube appeared vertically mirrored against the acquisition’s RGB
  image and HyperGUI. `at_tivita_profile(row_order = "bottom_up")` (the
  default) now returns rows top-down; `row_order = "top_down"` keeps the
  old reading. ROIs drawn on SpecCubes with earlier versions refer to
  the mirrored grid and must be flipped (`y' = height - y`) to match the
  RGB image.

- Model proposals: ROIs with `source = "model_proposal"` are drawn
  dashed and listed in the image status line; completing the image
  confirms them (`review_status = "reviewed"`, `reviewed_by`,
  `reviewed_at`).

- Object-of-interest regions are drawn as a strong outline with a light
  halo and a name tag (`at_style(pattern = "outline")`). The Annotate
  page gives the canvas the window height and a wider column, and the
  layer list uses the full panel width.

- The Workflow page is a picture flowchart of the six steps, with the
  full tool reference folded under “Details”.

- [`at_style()`](https://cttir.github.io/hyperannotatR/reference/at_style.md)
  gains `pattern = "hatched"`, drawn by the canvas as diagonal hatching
  with a dashed outline.

- The app has a new **Rating grid** page between Dashboard and Annotate
  to build the grid (layers, labels, colours, clinical context setting),
  save it as a new version, download and upload it as JSON or XLSX, and
  import labels from other tools. While a grid is in use, the Annotate
  page only selects layers and labels and can hide a dimension; it no
  longer adds them.

- On the Annotate page the layers form a list: selecting a layer opens
  its labels directly below it. A display option shows the annotations
  of all layers, of the current layer only, or of the current and the
  previous layer.

- **Flag** opens a structured feedback form (reason, affected area,
  confidence, use in the analysis, note). The answers are saved with the
  image, which is marked as flagged; read them with
  [`at_feedback()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md).
  Screenshots, PDF or text files can be attached; they are stored in the
  session’s `feedback/` folder and listed with the feedback.

- Optional clinical context per image
  ([`at_session_context()`](https://cttir.github.io/hyperannotatR/reference/at_session_context.md)),
  such as the time of the image relative to admission, is hidden by
  default on the Annotate page. Each reveal is recorded with rater and
  time
  ([`at_context_log()`](https://cttir.github.io/hyperannotatR/reference/at_feedback.md)).
  The app takes the rater’s name from the option `hyperannotatR.rater`
  and a shared grid folder from `hyperannotatR.grid_dir`.

## hyperannotatR 0.4.0

This release collects the unreleased 0.3.1 changes below and prepares
the package for a first CRAN submission.

- The maintainer address is now <raban.heller@uni-ulm.de>, and the
  package declares British English (`Language: en-GB`), which its
  documentation uses.

- The version is consistent across `DESCRIPTION`, `CITATION.cff`,
  `.zenodo.json`, the canvas style dependency and the README.

- The source package ships only the logo files that the help pages and
  the README use, and the full app-server test scenarios are skipped on
  CRAN (they still run in continuous integration).

- Tests that need a file symbolic link are skipped on Windows systems
  that do not allow R to create one, such as the CRAN and win-builder
  machines, instead of failing. They still run wherever such links can
  be made.

- Detect links in handoff and export paths on Windows, including
  dangling links and directory junctions, without relying on
  [`Sys.readlink()`](https://rdrr.io/r/base/Sys.readlink.html). Inspect
  resolved ENVI companions and source metadata before reading so a valid
  linked payload is not mistaken for an empty file.

- Support the metadata accessor’s call-name convention in RBioFormats
  1.2.0 without changing OME axes, calibration or source-identity
  checks. Keep independent integrity oracles available on R versions
  before 4.5.

- TIVITA source descriptors include the selected profile sidecar.
  Changing, removing or superseding that profile, or introducing a
  preferred ENVI header or payload, now refuses stale pixel access.
  Older projects whose decoding provenance cannot be verified require
  [`at_relink_source()`](https://cttir.github.io/hyperannotatR/reference/at_relink_source.md);
  their annotations remain available.

- Repeated reads of a closed image reuse its cache and update its read
  counters correctly. Source freshness is checked before cached pixels
  are returned.

- Band operations reject fractional or non-finite band indices.
  Raw-value conversion requires finite numeric dark and white reference
  vectors; factors and infinite references no longer produce misleading
  values.

- Partner commits retain in-memory image pixels and stage the project
  and receipt together. Ordinary publication failures roll back both
  files. Replays check the current saved revision and canonical
  destination; conflicting state is refused. Publication is not
  crash-atomic, and callers must serialise writes to one destination.

- Failed control-service startup cleans up its own listener, timer,
  token and registration. Independent control instances can use the same
  client commit key without colliding.

- Restricted app folder loading checks canonical image and known
  companion paths before opening them. External symlinks are refused and
  directory cycles no longer duplicate queue entries. Rejected inputs
  preserve the existing queue and annotations.

- Restricted staged imports check handoff entries and mask legend
  sidecars before parsing them, refusing external companion links
  without reading their contents.

- Control-service staging and session loading apply the same
  explicit-root checks to known image and import companions. Each
  control instance uses its negotiated root independently of the app’s
  folder option; rejected requests preserve the current session and
  annotations.

- Masks validate dimensions before allocation and apply a conservative
  32-byte-per-pixel working-array estimate to
  `hyperannotatR.max_read_bytes` (default 1 GiB). This is a per-grid
  check, not an RSS or aggregate mask-stack limit. Trusted callers may
  raise it.

- Candidate citation metadata no longer claims an unregistered Zenodo
  DOI or a release date. Test development uses testthat 3.3.2 or newer.

- Core examples and export tests use the bundled ENVI cube without
  optional PNG/TIFF readers. Reader-specific prerequisites and
  unavailable-reader diagnostics are checked explicitly. CI coverage now
  has an 85% floor.

- Standardise the named v5 package logo across README, documentation
  pages and available application headers, with matching light and dark
  artwork.

- The calibration panel now accepts a global reference length in mm and
  an image-specific override for each reference label. **Use global
  default** removes an override. Global changes preserve image
  overrides, reach existing and new queue images, and survive saving and
  reopening. Estimated scales show their source; blank, non-finite and
  non-positive entries are rejected.

- Calibration layers can store per-label assumed lengths with
  `reference_assumptions_mm = list(label = 2)`. From three valid
  repeats, the panel calculates an explicitly estimated mm/pixel scale
  for that image. Assumptions persist with the layer; geometry and image
  calibration stay in their original units. The estimate updates when
  measurements change.

- The annotation tools are grouped into Navigate, Draw & mark, Measure &
  detect, and Edit & reuse. Every button has a local icon, a readable
  English name and a tooltip. Tool settings remain contextual, keyboard
  help is collapsible, and updated styles bypass older browser caches.

- The Distance tool records a straight line from two clicked endpoints.
  Layers with `role = "calibration_reference"` select this tool by
  default and show per-label repeated lengths in image pixels. The mean
  and sample standard deviation appear from three valid measurements;
  five are recommended. Saved endpoints survive resume, undo and redo.
  Reference layers are not copied between images and do not assign a
  physical scale.

- Canvas script URLs now change with their contents, preventing browsers
  from retaining older drawing code after a local app update at the same
  version.

- The annotation app offers three point marker display sizes and three
  fixed round-area diameters (5, 10 and 20 image pixels), plus
  drag-to-size circles. Point sizes persist per ROI without changing
  their single-pixel masks.

- A reflection wand proposes the connected bright region around a
  clicked pixel. Tight, normal and broad extent settings are available.
  Proposals require explicit review and acceptance, preserve holes and
  pixel alignment, and are cleared when the image, annotation target or
  view changes.

- [`at_plot_project()`](https://cttir.github.io/hyperannotatR/reference/at_plot_project.md),
  [`at_plot_overlay()`](https://cttir.github.io/hyperannotatR/reference/at_plot_overlay.md),
  [`at_plot_summary()`](https://cttir.github.io/hyperannotatR/reference/at_plot_summary.md)
  and
  [`at_plot()`](https://cttir.github.io/hyperannotatR/reference/at_plot.md)
  for a layer colour each label with the colour of its layer’s style, as
  masks and the app already do. Before, they cycled the default palette
  in ROI order, so a colour set with
  [`at_style()`](https://cttir.github.io/hyperannotatR/reference/at_style.md)
  was ignored and a plot could disagree with the mask of the same
  project.

- [`at_plot_spectrum()`](https://cttir.github.io/hyperannotatR/reference/at_plot_spectrum.md)
  draws each min-max ribbon in the colour of its own lines; the ribbon
  could take the colour of another group. Spectra and ROI outlines use
  the colour-blind-safe Okabe-Ito palette instead of the default hues
  (viridis for more than eight groups).

- Plot functions validate their arguments: `bands` and `rgb` in
  [`at_plot_image()`](https://cttir.github.io/hyperannotatR/reference/at_plot_image.md)
  must select existing bands (or wavelengths of a spectral cube),
  `alpha` lies between 0 and 1, `show_labels`, `legend` and `ribbon` are
  single logicals, and
  [`at_plot_spectrum()`](https://cttir.github.io/hyperannotatR/reference/at_plot_spectrum.md)
  requires the columns of an extraction table. A wrong value now fails
  with a classified `at_validation_error` instead of a subscript or
  coercion error. A `rgb` vector that is not of length three is
  rejected; it was silently ignored.

- [`at_plot_overlay()`](https://cttir.github.io/hyperannotatR/reference/at_plot_overlay.md)
  draws every outline and point marker on a white casing, so each label
  colour stays legible on any image, including the neutral grey that
  opens the default palette.

- [`at_read_rois_csv()`](https://cttir.github.io/hyperannotatR/reference/at_read_rois_csv.md)
  reports an empty file and a `geometry` column that is not valid WKT as
  validation errors that name the file.

- [`at_load_project()`](https://cttir.github.io/hyperannotatR/reference/at_load_project.md),
  [`at_load_session()`](https://cttir.github.io/hyperannotatR/reference/at_load_session.md)
  and
  [`at_read_mask()`](https://cttir.github.io/hyperannotatR/reference/at_read_mask.md)
  report a file that is not RDS as a validation error that names the
  file, instead of “unknown input format”.

- A style from
  [`at_style()`](https://cttir.github.io/hyperannotatR/reference/at_style.md)
  prints as a compact summary instead of a raw list, and the summary of
  an unnamed project prints `(unnamed)` instead of `NA`.

- [`at_mask_agreement()`](https://cttir.github.io/hyperannotatR/reference/at_mask_agreement.md)
  cites the primary sources of the Dice coefficient, the Jaccard index
  and Cohen’s kappa, and
  [`at_style()`](https://cttir.github.io/hyperannotatR/reference/at_style.md)
  the published source of the Okabe-Ito palette.

- App notifications wrap a long folder path inside the notification
  instead of clipping it at the right edge.

- The figures of the README and of the masks vignette carry alternative
  text.

- The backend availability tests expect the Cubert backend only where
  the `cuvis.r` package and its vendor SDK are both usable. They failed
  on a machine with `cuvis.r` installed but without the SDK.

- Help pages and vignettes use British spelling throughout (“greyscale”,
  “serialise”, “normalise”, “pre-existing”, “dialogue”). Values and
  messages of the package, such as the `"grayscale"` image kind, and
  quoted titles of references are unchanged.

- `CITATION.cff` and `.zenodo.json` name the author as R. Heller.

## hyperannotatR 0.3.0

- Renamed the R package to hyperannotatR and focused its scope on HSI.
  Existing at\_\* APIs, object classes and saved version fields are
  retained. Microscopy cell annotation and correction are owned by
  segmantR.
- Options are renamed from `annotatR.*` to `hyperannotatR.*`: the 0.2.0
  options `author`, `cache_size`, `max_tile_bytes` and `tiff_timeout`,
  and the new ones listed below. The old names are no longer read.

This release also ports the roadmap fixes (work packages T00–T14,
findings A01–A33, previously on the unmerged `improve/roadmap` branch)
onto the 0.2.0 code base and adds the fixes from a full audit of 0.2.0
that included real-browser checks of the app. Several results change;
see *Behaviour changes*. The finding register and evidence are in
`planning/` (not part of the package).

### Behaviour changes

- PNG and JPEG images read through magick returned scrambled pixels:
  magick’s [`as.integer()`](https://rdrr.io/r/base/integer.html) already
  transposes its bitmap and hyperannotatR transposed it again. Every
  value taken from such an image (canvas display, plots, extraction,
  spectra, masks of derived data, training tiles) was wrong. Pixels now
  match an independent decoder exactly; grey+alpha PNGs keep their
  alpha.
- [`at_rois()`](https://cttir.github.io/hyperannotatR/reference/at_rois.md)
  reports coordinates at level 0: its `level` column is always 0 and the
  stored level moved to a new `source_level` column. Implicit level
  changes
  ([`at_rois()`](https://cttir.github.io/hyperannotatR/reference/at_rois.md),
  `at_roi_area(level =)`, masks, extraction, distances and exports) use
  the image’s real pyramid and fail with `PYRAMID_REQUIRED` without one;
  [`at_roi_rescale()`](https://cttir.github.io/hyperannotatR/reference/at_roi_rescale.md)
  remains the explicit power-of-two conversion, and its `from_level`
  must equal the ROI’s level. Set operations and predicates on ROIs at
  different levels take `image =` or fail with `MIXED_LEVELS`.
- GeoJSON, CSV and QuPath writers record the level of the coordinates
  they write (`level`, plus `source_level` and
  `coordinate_schema = "annotatR-pixel-level-v1"`), so round trips at
  any level are exact (A06). Files without the schema marker and with a
  nonzero `level` are ambiguous and now error unless
  `coordinate_level =` or `legacy_levels = "recorded"` is given.
- A point covers the pixel holding it under the documented half-open
  rule: `(5, 5)` now selects pixel `[6, 6]`, and points at `x = 0` or
  `y = 0` no longer vanish. Masks, extraction and the rectangle fast
  path agree; the fast path no longer fills right triangles as
  rectangles (A05, A15).
- TIFF reads return stored sample values (A26): the multiplex example
  now holds 0–58981 instead of 0–0.9. Unsupported 32-bit integer and
  64-bit float TIFFs and planar-separate TIFFs, which decoded as mostly
  zeros, are refused (`TIFF_UNSUPPORTED`, A35), as are TIFFs whose pages
  are equal-sized (ambiguous bands or pyramid; `TIFF_AMBIGUOUS`). PNG
  and JPEG require magick.
- Masks carry validated metadata (encoding, background, grid, source)
  and complete legends. A background code that collides with a
  foreground code is refused (A17); RDS legends survive import (A19);
  bitfield statistics count overlapping memberships (A20);
  `overlap = "bitor"` assigns power-of-two class codes, needs
  `background = 0` (at most 31 classes) and is refused for labelled
  masks (`INVALID_OVERLAP`). Agreement validates grids, sources and
  codebooks: conflicting codebooks are refused unless
  `code_alignment = "by-label"` (or `"by-id"` for instance maps) remaps
  them, and annotated masks whose source cannot be verified need
  `alignment = "assert"`.
- Extraction gains `nonfinite =`: by default (`"propagate"`) any
  non-finite sample makes the affected ROI/band statistics `NA`,
  `"omit"` uses finite samples only and reports valid and invalid
  counts, and `"error"` refuses them. Unknown layer names are an error
  instead of an empty result.
- `at_roi_area(units = "physical")` refuses a scalar ROI `pixel_size`
  attribute: give `c(x, y)` or pass `image =` to use its calibration.
  `at_mask_stats(pixel_size =)` accepts one value for square pixels.
- An explicitly supplied choice vector
  (e.g. `units = c("px", "physical")`) is an error instead of silently
  using its first element.
- Sessions get their own default `out_dir` (a unique temporary folder)
  and saves are atomic. The default session path honours
  `overwrite = FALSE` (A23). Saved projects store a source descriptor
  instead of pixels and reopen their images on load (A01).
- Export files are named by stable queue-entry stems, so images sharing
  a file name no longer overwrite each other (A08); receipts carry
  `entry_id`.
- The default display of an 8-bit image (canvas and plots) shows its
  stored values; contrast stretching remains for deeper and multichannel
  data and for explicitly chosen views.

### Identity, persistence and coordinates

- Queue entries have stable identities (`entry_id`, `export_stem`); ROI
  ids are re-minted until unique across a project and after a restart
  (A07); tile caches are keyed by read identity, so equal relative
  paths, replaced files or re-reads with other options never share
  pixels (A09).
- New
  [`at_inspect_saved()`](https://cttir.github.io/hyperannotatR/reference/at_inspect_saved.md),
  [`at_inspect_source()`](https://cttir.github.io/hyperannotatR/reference/at_inspect_source.md)
  and
  [`at_relink_source()`](https://cttir.github.io/hyperannotatR/reference/at_relink_source.md)
  inspect checkpoints and relink moved sources; legacy 0.1 files
  migrate.
- Per-ROI mask exports use the project’s real pyramid (A21); plots align
  ROIs with downsampled images and choose the finest pyramid level that
  fits (A18); empty or lower-dimensional set-operation results stay
  valid areal geometries.
- Errors from persistence and exports are classified conditions with
  codes (for example `WRITE_FAILED`, `PATH_OUTSIDE_ROOT`,
  `IDENTITY_MISMATCH`).

### Readers and interchange

- ENVI keeps the full signed and unsigned 32-bit range (A30), bounds
  header reads (fixed 1 MiB) and payload reads
  (`options(hyperannotatR.max_read_bytes)`, default 1 GiB), and requires
  `data type`. NPY reading is strict and NPY writing refuses values
  outside the chosen type (A13, A28).
- New
  [`at_image_capabilities()`](https://cttir.github.io/hyperannotatR/reference/at_image_capabilities.md)
  and
  [`at_close_image()`](https://cttir.github.io/hyperannotatR/reference/at_close_image.md);
  OME-TIFF keeps its axes, calibration and series (A27; needs
  RBioFormats, not verified on all hosts).
- QuPath native feature arrays, current class colours and pre-0.4
  measurement arrays are read (A31). Contradictory duplicate fields,
  conflicting colours or object types and repeated ROI ids are refused,
  while identical duplicates (as QuPath 0.7.0 writes them) are accepted.
  Source and mask metadata keys are matched exactly and duplicated
  provenance keys are refused (A33). GeoJSON accepts bare arrays and
  single features; CSV keeps text columns and 17-digit coordinates.

### Partner interop and control service

- Contract families are version 1.1 (readers accept any 1.x). Handoff
  paths are checked against the verified inventory, entries use stable
  ids, minted ids are staged as new ROIs, locked target layers produce
  conflicts, and dates and other attribute types serialise safely.
  Tokens require `/dev/urandom` or the openssl package.
- The control service shuts down on expiry, ignores HTTP proxies,
  applies a commit only after a successful save, refuses `session.load`
  over unsaved work unless `discard_unsaved`, bounds request bodies,
  records and mask previews, and never returns absolute paths to
  clients.

### App and canvas

- Every browser action carries the entry and revision it was made on;
  stale actions are rejected, so edits can no longer land on another
  image (A02–A04, A11, A12). Shift+Enter saves synchronously under the
  right entry.
- A reload or a second tab continues the in-memory session; before
  replacing a session file that holds other work the app keeps a
  `.previous.rds` copy.
- Label colours are drawn; drawings stay dashed until accepted; polygons
  finish on the first vertex or a double-click (including slow system
  double-click settings) and Escape cancels; pointer, touch and
  high-density displays are supported; holes and multipolygons render
  and hit-test correctly (A24); each canvas instance routes its own
  messages (A25). Clicking a canvas that is partly scrolled out of view
  no longer scrolls the page under the pointer.
- Mask overlays reach the app canvas (module proxies were
  mis-addressed), mask previews show the whole image in image
  coordinates, and error notices are plain text.
- One save badge with a checkpoint line that warns about temporary
  folders; keyboard shortcuts work after clicking a toolbar button and
  are inactive in dialogs and off the Annotate page.
  `options(hyperannotatR.app_root)` restricts the folders the Data page
  may open.

### Packaging and documentation

- `digest` moved to Imports; `bslib (>= 0.6.0)`; `png` and `openssl`
  added to Suggests; `scales` dropped. The app logo ships again (it was
  build-ignored).
- New vignette *Reproducible analysis*; vignettes and README describe
  the shipped behaviour (memory and window-read claims, keyboard table,
  coordinate levels).

### Earlier development changes

- Stopping a local control listener now cancels its pending expiry
  callback. This releases the stopped service and prevents subsequent
  Shiny module tests from waiting for the old expiry time.
  Active-service expiry is preserved.

- TIFF image reads, TIFF mask imports and the TIFF raster fallback now
  decode in a clean R subprocess to avoid native callback failures after
  ImageMagick has been used. Pixel values, attributes and
  caller-specific conversions are preserved. Decoding requires an
  executable `Rscript` and writable temporary storage. Set
  `options(hyperannotatR.tiff_timeout = 120L)` to control the timeout in
  whole seconds (default 120). Failed or timed-out decoding returns an
  error. This remains eager decoding; isolation does not provide bounded
  image memory or native window reads.

## hyperannotatR 0.2.0

A partner contract for the qupflowR package, a testable app builder with
an optional local control service, hyperspectral metadata and windowed
readers, and deep-learning training datasets. The existing API, S3
classes and files remain compatible; behaviour changes are listed under
*Changes*.

### Partner interoperability (qupflowR)

- [`at_interop_capabilities()`](https://cttir.github.io/hyperannotatR/reference/at_interop_capabilities.md)
  reports the I0-I3 profiles with `status`, `implemented`, `available`
  and `reason`, limits, formats, HSI backends and a capability digest.
  Direct control (I2) and embedding (I3) are reported as `planned` until
  they are qualified against a real qupflowR client.
- [`at_interop_manifest()`](https://cttir.github.io/hyperannotatR/reference/at_interop_manifest.md)
  writes a sanitised `annotatr-handoff-v1` manifest: content-derived
  image ids, dimensions, levels, planes, coordinate convention, band
  tables, HSI value semantics, calibration/transform digests and
  annotation revisions, without local paths.
  [`at_annotation_revision()`](https://cttir.github.io/hyperannotatR/reference/at_annotation_revision.md)
  gives the content revision partners use as `expected_revision`.
- [`at_export_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_export_qupflowr.md)
  writes a staged, SHA-256-inventoried handoff directory (QuPath
  GeoJSON, GeoJSON, integer masks with legends, NPY, CSV, RDS, HSI
  manifest). Its digest follows qupflowR’s canonical-JSON bundle digest
  rule.
- [`at_import_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_import_qupflowr.md)
  verifies inventory, schema, major version, id joins, labels, mask
  dimensions and legends, and returns namespaced hyperannotatR objects
  with a conversion report.
- [`at_stage_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_stage_qupflowr.md)
  and
  [`at_commit_qupflowr()`](https://cttir.github.io/hyperannotatR/reference/at_commit_qupflowr.md)
  apply partner changes as an explicit, revision-checked, idempotent
  diff that never overwrites reviewed or locked annotations.
- JSON Schemas ship under `inst/schema/` and are enforced by a small
  built-in validator. Errors are classified (`at_validation_error`,
  `at_conflict_error`, `at_io_error`, `at_protocol_error`,
  `at_auth_error`, `at_limit_error`, `at_capability_error`) with
  machine-readable `code`s.

### App builder and control service

- [`at_app()`](https://cttir.github.io/hyperannotatR/reference/at_app.md)
  builds the annotation app as a `shiny.appobj` from explicit arguments;
  all app code now lives in `R/`.
  [`at_annotate()`](https://cttir.github.io/hyperannotatR/reference/at_annotate.md)
  is a launcher around it and no longer passes the session through
  [`options()`](https://rdrr.io/r/base/options.html).
  `inst/shiny/hyperannotatR/app.R` remains as a thin compatibility
  wrapper.
- [`at_control_start()`](https://cttir.github.io/hyperannotatR/reference/at_control_start.md),
  [`at_control_stop()`](https://cttir.github.io/hyperannotatR/reference/at_control_stop.md),
  [`at_control_close()`](https://cttir.github.io/hyperannotatR/reference/at_control_close.md),
  [`at_control_connect()`](https://cttir.github.io/hyperannotatR/reference/at_control_connect.md),
  [`at_control_capabilities()`](https://cttir.github.io/hyperannotatR/reference/at_control_capabilities.md),
  [`at_control_state()`](https://cttir.github.io/hyperannotatR/reference/at_control_state.md),
  [`at_control_events()`](https://cttir.github.io/hyperannotatR/reference/at_control_events.md),
  [`at_control_command()`](https://cttir.github.io/hyperannotatR/reference/at_control_command.md)
  and
  [`at_control_request_status()`](https://cttir.github.io/hyperannotatR/reference/at_control_request_status.md)
  implement `annotatr-control-v1`: loopback only, expiring bearer token
  (never in URLs, logs, manifests or RDS), size and path limits,
  monotonic state revision, event cursors with resync, idempotent typed
  commands and response-loss recovery. There is no code-evaluation
  endpoint.
- New app panels: band / pseudo-RGB / band-operation display, cube and
  calibration status, pixel, ROI and layer spectra, raw region download,
  mask overlay on the canvas, staged-patch review with commit/discard,
  and a read-only/unsaved/staged/committed status badge. New `probe` and
  `select` canvas tools and
  [`at_canvas_set_selection()`](https://cttir.github.io/hyperannotatR/reference/at_canvas_set_selection.md).

### Hyperspectral cubes

- [`at_hsi_meta()`](https://cttir.github.io/hyperannotatR/reference/at_hsi_meta.md),
  [`at_read_stats()`](https://cttir.github.io/hyperannotatR/reference/at_read_stats.md),
  [`at_convert_values()`](https://cttir.github.io/hyperannotatR/reference/at_convert_values.md),
  [`at_band_operations()`](https://cttir.github.io/hyperannotatR/reference/at_band_operations.md)
  and
  [`at_band_view()`](https://cttir.github.io/hyperannotatR/reference/at_band_view.md).
- [`at_bands()`](https://cttir.github.io/hyperannotatR/reference/at_bands.md)
  gains `fwhm`, `order` and `wavelength_status` columns; missing or
  duplicated wavelengths are flagged, never interpolated.
- The ENVI reader validates the header and payload length, honours
  `header offset` (a sentinel header byte no longer becomes a pixel),
  supports uint32, keeps FWHM, band names, ignore value, scale factor
  and gain/offset values, and reads windows by seeking instead of
  loading the cube.
- TIVITA SpecCubes are read through
  [`at_tivita_profile()`](https://cttir.github.io/hyperannotatR/reference/at_tivita_profile.md)
  or a `<cube>.tivita.json` sidecar with windowed reads; a file that
  matches no declared profile is refused.
- The Cubert backend was rewritten against the `cuvis.r` 0.1.0 API (the
  previous call did not exist) and records SDK, processing mode and
  calibration provenance;
  [`at_cubert_export_envi()`](https://cttir.github.io/hyperannotatR/reference/at_cubert_export_envi.md)
  writes the portable ENVI fallback. Without the SDK the backend reports
  itself unavailable.
- A TIFF is spectral only with declared `wavelengths`.
- [`at_tile()`](https://cttir.github.io/hyperannotatR/reference/at_tile.md)
  enforces `options(hyperannotatR.max_tile_bytes)`; app previews read
  only the displayed bands.

### Training datasets

- [`at_training_export()`](https://cttir.github.io/hyperannotatR/reference/at_training_export.md),
  [`at_training_check()`](https://cttir.github.io/hyperannotatR/reference/at_training_check.md)
  and
  [`at_training_import()`](https://cttir.github.io/hyperannotatR/reference/at_training_import.md):
  grouped leakage-free splits, integer tile masks with complete legends,
  band and transform provenance, independent dataset checks, and staged
  prediction import that never overwrites reviewed annotations.

### Changes

- [`at_write_qupath()`](https://cttir.github.io/hyperannotatR/reference/at_write_qupath.md)
  now writes the QuPath 0.4+ dialect by default (`objectType`,
  `classification.color`, UUID feature ids plus hyperannotatR ids in
  `properties.metadata`), verified with QuPath 0.7.0. Use
  `dialect = "legacy"` for the 0.1 form.
  [`at_read_qupath()`](https://cttir.github.io/hyperannotatR/reference/at_read_qupath.md)
  reads both, including derived classes, measurements, planes, nuclei
  and ellipse flags.
- GeoJSON writers use 17 significant digits so coordinates round-trip
  exactly.
- [`at_roi_circle()`](https://cttir.github.io/hyperannotatR/reference/at_roi_circle.md)
  and
  [`at_roi_ellipse()`](https://cttir.github.io/hyperannotatR/reference/at_roi_ellipse.md)
  record `attributes$shape`.
- Numeric choice arguments such as `bits = 8L` and `connectivity = 4L`
  are accepted; argument validation errors now carry class
  `at_validation_error`.
- Navigating in the app keeps the edited project in its own queue entry,
  and Shift+Enter stores the current project before advancing.
- App export file names are sanitised and unique.
- `R CMD build` excludes a local
  `inst/shiny/hyperannotatR/hsi-workbench/` directory.

## hyperannotatR 0.0.1

Initial development release.

### Images and backends

- [`at_read_image()`](https://cttir.github.io/hyperannotatR/reference/at_read_image.md)
  reads an image into a lightweight `annot_image` handle, auto-detecting
  the backend.
  [`at_tile()`](https://cttir.github.io/hyperannotatR/reference/at_tile.md)
  is the universal `[y, x, band]` tile accessor. Six backends ship
  (`raster`, `tiff`, `ometiff`, `cuvis`, `tivita`, `envi`); register
  more with
  [`at_backend_register()`](https://cttir.github.io/hyperannotatR/reference/at_backend_register.md).
- The `tivita` backend reads bare Diaspective Vision TIVITA
  `*_SpecCube.dat` cubes directly (big-endian float32, 640x480x100,
  500-995 nm), in addition to ENVI-conformant exports; such cubes also
  auto-detect.
- Accessors:
  [`at_dims()`](https://cttir.github.io/hyperannotatR/reference/at_dims.md),
  [`at_n_levels()`](https://cttir.github.io/hyperannotatR/reference/at_n_levels.md),
  [`at_n_bands()`](https://cttir.github.io/hyperannotatR/reference/at_n_bands.md),
  [`at_bands()`](https://cttir.github.io/hyperannotatR/reference/at_bands.md),
  [`at_wavelengths()`](https://cttir.github.io/hyperannotatR/reference/at_wavelengths.md),
  [`at_is_spectral()`](https://cttir.github.io/hyperannotatR/reference/at_is_spectral.md),
  [`at_is_pyramidal()`](https://cttir.github.io/hyperannotatR/reference/at_is_pyramidal.md),
  [`at_pixel_size()`](https://cttir.github.io/hyperannotatR/reference/at_pixel_size.md),
  [`at_meta()`](https://cttir.github.io/hyperannotatR/reference/at_meta.md).

### Regions of interest and geometry

- Constructors
  [`at_roi_point()`](https://cttir.github.io/hyperannotatR/reference/at_roi_point.md),
  [`at_roi_rect()`](https://cttir.github.io/hyperannotatR/reference/at_roi_rect.md),
  [`at_roi_circle()`](https://cttir.github.io/hyperannotatR/reference/at_roi_circle.md),
  [`at_roi_ellipse()`](https://cttir.github.io/hyperannotatR/reference/at_roi_ellipse.md),
  [`at_roi_polygon()`](https://cttir.github.io/hyperannotatR/reference/at_roi_polygon.md),
  [`at_roi_freehand()`](https://cttir.github.io/hyperannotatR/reference/at_roi_freehand.md),
  [`at_roi_from_sf()`](https://cttir.github.io/hyperannotatR/reference/at_roi_from_sf.md),
  storing validated `sf` geometry in image pixel coordinates.
- Measures and transforms:
  [`at_roi_area()`](https://cttir.github.io/hyperannotatR/reference/at_roi_area.md),
  [`at_roi_centroid()`](https://cttir.github.io/hyperannotatR/reference/at_roi_centroid.md),
  [`at_roi_bbox()`](https://cttir.github.io/hyperannotatR/reference/at_roi_bbox.md),
  [`at_roi_buffer()`](https://cttir.github.io/hyperannotatR/reference/at_roi_buffer.md),
  [`at_roi_simplify()`](https://cttir.github.io/hyperannotatR/reference/at_roi_simplify.md),
  [`at_roi_rescale()`](https://cttir.github.io/hyperannotatR/reference/at_roi_rescale.md),
  [`at_transform()`](https://cttir.github.io/hyperannotatR/reference/at_transform.md),
  [`at_flip_y()`](https://cttir.github.io/hyperannotatR/reference/at_flip_y.md),
  [`at_snap()`](https://cttir.github.io/hyperannotatR/reference/at_snap.md),
  [`at_clamp()`](https://cttir.github.io/hyperannotatR/reference/at_clamp.md).
- Set operations
  [`at_roi_union()`](https://cttir.github.io/hyperannotatR/reference/at_roi_setops.md)/[`intersect()`](https://rdrr.io/r/base/sets.html)/`difference()`/`symdiff()`,
  [`at_roi_ring()`](https://cttir.github.io/hyperannotatR/reference/at_roi_ring.md)
  (an annulus straddling an ROI margin, e.g. a penumbra band),
  predicates
  [`at_roi_contains()`](https://cttir.github.io/hyperannotatR/reference/at_roi_contains.md)/`overlaps()`/`distance()`/[`at_rois_overlap()`](https://cttir.github.io/hyperannotatR/reference/at_rois_overlap.md),
  and validation
  [`at_check_geometry()`](https://cttir.github.io/hyperannotatR/reference/at_check_geometry.md)
  /
  [`at_fix_geometry()`](https://cttir.github.io/hyperannotatR/reference/at_fix_geometry.md).
- [`at_check_containment()`](https://cttir.github.io/hyperannotatR/reference/at_check_containment.md)
  reports ROIs that fall outside a container region declared by a
  layer’s `within` metadata (e.g. state painted only inside the anatomy
  `wound`), enforcing the annotation guideline’s containment rule.

### Layers, projects, and sessions

- [`at_layer()`](https://cttir.github.io/hyperannotatR/reference/at_layer.md),
  [`at_style()`](https://cttir.github.io/hyperannotatR/reference/at_style.md),
  [`at_project()`](https://cttir.github.io/hyperannotatR/reference/at_project.md),
  and their pure mutators
  ([`at_add_layer()`](https://cttir.github.io/hyperannotatR/reference/at_add_layer.md),
  [`at_add_roi()`](https://cttir.github.io/hyperannotatR/reference/at_add_roi.md),
  [`at_remove_layer()`](https://cttir.github.io/hyperannotatR/reference/at_remove_layer.md),
  [`at_remove_roi()`](https://cttir.github.io/hyperannotatR/reference/at_remove_roi.md)),
  with the
  [`at_rois()`](https://cttir.github.io/hyperannotatR/reference/at_rois.md)
  query contract,
  [`at_layers()`](https://cttir.github.io/hyperannotatR/reference/at_layers.md),
  [`at_validate()`](https://cttir.github.io/hyperannotatR/reference/at_validate.md),
  and
  [`at_summary()`](https://cttir.github.io/hyperannotatR/reference/at_summary.md).
- Resumable sessions:
  [`at_session()`](https://cttir.github.io/hyperannotatR/reference/at_session.md),
  [`at_next()`](https://cttir.github.io/hyperannotatR/reference/at_next.md)/[`at_prev()`](https://cttir.github.io/hyperannotatR/reference/at_prev.md)/[`at_goto()`](https://cttir.github.io/hyperannotatR/reference/at_goto.md),
  [`at_current()`](https://cttir.github.io/hyperannotatR/reference/at_current.md),
  [`at_set_status()`](https://cttir.github.io/hyperannotatR/reference/at_set_status.md),
  [`at_manifest()`](https://cttir.github.io/hyperannotatR/reference/at_manifest.md),
  [`at_resume()`](https://cttir.github.io/hyperannotatR/reference/at_resume.md).

### Masks

- [`at_mask()`](https://cttir.github.io/hyperannotatR/reference/at_mask.md)
  produces binary, labelled, or multi-class integer masks with a
  documented pixel-coverage contract, six overlap policies, and a
  self-describing legend. A `values` argument pins labels to explicit
  integer codes, and the `"bitor"` overlap policy bitwise-ORs
  overlapping values to build bitfield masks (e.g. an artefact layer
  where a pixel is `specular | blood`). Helpers:
  [`at_mask_stats()`](https://cttir.github.io/hyperannotatR/reference/at_mask_stats.md),
  [`at_mask_boundary()`](https://cttir.github.io/hyperannotatR/reference/at_mask_boundary.md),
  [`at_mask_preview()`](https://cttir.github.io/hyperannotatR/reference/at_mask_preview.md),
  [`at_mask_stack()`](https://cttir.github.io/hyperannotatR/reference/at_mask_stack.md).
- [`at_mask_derive()`](https://cttir.github.io/hyperannotatR/reference/at_mask_derive.md)
  combines layer masks into a derived training mask
  (`state WHERE anatomy == keep AND artefact == 0 AND state != background`).
- [`at_mask_agreement()`](https://cttir.github.io/hyperannotatR/reference/at_mask_agreement.md)
  scores two masks with per-class Dice / IoU and an overall accuracy and
  Cohen’s kappa (e.g. against a `.npy` ground truth).
- [`at_write_mask()`](https://cttir.github.io/hyperannotatR/reference/at_write_mask.md)
  writes TIFF/PNG/RDS with a sidecar JSON legend;
  [`at_read_mask()`](https://cttir.github.io/hyperannotatR/reference/at_read_mask.md)
  polygonises a mask back into editable ROIs.
  [`at_write_npy()`](https://cttir.github.io/hyperannotatR/reference/at_write_npy.md)
  /
  [`at_read_npy()`](https://cttir.github.io/hyperannotatR/reference/at_read_npy.md)
  losslessly interchange integer masks (incl. bitfields) with NumPy
  `.npy`, the format used by external HSI annotation tools.

### Extraction, plots, interchange, and batch

- Tile-wise
  [`at_extract()`](https://cttir.github.io/hyperannotatR/reference/at_extract.md),
  [`at_extract_spectrum()`](https://cttir.github.io/hyperannotatR/reference/at_extract_spectrum.md),
  [`at_extract_pixels()`](https://cttir.github.io/hyperannotatR/reference/at_extract_pixels.md).
- ggplot2 plots
  [`at_plot_image()`](https://cttir.github.io/hyperannotatR/reference/at_plot_image.md),
  [`at_plot_project()`](https://cttir.github.io/hyperannotatR/reference/at_plot_project.md),
  [`at_plot_overlay()`](https://cttir.github.io/hyperannotatR/reference/at_plot_overlay.md),
  [`at_plot_mask()`](https://cttir.github.io/hyperannotatR/reference/at_plot_mask.md),
  [`at_plot_spectrum()`](https://cttir.github.io/hyperannotatR/reference/at_plot_spectrum.md),
  [`at_plot_summary()`](https://cttir.github.io/hyperannotatR/reference/at_plot_summary.md).
- Round-tripping I/O:
  [`at_write_geojson()`](https://cttir.github.io/hyperannotatR/reference/at_write_geojson.md)/[`at_read_geojson()`](https://cttir.github.io/hyperannotatR/reference/at_read_geojson.md),
  [`at_write_qupath()`](https://cttir.github.io/hyperannotatR/reference/at_write_qupath.md)/[`at_read_qupath()`](https://cttir.github.io/hyperannotatR/reference/at_read_qupath.md),
  [`at_write_rois_csv()`](https://cttir.github.io/hyperannotatR/reference/at_write_rois_csv.md)/
  [`at_read_rois_csv()`](https://cttir.github.io/hyperannotatR/reference/at_read_rois_csv.md),
  project/session RDS.
- Whole-session
  [`at_export_all()`](https://cttir.github.io/hyperannotatR/reference/at_export_all.md),
  [`at_summary_table()`](https://cttir.github.io/hyperannotatR/reference/at_summary_table.md),
  [`at_batch_apply()`](https://cttir.github.io/hyperannotatR/reference/at_batch_apply.md),
  [`at_batch_check_geometry()`](https://cttir.github.io/hyperannotatR/reference/at_batch_check_geometry.md).

### Application

- [`at_annotate()`](https://cttir.github.io/hyperannotatR/reference/at_annotate.md)
  launches a resumable, keyboard-first batch annotation app with live
  mask preview, built on `shiny` and a deep-zoom canvas widget.
