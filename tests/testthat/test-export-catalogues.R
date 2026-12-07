test_that("export catalogue snapshots can be reused without their original sources", {
  directory <- withr::local_tempdir()
  target <- system.file("examples", "survey", "catalogues", "target", package = "form.model", mustWork = TRUE)
  expect_true(file.copy(target, directory, recursive = TRUE))
  copied_target <- file.path(directory, "target")
  configuration_path <- file.path(copied_target, "catalogues-configuration.yaml")
  sources_path <- file.path(copied_target, "catalogues-sources.yaml")
  model <- form.model::read_form_model("examples/survey/form-model.yaml", "form.model")
  snapshot <- file.path(directory, "snapshot")

  saved <- prepare_export_catalogue(model, snapshot, list(), sources_path,
    function(path) form.model::read_catalogues_configuration(configuration_path, sources_path = path))
  expect_true(file.exists(file.path(snapshot, "catalogues-configuration-snapshot.yaml")))
  expect_true(file.exists(file.path(snapshot, "catalogues-sources-snapshot.yaml")))
  unlink(copied_target, recursive = TRUE)

  restored <- prepare_export_catalogue(model, snapshot, list(), sources_path,
    function(path) stop("The workspace source file should not be read"))
  expect_identical(lapply(restored$tables, `[[`, "data"), lapply(saved$tables, `[[`, "data"))
  expect_true(all(file.exists(restored$tables$code_lists$paths)))
})

test_that("ObServe catalogue definitions load for both gears without source settings", {
  for (gear in c(ros.form.model::ROS_GEAR_LL, ros.form.model::ROS_GEAR_PS)) {
    configuration <- read_observe_export_catalogue_configuration(
      list(observe_version = OBSERVE_VERSION_10_0, gear = gear), sources_path = NULL)
    expect_named(configuration$catalogues, c("code_lists", "registries"))
    expect_null(configuration$catalogues$code_lists$source)
  }
})

test_that("an export needs an explicit sources file to build a new snapshot", {
  directory <- withr::local_tempdir()
  path <- file.path(directory, "ros-catalogues-sources.yaml")
  expect_error(prepare_export_catalogue(NULL, file.path(directory, "snapshot"), list(), path,
    function(path) stop("Unexpected catalogue access")), "Missing catalogue source settings")
})
