test_that("the burn grid has a clinical and a technical dimension", {
  g <- at_grid_burn()
  expect_s3_class(g, "annot_grid")
  expect_identical(vapply(g$layers, `[[`, "", "kind"),
                   c(`Object of interest` = "object", `Burn areas (ROI)` = "clinical",
                     `Technical aspects` = "technical"))
  expect_identical(g$layers[[1]]$labels[1], "T20 head and neck")
  expect_true("unburned reference skin" %in% g$layers[[2]]$labels)
  expect_true("not captured orthogonally" %in% g$layers[[3]]$labels)
  tab <- at_grid_table(g)
  expect_identical(unique(tab$style), c("outline", "filled", "hatched"))
  expect_true(all(grepl("^#[0-9A-F]{6}$", tab$colour)))
  layers <- at_grid_layers(g)
  expect_identical(layers[[3]]$style$pattern, "hatched")
  expect_identical(layers[[2]]$style$pattern, "solid")
  expect_gt(layers[[3]]$style$z, layers[[2]]$style$z)
  expect_gt(layers[[2]]$style$z, layers[[1]]$style$z)
  expect_identical(layers[[3]]$meta$dimension, "technical")
  expect_identical(layers[[1]]$meta$dimension, "object")
})

test_that("grids validate their input", {
  expect_error(at_grid_layer("a", c("x", "x")), class = "at_validation_error")
  expect_error(at_grid_layer(""), class = "at_validation_error")
  expect_error(at_grid(list(at_grid_layer("a"), at_grid_layer("a"))), class = "at_validation_error")
  expect_error(at_grid_question("1x", "q", "a"), class = "at_validation_error")
  expect_error(at_grid_layer("a", "x", colours = "not-a-colour"), class = "at_validation_error")
  expect_error(at_style(pattern = "dots"))
})

test_that("grids round-trip through JSON and XLSX", {
  g <- at_grid_burn()
  g$version <- 3L
  g$modified_by <- "rater a"
  for (ext in c("json", "xlsx")) {
    if (ext == "xlsx") skip_if_not_installed("openxlsx")
    path <- withr::local_tempfile(fileext = paste0(".", ext))
    at_grid_write(g, path)
    back <- at_grid_read(path)
    expect_identical(at_grid_table(back), at_grid_table(g))
    expect_identical(back$version, 3L)
    expect_identical(back$modified_by, "rater a")
    expect_true(back$context$enabled)
    expect_identical(lapply(back$feedback, unclass), lapply(g$feedback, unclass))
  }
})

test_that("an edited XLSX sheet is read back", {
  skip_if_not_installed("openxlsx")
  path <- withr::local_tempfile(fileext = ".xlsx")
  at_grid_write(at_grid_burn(), path)
  tab <- openxlsx::read.xlsx(path, sheet = "labels")
  tab <- rbind(tab, transform(tab[nrow(tab), ], label = "ink marking", colour = NA, order = 99))
  wb <- openxlsx::loadWorkbook(path)
  openxlsx::writeData(wb, "labels", tab)
  openxlsx::saveWorkbook(wb, path, overwrite = TRUE)
  g <- at_grid_read(path)
  expect_identical(utils::tail(g$layers[["Technical aspects"]]$labels, 1), "ink marking")
})

test_that("label sets import from COCO, Label Studio and CVAT", {
  coco <- withr::local_tempfile(fileext = ".json")
  writeLines('{"images": [], "categories": [
    {"id": 2, "name": "grade 2b", "supercategory": "burn"},
    {"id": 1, "name": "grade 2a", "supercategory": "burn"},
    {"id": 3, "name": "glare", "supercategory": "artefact"}]}', coco)
  g <- at_grid_import(coco, technical = "artefact")
  expect_identical(g$layers$burn$labels, c("grade 2a", "grade 2b"))
  expect_identical(g$layers$artefact$kind, "technical")

  ls <- withr::local_tempfile(fileext = ".xml")
  writeLines('<View><Image name="img" value="$image"/>
    <PolygonLabels name="burn" toName="img"><Label value="2a" background="#ff8800"/><Label value="2b"/></PolygonLabels>
    <BrushLabels name="tech" toName="img"><Label value="shadow" background="blue"/></BrushLabels></View>', ls)
  g <- at_grid_import(ls, technical = "tech")
  expect_identical(names(g$layers), c("burn", "tech"))
  expect_identical(unname(g$layers$burn$colours[1]), "#FF8800")
  expect_identical(unname(g$layers$tech$colours), "#0000FF")

  cvat <- withr::local_tempfile(fileext = ".json")
  writeLines('[{"name": "wound", "color": "#aa0000", "attributes": []}, {"name": "skin"}]', cvat)
  g <- at_grid_import(cvat, layer = "tissue")
  expect_identical(g$layers$tissue$labels, c("wound", "skin"))
  expect_identical(unname(g$layers$tissue$colours[1]), "#AA0000")

  bad <- withr::local_tempfile(fileext = ".json")
  writeLines("[]", bad)
  expect_error(at_grid_import(bad, format = "cvat"), class = "at_error")
})

test_that("a session takes a grid without losing ROIs", {
  sess <- at_example_session(2)
  p <- at_current(sess)
  p <- at_add_layer(p, at_layer("Burn areas (ROI)", labels = "old label"))
  p <- at_add_roi(p, at_roi_rect(1, 1, 10, 10, label = "old label"), layer = "Burn areas (ROI)")
  sess$projects[[1]] <- p
  sess <- at_session_grid(sess, at_grid_burn())
  expect_s3_class(at_session_grid(sess), "annot_grid")
  lyr <- sess$projects[[1]]$layers[["Burn areas (ROI)"]]
  expect_true("old label" %in% lyr$labels)
  expect_identical(nrow(at_rois(sess$projects[[1]])), 1L)
  expect_identical(sess$projects[[1]]$layers[["Technical aspects"]]$style$pattern, "hatched")
  expect_identical(names(sess$projects[[1]]$layers)[1:3],
                   c("Object of interest", "Burn areas (ROI)", "Technical aspects"))
  expect_identical(.canvas_features(sess$projects[[1]])$features[[1]]$properties$pattern, "solid")
  shown <- .display_project(sess$projects[[1]], "technical")
  expect_false(shown$layers[["Technical aspects"]]$style$visible)
})

test_that("feedback and context reveals are recorded per image", {
  sess <- at_example_session(2)
  sess <- at_session_grid(sess, at_grid_burn())
  sess <- at_session_context(sess, stats::setNames("Day 2 after admission", sess$manifest$name[2]))
  expect_length(.session_context_for(sess, 1), 0L)
  expect_identical(.session_context_for(sess, 2), c(context = "Day 2 after admission"))
  expect_identical(.context_offered(sess, 2, at_session_grid(sess))[[1]]$label, "context")
  sess <- .session_add_feedback(sess, 2, list(reason = c("image quality", "other"), use = "no"),
                                note = "glare", rater = "r1")
  sess <- .session_log_context(sess, 2, rater = "r1")
  fb <- at_feedback(sess)
  expect_identical(fb$image, sess$manifest$name[2])
  expect_identical(fb$grid_version, 1L)
  expect_identical(jsonlite::fromJSON(fb$answers)$reason, c("image quality", "other"))
  expect_identical(at_context_log(sess)$rater, "r1")
  expect_identical(at_context_log(sess)$item, "context")
  expect_identical(nrow(at_feedback(at_example_session(1))), 0L)
})

test_that("grid versions in a shared folder only move forward", {
  dir <- withr::local_tempdir()
  expect_null(at_grid_dir_load(dir))
  g <- at_grid_burn()
  at_grid_dir_save(dir, g)
  expect_error(at_grid_dir_save(dir, g), class = "at_conflict_error")
  g$version <- 2L
  at_grid_dir_save(dir, g)
  expect_identical(at_grid_dir_load(dir)$version, 2L)
})

app_event <- function(rv, payload = 1) {
  if (!is.null(rv$project)) rv$display_ready <- TRUE
  list(entry_id = rv$entry_id, revision = rv$revision, payload = payload)
}

test_that("the app applies a grid, records flag feedback and context reveals", {
  skip_if_not_installed("png")
  sess <- at_example_session(2)
  sess <- at_session_grid(sess, at_grid_burn())
  sess <- at_session_context(sess, list(
    time = stats::setNames(c("At admission (day 0)", "Day 2 after admission"), sess$manifest$name),
    outcome = stats::setNames(c("grade 2a", "grade 3"), sess$manifest$name)))
  g <- at_session_grid(sess)
  g$context$items <- list(at_grid_context_item("time", "Time after admission"),
                          at_grid_context_item("outcome", "Outcome", confirm = TRUE))
  sess <- at_session_grid(sess, g)
  withr::local_options(hyperannotatR.rater = "rater-1")
  shiny::testServer(.app_server(sess), {
    session$flushReact()
    expect_s3_class(rv$grid, "annot_grid")
    expect_true(all(c("Burn areas (ROI)", "Technical aspects") %in% names(rv$project$layers)))
    # Free layer editing is refused while a grid is in use.
    session$setInputs(`layers-add_layer` = app_event(rv, list(new_layer = "free")))
    expect_false("free" %in% names(rv$project$layers))
    # Clinical context: each item revealed and logged separately.
    html <- as.character(output$`context-panel`$html)
    expect_match(html, "Show Time after admission", fixed = TRUE)
    expect_match(html, "Show Outcome", fixed = TRUE)
    expect_no_match(html, "grade 2a", fixed = TRUE)
    session$setInputs(`context-reveal` = "time")
    expect_identical(at_context_log(rv$session)$item, "time")
    expect_match(as.character(output$`context-panel`$html), "At admission (day 0)", fixed = TRUE)
    # The outcome needs a confirmation before it is shown and logged.
    session$setInputs(`context-reveal` = "outcome")
    expect_identical(nrow(at_context_log(rv$session)), 1L)
    session$setInputs(`context-confirm` = 1)
    expect_identical(at_context_log(rv$session)$item, c("time", "outcome"))
    expect_identical(at_context_log(rv$session)$rater, c("rater-1", "rater-1"))
    expect_match(as.character(output$`context-panel`$html), "grade 2a", fixed = TRUE)
    # Flag: answers and note saved with the image, which is flagged.
    session$setInputs(`session-flag` = app_event(rv))
    shot <- withr::local_tempfile(fileext = ".png")
    png::writePNG(array(0.5, c(4, 4, 3)), shot)
    session$setInputs(`session-fb_reason` = c("grade uncertain"), `session-fb_use` = "no",
                      `session-fb_note` = "edge unclear",
                      `session-fb_files` = data.frame(name = "my screen shot.png", size = file.size(shot),
                                                      type = "image/png", datapath = shot),
                      `session-fb_submit` = 1)
    expect_identical(rv$session$manifest$status[1], "flagged")
    fb <- at_feedback(rv$session)
    expect_identical(fb$note, "edge unclear")
    expect_identical(fb$rater, "rater-1")
    att <- jsonlite::fromJSON(fb$attachments)
    expect_length(att, 1L)
    expect_match(att, "^feedback/.*my_screen_shot\\.png$")
    expect_true(file.exists(file.path(sess$out_dir, att)))
    saved <- readRDS(file.path(sess$out_dir, "_session.rds"))
    expect_identical(nrow(at_feedback(saved)), 1L)
    expect_identical(nrow(at_context_log(saved)), 2L)
    expect_identical(saved$manifest$status[1], "flagged")
    # Hiding the technical dimension is display only.
    session$setInputs(`dimensions-shown` = c("object", "clinical"))
    expect_identical(rv$hidden_dimensions, "technical")
  })
})

test_that("a grid saved on the Rating grid page is versioned, shared and applied", {
  dir <- withr::local_tempdir()
  withr::local_options(hyperannotatR.rater = "rater-2", hyperannotatR.grid_dir = dir)
  sess <- at_example_session(2)
  sess <- at_session_context(sess, list(time = stats::setNames(c("Day 0", "Day 1"), sess$manifest$name),
                                        outcome = stats::setNames(c("2a", "3"), sess$manifest$name)))
  shiny::testServer(.app_server(sess), {
    session$flushReact()
    expect_null(rv$grid)
    expect_match(as.character(output$`grid-context_items`$html), "outcome", fixed = TRUE)
    session$setInputs(`grid-ctx_on_1` = TRUE, `grid-ctx_label_1` = "Time after admission",
                      `grid-ctx_confirm_1` = FALSE, `grid-ctx_on_2` = TRUE,
                      `grid-ctx_label_2` = "Outcome", `grid-ctx_confirm_2` = TRUE)
    session$setInputs(`grid-template` = 1)
    session$setInputs(`grid-label_layer_sel` = "Technical aspects", `grid-new_label` = "ink marking",
                      `grid-new_colour` = "#123456", `grid-add_label` = 1)
    session$setInputs(`grid-save` = 1)
    expect_identical(rv$grid$version, 1L)
    expect_identical(rv$grid$modified_by, "rater-2")
    expect_identical(vapply(rv$grid$context$items, `[[`, "", "label"), c("Time after admission", "Outcome"))
    expect_identical(vapply(rv$grid$context$items, `[[`, TRUE, "confirm"), c(FALSE, TRUE))
    expect_true("ink marking" %in% rv$project$layers[["Technical aspects"]]$labels)
    expect_identical(at_grid_dir_load(dir)$version, 1L)
    session$setInputs(`grid-save` = 2)
    expect_identical(rv$grid$version, 2L)
    expect_identical(length(list.files(dir)), 2L)
  })
})

test_that("the display shows all layers, the current one, or the current and the previous", {
  sess <- at_session_grid(at_example_session(1), at_grid_burn())
  p <- at_current(sess)
  vis <- function(x) vapply(x$layers, function(l) !identical(l$style$visible, FALSE), logical(1))
  nm <- names(p$layers)
  expect_true(all(vis(.display_project(p))))
  expect_identical(unname(vis(.display_project(p, mode = "active", active = nm[3]))), c(FALSE, FALSE, TRUE))
  expect_identical(unname(vis(.display_project(p, mode = "previous", active = nm[3]))), c(FALSE, TRUE, TRUE))
  expect_identical(unname(vis(.display_project(p, mode = "previous", active = nm[1]))), c(TRUE, FALSE, FALSE))
  # A hidden dimension never hides the layer being drawn on.
  expect_identical(unname(vis(.display_project(p, "technical", active = nm[3]))), c(TRUE, TRUE, TRUE))
  expect_identical(unname(vis(.display_project(p, "technical", active = nm[2]))), c(TRUE, TRUE, FALSE))
})

test_that("the layer list opens the active layer's labels below it", {
  sess <- at_session_grid(at_example_session(1), at_grid_burn())
  shiny::testServer(.app_server(sess), {
    session$flushReact()
    html <- as.character(output$`layers-layer_sel`$html)
    expect_match(html, "T21 trunk", fixed = TRUE)
    expect_no_match(html, "specular reflection", fixed = TRUE)
    expect_no_match(html, "grade 2a", fixed = TRUE)
    session$setInputs(`layers-layer_intent` = app_event(rv, list(value = "Technical aspects")))
    expect_identical(rv$active_layer, "Technical aspects")
    expect_identical(rv$active_label, "not captured orthogonally")
    html <- as.character(output$`layers-layer_sel`$html)
    expect_match(html, "specular reflection", fixed = TRUE)
    expect_no_match(html, "grade 2a", fixed = TRUE)
    session$setInputs(`dimensions-mode` = "active")
    expect_identical(rv$layer_display, "active")
  })
})

test_that("only small image, PDF or text attachments are stored", {
  dir <- withr::local_tempdir()
  exe <- withr::local_tempfile(fileext = ".sh")
  writeLines("echo", exe)
  expect_error(.feedback_store_files(data.frame(name = "x.sh", size = 5, datapath = exe), dir, "e1", "t"),
               class = "at_error")
  withr::local_options(hyperannotatR.feedback_max_bytes = 1)
  txt <- withr::local_tempfile(fileext = ".txt")
  writeLines("note", txt)
  expect_error(.feedback_store_files(data.frame(name = "n.txt", size = 5, datapath = txt), dir, "e1", "t"),
               class = "at_error")
  expect_identical(.feedback_store_files(NULL, dir, "e1", "t"), character())
})

test_that("context items are configured in the grid and travel with it", {
  g <- at_grid_burn()
  g <- at_grid(unname(g$layers), context_enabled = TRUE, context_items = list(
    at_grid_context_item("time", "Time after admission"),
    at_grid_context_item("outcome", "Outcome", confirm = TRUE)))
  for (ext in c("json", "xlsx")) {
    if (ext == "xlsx") skip_if_not_installed("openxlsx")
    path <- withr::local_tempfile(fileext = paste0(".", ext))
    at_grid_write(g, path)
    back <- at_grid_read(path)
    expect_identical(lapply(back$context$items, unclass), lapply(g$context$items, unclass))
  }
  sess <- at_example_session(1)
  sess <- at_session_context(sess, list(outcome = stats::setNames("grade 3", sess$manifest$name),
                                        time = stats::setNames("Day 1", sess$manifest$name),
                                        other = stats::setNames("x", sess$manifest$name)))
  off <- .context_offered(sess, 1, g)
  expect_identical(vapply(off, `[[`, "", "id"), c("time", "outcome"))
  expect_true(off[[2]]$confirm)
  expect_length(.context_offered(sess, 1, NULL), 0L)
  # Configured as empty offers nothing; never configured offers all items.
  none <- g; none$context$items <- list()
  expect_length(.context_offered(sess, 1, none), 0L)
  for (ext in c("json", "xlsx")) {
    if (ext == "xlsx") skip_if_not_installed("openxlsx")
    path <- withr::local_tempfile(fileext = paste0(".", ext))
    at_grid_write(none, path)
    expect_identical(at_grid_read(path)$context$items, list())
    unconf <- g; unconf$context["items"] <- list(NULL)
    at_grid_write(unconf, path)
    expect_null(at_grid_read(path)$context$items)
  }
  open <- g; open$context["items"] <- list(NULL)
  expect_length(.context_offered(sess, 1, open), 3L)
  expect_error(at_grid(context_items = list(at_grid_context_item("a"), at_grid_context_item("a"))),
               class = "at_validation_error")
})

test_that("catalogues provide standard region labels", {
  expect_true(all(c("icd10_burn_regions", "ao_ota_regions") %in% names(at_grid_catalogue())))
  icd <- at_grid_catalogue("icd10_burn_regions", lang = "de")
  expect_identical(substr(icd, 1, 3), paste0("T2", 0:5))
  expect_identical(icd[2], "T21 Rumpf")
  expect_identical(at_grid_catalogue("ao_ota_regions")[c(1, 9)], c("1 humerus", "9 craniomaxillofacial"))
  expect_error(at_grid_catalogue("nope"), class = "at_validation_error")
})
