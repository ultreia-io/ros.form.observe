# Public operations ---------------------------------------------------------

#' Prepare the catalogue snapshot for ObServe source data
#' @param export_settings Export settings from [export_settings()].
#' @return The absolute path to the ObServe catalogue snapshot.
#' @details Selects the tables required by the ObServe form model, the
#'   source lookups for the mapping and the export rules.
#'   The workspace source settings supply the catalogue locations.
#'   Reuses an existing snapshot after checking that it has the required tables.
#' @export
prepare_observe_catalogue <- function(export_settings) {
  paths <- export_paths(export_settings)$workspace
  mapping <- form.model::read_mapping_configuration(paths$mapping_path)
  model <- form.model::read_form_model(paths$observe_form_path)
  prepare_export_catalogue(
    model, paths$observe_catalogue_directory, observe_export_tables(mapping, export_settings$gear),
    sources_path = paths$observe_catalogues_sources_path,
    read_configuration = function(sources_path) read_observe_export_catalogue_configuration(
      export_settings, sources_path)
  )$directory
}

#' Prepare the catalogue snapshot for the target ROS version
#' @inheritParams prepare_observe_catalogue
#' @return The absolute path to the ROS catalogue snapshot.
#' @details Selects the tables required by the ROS form model and the target
#'   mapping. The workspace source settings supply the catalogue locations.
#'   Reuses an existing snapshot after verifying its required tables.
#' @export
prepare_ros_catalogue <- function(export_settings) {
  paths <- export_paths(export_settings)$workspace
  mapping <- form.model::read_mapping_configuration(paths$mapping_path)
  model <- form.model::read_form_model(paths$ros_form_path)
  prepare_export_catalogue(
    model, paths$ros_catalogue_directory, ros_mapping_tables(mapping),
    sources_path = paths$ros_catalogues_sources_path,
    read_configuration = read_ros_export_catalogue_configuration
  )$directory
}

# Internal helpers ----------------------------------------------------------

#' Find additional ObServe tables read by the mappings and export rules
#' @param mapping Loaded mapping configuration.
#' @param gear Selected ROS form gear.
#' @return Table IDs grouped by catalogue.
#' @keywords internal
observe_export_tables <- function(mapping, gear) {
  tables <- unlist(lapply(mapping$mappings, function(alternatives) {
    lapply(alternatives, function(entry) {
      if (!is.null(entry$source$property)) entry$source$table
    })
  }), use.names = FALSE)
  required <- stats::setNames(list(tables), mapping$catalogues$source$catalogue)
  if (identical(gear, ros.form.model::ROS_GEAR_LL))
    required$code_lists <- c(required$code_lists, "common.enginemake")
  required
}

#' Find the target tables read by ROS mappings
#' @param mapping Loaded mapping configuration.
#' @return Table IDs grouped by catalogue.
#' @keywords internal
ros_mapping_tables <- function(mapping) {
  stats::setNames(list(names(mapping$mappings)), mapping$catalogues$target$catalogue)
}

#' Read the catalogue settings for the selected ObServe form
#' @param export_settings Active export settings.
#' @param sources_path Path to the ObServe catalogue source settings.
#' @return The catalogue configuration for the selected form.
#' @keywords internal
read_observe_export_catalogue_configuration <- function(export_settings, sources_path) {
  path <- system.file(export_settings$observe_version, export_settings$gear, "catalogues-configuration.yaml",
    package = "ros.form.observe", mustWork = TRUE)
  form.model::read_catalogues_configuration(path, sources_path = sources_path)
}

#' Read the ROS catalogue settings for an export
#' @param sources_path Path to the ROS catalogue source settings.
#' @return The ROS catalogue configuration.
#' @keywords internal
read_ros_export_catalogue_configuration <- function(sources_path) {
  ros.form.model::read_ros_catalogues_configuration(sources_path = sources_path, prompt = TRUE)
}

#' Save the catalogue tables selected by a form model and mapping
#' @param model Loaded form model.
#' @param directory Destination for the local catalogue snapshot.
#' @param mapping_tables Additional table IDs grouped by catalogue.
#' @param sources_path Workspace YAML containing source overrides.
#' @param read_configuration Function that reads the configuration with those overrides.
#' @return The snapshot path, its configuration and the verified tables in memory.
#' @keywords internal
prepare_export_catalogue <- function(model, directory, mapping_tables, sources_path,
                                     read_configuration) {
  reuse_snapshot <- dir.exists(directory)
  if (reuse_snapshot) {
    configuration <- form.model::read_catalogues_snapshot_configuration(directory)
  } else {
    if (!file.exists(sources_path)) stop("Missing catalogue source settings: ", sources_path, call. = FALSE)
    configuration <- read_configuration(sources_path)
  }
  resolved <- form.model::resolve_form_catalogue_lookups(model, configuration)
  lookups <- attr(resolved, "reference_lookups", exact = TRUE)
  model_tables <- vapply(lookups, `[[`, character(1), "table")
  groups <- vapply(lookups, `[[`, character(1), "catalogue")
  required_tables <- split(model_tables, groups)

  for (group in names(mapping_tables)) {
    required_tables[[group]] <- unique(c(required_tables[[group]], mapping_tables[[group]]))
  }

  catalogues <- lapply(names(required_tables), function(group) {
    form.model::load_catalogue_tables(unique(required_tables[[group]]),
      configuration$catalogues[[group]]$source)
  })
  names(catalogues) <- names(required_tables)
  if (!reuse_snapshot) {
    catalogues <- save_export_catalogues(directory, configuration, catalogues)
  }
  directory <- normalizePath(directory, winslash = "/", mustWork = TRUE)
  for (group in names(catalogues)) {
    group_directory <- file.path(directory, group)
    inventory <- catalogues[[group]]$catalogue
    catalogues[[group]]$paths <- stats::setNames(file.path(group_directory, inventory$csv_path), inventory$id)
    configuration$catalogues[[group]]$source <- form.model::create_catalogue_source(group_directory)
  }
  list(directory = directory, configuration = configuration, tables = catalogues)
}

#' Save the verified export catalogues as a portable snapshot
#' @param directory Destination for the local catalogue snapshot.
#' @param configuration Loaded catalogue configuration.
#' @param catalogues Named list of verified tables grouped by catalogue.
#' @return Verified tables with their saved inventory and publication metadata.
#' @keywords internal
save_export_catalogues <- function(directory, configuration, catalogues) {
  dir.create(dirname(directory), recursive = TRUE, mode = "0700", showWarnings = FALSE)
  staging_directory <- tempfile("catalogue-", tmpdir = dirname(directory))
  if (!dir.create(staging_directory, mode = "0700")) {
    stop("Cannot stage catalogue: ", directory, call. = FALSE)
  }
  on.exit(unlink(staging_directory, recursive = TRUE), add = TRUE)
  configuration$catalogues <- configuration$catalogues[names(catalogues)]
  for (group in names(catalogues)) {
    catalogues[[group]] <- form.model::write_catalogue_snapshot(
      catalogues[[group]], file.path(staging_directory, group))
    tables <- configuration$catalogues[[group]]$tables
    configuration$catalogues[[group]]$tables <- tables[names(tables) %in% catalogues[[group]]$catalogue$id]
  }
  form.model::write_catalogues_snapshot_configuration(configuration, staging_directory)
  if (file.exists(directory) || !file.rename(staging_directory, directory)) {
    stop("Cannot save catalogue: ", directory, call. = FALSE)
  }
  catalogues
}
