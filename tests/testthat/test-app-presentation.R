test_that("the annotation workspace exposes labelled regions and a local theme", {
  for (pkg in c(.annotate_pkgs, "htmltools")) skip_if_not_installed(pkg)
  ui <- htmltools::renderTags(.app_ui())
  markup <- paste(ui$head, ui$html)
  for (marker in c('data-cttir-mode="dark"', 'aria-label="Image queue"',
                   'aria-label="Drawing tools and image"',
                   'aria-label="Layer and label settings"',
                   "at-workspace", "--hsi-navy:", "canvas-canvas",
                   "queue-list", "layers-add_label", "dark_mode")) {
    expect_true(grepl(marker, markup, fixed = TRUE), label = marker)
  }
})
