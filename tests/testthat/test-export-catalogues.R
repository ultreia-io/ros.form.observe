test_that("serialized export tables can be reused without their original sources", {
  directory <- withr::local_tempdir()
  target <- system.file("examples", "survey", "catalogues", "target", package = "form.model", mustWork = TRUE)
  expect_true(file.copy(target, directory, recursive = TRUE))
  copied_target <- file.path(directory, "target")
  configuration_path <- file.path(copied_target, "catalogues-configuration.yaml")
  sources_path <- file.path(copied_target, "catalogues-sources.yaml")
  model <- form.model::read_form_model("examples/survey/form-model.yaml", "form.model")
  saved <- prepare_export_catalogue(model, list(), sources_path,
    function(path) form.model::read_catalogues_configuration(configuration_path, sources_path = path))
  path <- file.path(directory, "tables.rds")
  saveRDS(saved$tables, path)
  unlink(copied_target, recursive = TRUE)

  restored <- readRDS(path)
  expect_identical(lapply(restored, `[[`, "data"), lapply(saved$tables, `[[`, "data"))
})

test_that("ObServe catalogue definitions load for both gears without source settings", {
  for (gear in c(ros.form.model::ROS_GEAR_LL, ros.form.model::ROS_GEAR_PS)) {
    configuration <- read_observe_export_catalogue_configuration(
      list(observe_version = OBSERVE_VERSION_10_0, gear = gear), sources_path = NULL)
    expect_named(configuration$catalogues, c("code_lists", "registries"))
    expect_null(configuration$catalogues$code_lists$source)
  }
})

test_that("an export needs an explicit sources file to prepare its catalogues", {
  directory <- withr::local_tempdir()
  path <- file.path(directory, "ros-catalogues-sources.yaml")
  expect_error(prepare_export_catalogue(NULL, list(), path,
    function(path) stop("Unexpected catalogue access")), "Missing catalogue source settings")
})

test_that("a restored export context resolves aliases and correspondences without catalogue files", {
  directory <- withr::local_tempdir()
  survey <- system.file("examples", "survey", package = "form.model", mustWork = TRUE)
  expect_true(file.copy(survey, directory, recursive = TRUE))
  files <- file.path(directory, "survey")
  mapping <- form.model::read_mapping_configuration(file.path(files, "mapping", "catalogues-mapping.yaml"))
  mapping$catalogues$source$configuration <- "observe"
  mapping$catalogues$target$configuration <- "ros"
  model <- form.model::read_form_model(file.path(files, "form-model.yaml"))
  source_definition <- form.model::form_definition(model)
  source_definition$sheets <- list(Records = list(layout = list(kind = "table", start_row = 1L),
    fields = list(person = list(type = "string",
      reference = list(catalogue = "code_lists", table = "observers", lookup = "id")))))
  source_model <- form.model::as_form_model(source_definition)
  config <- function(path) form.model::read_catalogues_configuration(
    file.path(dirname(path), "catalogues-configuration.yaml"), sources_path = path)
  local_mocked_bindings(
    read_observe_export_catalogue_configuration = function(export_settings, sources_path) config(sources_path),
    read_ros_export_catalogue_configuration = config)
  sources <- function(side) file.path(files, "catalogues", side, "catalogues-sources.yaml")
  ctx <- structure(list(settings = list(gear = "ps"),
    paths = list(workspace = list(observe_catalogues_sources_path = sources("incoming"),
      ros_catalogues_sources_path = sources("target"))),
    observe_form_model = source_model, ros_form_model = model, mapping_definition = mapping),
    class = "export_context")
  path <- file.path(directory, "export-context.rds")
  saveRDS(prepare_export_references(ctx), path)
  unlink(files, recursive = TRUE)
  restored <- readRDS(path)
  expect_null(restored$reference_configurations)
  result <- form.model::map_catalogue_values(restored$mapping_references, "stations", "station-legacy")
  expect_identical(result$target_value, "001")
  expect_identical(result$status, "resolved")
  index <- restored$ros_references[["code_lists/stations/code"]]
  rows <- form.model::find_matching_row_indices(index, "OLD-STATION")[[1L]]
  expect_identical(index$data$code[rows], "001")
})
