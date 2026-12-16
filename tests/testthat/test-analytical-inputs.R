test_that("the installed guide has the exact independent analytical inputs", {
  inputs <- c(
    "cube.hdr", "cube.dat", "analysis-rois.geojson",
    "categorical-reference.npy", "categorical-prediction.npy",
    "categorical-prediction-remapped.npy",
    "bitfield-reference.npy", "bitfield-prediction.npy"
  )
  folder <- system.file(
    "extdata", "analytical", package = "hyperannotatR", mustWork = TRUE
  )
  expect_setequal(list.files(folder), inputs)
  expect_identical(
    unname(tools::md5sum(file.path(folder, inputs))),
    unname(tools::md5sum(file.path(test_path("fixtures", "analytical"), inputs)))
  )
})
