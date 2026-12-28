# Static content pages of the annotation app: About and Workflow at the start of
# the navbar, References and Impressum at the end. No server logic -- prose in a
# readable, width-constrained column. Internal; used by at_app().

.prose <- function(...) shiny::div(class = "at-prose", ...)

.page_about <- function() {
  bslib::card(
    bslib::card_header("About hyperannotatR"),
    .prose(shiny::markdown(
      "**hyperannotatR** is an R toolkit and Shiny application for annotating
hyperspectral image cubes -- in particular TIVITA *SpecCube* data -- in several
independent semantic layers, and exporting those annotations as label masks and
vector geometry for downstream analysis and machine learning.

It reproduces, in R, the multi-layer region-of-interest workflow used to label
tissue in hyperspectral studies. A single cube can carry several overlapping
annotations at once:

- **anatomy** -- the structural / anatomical region,
- **state** -- the physiological or injury state (e.g. burn depth),
- **uncertain** -- areas you are unsure about,
- **artifact** -- blood, instruments, drape and other non-tissue.

Because these layers overlap freely, you can capture a wound region, the
**penumbra ring** around an injury, and blood artifacts on top of tissue as
distinct annotations of the same image.

Every cube is shown as a natural-colour RGB rendered from its visible bands, and
every region maps directly onto the cube grid -- so per-region **spectra are
extracted from the original hyperspectral data**, not from the display image.

*Package:* `CTTIR/hyperannotatR` &nbsp;&bull;&nbsp; *Maintainer:* R. Heller"
    ))
  )
}

.page_workflow <- function() {
  bslib::card(
    bslib::card_header("Workflow"),
    shiny::p(class = "at-flow-lead",
             "Six steps from images to results. Follow the arrows; each step is one page in the navigation bar."),
    shiny::div(class = "at-flow", role = "list",
      .flow_step(1, "Data", "Dashboard", .flow_svg("queue"),
        "Your images are in the queue. The Dashboard shows how many are done."),
      .flow_step(2, "Agree on the rating grid", "Rating grid", .flow_svg("grid"),
        "Layers and labels everyone uses: object of interest (outline), findings (filled), technical aspects (hatched)."),
      .flow_step(3, "Annotate each image", "Annotate", .flow_svg("annotate"),
        "Click a layer, pick a label, draw. Start with the object of interest, then the findings, then technical aspects."),
      .flow_step(4, "Clinical context, only if needed", "Annotate", .flow_svg("context"),
        "Hidden by default. Each \u201cShow\u201d is recorded with your name and the time; unblinding items ask first."),
      .flow_step(5, "Unsure? Flag it", "Annotate", .flow_svg("flag"),
        "Flag opens a short form: reason, confidence, a note and an optional screenshot."),
      .flow_step(6, "Complete and continue", "Annotate \u2192 Summary / Export", .flow_svg("done"),
        "Complete saves the image status. Shift+Enter also advances. Review each model proposal separately.")
    ),
    shiny::div(class = "at-flow-sub",
      shiny::h6("Per image"),
      shiny::div(class = "at-flow-mini",
        shiny::span(class = "at-chip at-chip-object", "1 Object of interest"), shiny::span(class = "at-arrow", "\u2192"),
        shiny::span(class = "at-chip at-chip-clinical", "2 Findings"), shiny::span(class = "at-arrow", "\u2192"),
        shiny::span(class = "at-chip at-chip-technical", "3 Technical aspects"), shiny::span(class = "at-arrow", "\u2192"),
        shiny::span(class = "at-chip", "Flag if unsure"), shiny::span(class = "at-arrow", "\u2192"),
        shiny::span(class = "at-chip at-chip-done", "\u2713 Complete"))),
    shiny::tags$details(class = "at-flow-details",
      shiny::tags$summary("Details: every tool and option"),
      .prose(shiny::markdown(
      "Work left to right through the navigation bar.

### 1. Data
Load a folder of images or cubes, or start from the queue already configured for
the session. The table lists every image and its status. Loading a new folder
retains the previous queue and its unsaved annotations. Use **Restore previous
queue** to recover it, and save it before closing the app. Paths are read on the
machine running R; the app is meant for local use.

### 2. Annotate
Three columns: the **queue** (left), the **canvas and tools** (middle), and
**layers & labels** (right).

- **Navigate:** Pan, Select and Inspect spectrum.
- **Draw & mark:** Polygon, Freehand, Rectangle, Round area and Point.
- **Measure & detect:** Distance and Reflection wand.
- **Edit & reuse:** Move region, Erase region, Undo, Redo and Copy previous.
  Each tool has an icon, a text label and a tooltip. The active tool is
  highlighted. Keyboard help can be expanded below the tool settings.
- Pick a **layer** (anatomy / state / uncertain / artifact) -- the label list
  updates to that layer's vocabulary. Add your own layers and labels with the
  fields beneath each list.
- Draw a region and it joins the **active layer** with the **active label**.
  Overlapping regions are expected and fine.
- **Point:** choose a small, medium or large display marker. It remains a
  single pixel in analytical masks. **Round area:** choose a 5, 10 or 20 image
  pixel diameter and click its centre, or choose *Drag to size*.
- **Reflection wand:** select a reflection label and click a bright highlight.
  Inspect the dashed proposal, then **Accept reflection** or **Discard** it.
  Tight/normal/broad controls connected-region growth. Pale tissue can also
  appear bright; this tool suggests an outline, not a tissue diagnosis.
  It supports image displays up to 2048 pixels per side.
- **Distance:** click the start and end of a straight reference length.
  Calibration layers select this tool automatically. Measure the same physical
  dimension at least three times per image, preferably five. The panel reports
  the mean and standard deviation in pixels; individual endpoints are saved.
  Calibration references are not copied to subsequent images. A layer with
  per-label assumed lengths (`reference_assumptions_mm`, in mm) also shows an
  explicitly estimated mm/pixel scale after three measurements. This assumes
  square pixels and leaves the image calibration and stored coordinates
  unchanged. Confirm the reference size before treating this as a known scale.
- **Reference length:** enter a positive length in mm and choose **Apply
  globally** for the selected reference label across the queue, or **Apply to
  image** for the current image only. Image overrides take precedence and
  survive global changes. **Use global default** removes the current override.
  The panel shows the effective value and its source. Settings follow the
  session's autosave option; press **Save** when autosave is off. Global
  defaults are session settings; Undo/Redo applies to image overrides.
- Annotations autosave when enabled for the session. Otherwise press **Save**.
  The badge next to Save shows the state (*unsaved*, *saved*, *staged*,
  *committed*, *read-only*), followed by the time of the last checkpoint and its
  folder; a warning appears when that folder is temporary and deleted when R
  exits. **Complete** saves the image as complete. **Shift+Enter** also moves
  to the next image after a successful save. Both leave ROI reviews unchanged.
  Reloading the page continues from the latest edits.
- Tab to the canvas. Arrows move the cursor (Shift: 10 pixels); Enter or Space
  places point/rectangle anchors or line endpoints. Space adds polygon vertices
  and Enter finishes.
  Escape cancels unfinished geometry. Shortcuts leave focused form controls their
  native behaviour.
- The canvas shows an image overview with pan/zoom, not streamed pyramid tiles.
  It reports missing display capabilities and decoding failures before editing.
  Locked layers and protected ROIs cannot be changed in the app. Hidden layers
  remain included in analytical masks and exports.
- Press **?** (or the *? shortcuts* button) for the full keyboard-shortcut list:
  `n`/`p` to move between images, `q w e r t y` for tools, `1`-`9` for labels,
  `Ctrl+Z` to undo, `Shift+Enter` to complete and advance.

- For spectral cubes, the **Cube** panel switches the display between
  natural colour, a single band, a pseudo-RGB / false-colour triple and the
  registered band operations (ratio, normalised difference, band means). These
  are display products only; masks, spectra and exports always use the
  original cube values.
- **Inspect spectrum** picks a pixel for its spectrum; **Select** highlights an
  ROI. Changes proposed by a partner (for example qupflowR) appear as a
  **staged** patch that you commit or discard; the status badge shows
  *read-only*, *unsaved*, *staged* or *committed*.

### 3. Summary
Preview the derived **mask** (binary / labelled / multiclass, with an overlap
policy), read the **spectra** of a pixel, ROI or layer with their unit and
calibration state, and inspect individual regions in the ROI table.

Select one model proposal on the canvas or enter its ID and click **Select
ROI**. Check the highlighted region, layer and label. Under **ROIs**, choose
**Confirm proposal** or **Reject proposal**. The project records the decision,
reviewer and time. Editing a reviewed proposal requires a fresh decision.
Rejected proposals remain in the project. Locked and hidden proposals cannot
be reviewed here. Use `at_review_observation()` for registered observations.

### 4. Export
Choose the **formats** (mask TIFF, GeoJSON, QuPath GeoJSON, ROI CSV) and a
**scope** (current / complete / all / flagged), then **Export & download** to get
a `.zip`. A copy is also written to the session's export folder.

For a mobile app, choose the same **scope** and select **Download SQLite**
to get one `.sqlite` file with the annotations, including unsaved edits.
This download requires DBI and RSQLite. **Include PNG previews** adds image
previews and requires magick. The database is unencrypted. Check labels, IDs
and any previews before sharing it.

When mobile return is available, keep the private `mobile-receipts` folder
with the original session. In that session, open **Data** and upload the
edited SQLite file under **Return from mobile**. Compare the changes, select
the ones to apply and enter the reviewer. Choose **Review selection** and
confirm each conflict and deletion. **Commit and save** checkpoints the whole
session, including other unsaved work, and clears Undo and Redo.

A **qupflowR handoff** writes the neutral, hash-inventoried directory the
partner package imports."
      )))
  )
}

# One step of the workflow chart: number, title, where it happens, a small
# picture and one or two sentences.
.flow_step <- function(n, title, where, picture, text) {
  shiny::div(class = "at-flow-step", role = "listitem",
    shiny::div(class = "at-flow-num", n),
    shiny::div(class = "at-flow-pic", picture),
    shiny::div(class = "at-flow-title", title),
    shiny::div(class = "at-flow-where", where),
    shiny::div(class = "at-flow-text", text))
}

# Small illustrations for the workflow chart (inline SVG, theme colours).
.flow_svg <- function(kind) {
  body <- switch(kind,
    queue = '<rect x="8" y="10" width="64" height="12" rx="3" class="f-soft"/><rect x="8" y="26" width="64" height="12" rx="3" class="f-soft"/><rect x="8" y="42" width="64" height="12" rx="3" class="f-soft"/><circle cx="16" cy="16" r="3" class="f-ok"/><circle cx="16" cy="32" r="3" class="f-ok"/><circle cx="16" cy="48" r="3" class="f-line"/>',
    grid = '<rect x="10" y="8" width="60" height="14" rx="3" fill="none" stroke-width="2.5" class="s-object"/><rect x="10" y="26" width="60" height="14" rx="3" class="f-clinical"/><rect x="10" y="44" width="60" height="14" rx="3" fill="url(#hatch)" stroke-dasharray="5 3" stroke-width="1.5" class="s-tech"/>',
    annotate = '<rect x="6" y="6" width="68" height="52" rx="4" class="f-soft"/><path d="M14 14 H66 V52 H14 Z" fill="none" stroke-width="2.5" class="s-object"/><path d="M26 22 L54 24 L50 46 L28 44 Z" class="f-clinical"/><rect x="38" y="30" width="10" height="9" fill="url(#hatch)" stroke-dasharray="3 2" class="s-tech"/>',
    context = '<rect x="10" y="12" width="60" height="14" rx="7" class="f-soft"/><text x="40" y="22.5" text-anchor="middle" class="t">Show time</text><rect x="10" y="34" width="60" height="14" rx="7" class="f-warn"/><text x="40" y="44.5" text-anchor="middle" class="t">Show outcome</text><circle cx="66" cy="54" r="6" class="f-line"/><path d="M66 50 V54 L69 56" stroke-width="1.5" class="s-bg" fill="none"/>',
    flag = '<path d="M20 8 V58" stroke-width="3" class="s-line"/><path d="M20 10 H56 L48 20 L56 30 H20 Z" class="f-warn"/><rect x="34" y="36" width="36" height="22" rx="3" class="f-soft"/><path d="M38 42 H66 M38 47 H60 M38 52 H54" stroke-width="2" class="s-line"/>',
    done = '<circle cx="28" cy="32" r="18" class="f-ok"/><path d="M19 32 L26 39 L38 25" stroke-width="4" class="s-bg" fill="none"/><path d="M52 32 H72 M64 24 L72 32 L64 40" stroke-width="3" class="s-line" fill="none"/>'
  )
  # Each picture gets its own pattern id (ids must be unique on the page).
  body <- gsub("url(#hatch)", paste0("url(#hatch-", kind, ")"), body, fixed = TRUE)
  shiny::HTML(paste0(
    '<svg viewBox="0 0 80 64" width="96" height="77" aria-hidden="true" class="at-flow-svg">',
    '<defs><pattern id="hatch-', kind, '" width="6" height="6" patternUnits="userSpaceOnUse" patternTransform="rotate(45)">',
    '<line x1="0" y1="0" x2="0" y2="6" class="s-tech" stroke-width="2"/></pattern></defs>',
    body, '</svg>'))
}

.page_references <- function() {
  bslib::card(
    bslib::card_header("References"),
    .prose(shiny::markdown(
      "### Software
- **hyperannotatR** -- `CTTIR/hyperannotatR`.
- R Core Team. *R: A Language and Environment for Statistical Computing.*
  R Foundation for Statistical Computing.
- Pebesma, E. (2018). *Simple Features for R: Standardized Support for Spatial
  Vector Data.* The R Journal 10(1), 439-446. (package `sf`)
- Pebesma, E. *stars: Spatiotemporal Arrays, Raster and Vector Data Cubes.* CRAN.
- Hijmans, R. J. *terra: Spatial Data Analysis.* CRAN.
- Ooms, J. *magick: Advanced Graphics and Image-Processing in R.* CRAN.
- Chang, W. et al. *shiny: Web Application Framework for R.* CRAN.
- Sievert, C. et al. *bslib: Custom Bootstrap Sass Themes for shiny and rmarkdown.* CRAN.

Each package citation can be reproduced in R with `citation(\"<package>\")`.

### Hyperspectral imaging
- TIVITA hyperspectral imaging system, Diaspective Vision GmbH -- source of the
  *SpecCube* format (500-995 nm, 5 nm steps) read by this tool.

### Study references
*Add the clinical and methodological references for your specific study here.*"
    ))
  )
}

.page_impressum <- function() {
  bslib::card(
    bslib::card_header("Impressum"),
    .prose(
      shiny::markdown(
        "*Legal notice (Impressum) -- template. Complete the bracketed fields with
your own legal details before publishing this application.*

**Information pursuant to \u00a7 5 DDG (formerly \u00a7 5 TMG):**

Responsible for content:"
      ),
      shiny::tags$blockquote(shiny::HTML(paste(
        "R. Heller", "[Institution / Affiliation]", "[Street and number]",
        "[Postcode, City]", "[Country]", sep = "<br>"))),
      shiny::markdown("**Contact:**"),
      shiny::tags$blockquote(shiny::HTML(
        "Email: <a href=\"mailto:raban.heller@outlook.com\">raban.heller@outlook.com</a>")),
      shiny::markdown(
        "Add any further legally required details as they apply to your institution
-- e.g. *represented by*, commercial-register entry, VAT identification number,
or the competent professional supervisory authority.

The bracketed placeholders above are **not** legal statements; replace them with
accurate information before this notice is used publicly."
      )
    )
  )
}
