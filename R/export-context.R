# Public operations ---------------------------------------------------------

#' Load the inputs shared by trips in an export
#' @param export_settings Export settings from [export_settings()].
#' @return An S3 `export_context` containing the settings, paths, both form
#'   models, the mapping definition, the export configuration, row and field rules
#'   for the selected gear, and finalization rules in execution order.
#' @details Run [prepare_export_inputs()] first. Use [prepare_export_references()]
#'   to add the catalogue data, lookup indexes and prepared mapping.
#' @export
load_export_context <- function(export_settings) {
  paths <- export_paths(export_settings)
  inputs <- paths$workspace
  row_rules <- get_shared_export_row_rules()
  field_rules <- get_shared_export_field_rules()
  if (identical(export_settings$gear, ros.form.model::ROS_GEAR_LL)) {
    row_rules <- c(row_rules, get_ll_export_row_rules())
    field_rules <- c(field_rules, get_ll_export_field_rules())
  }

  structure(list(
    settings = export_settings,
    paths = paths,
    observe_form_model = form.model::read_form_model(inputs$observe_form_path),
    ros_form_model = form.model::read_form_model(inputs$ros_form_path),
    mapping_definition = form.model::read_mapping_configuration(inputs$mapping_path),
    export_configuration = form.tools::read_form_export(inputs$export_configuration_path),
    row_rules = row_rules,
    field_rules = field_rules,
    finalization_rules = get_finalization_rules()
  ), class = "export_context")
}

#' Prepare the references shared by trips in an export
#' @param export_context Context from [load_export_context()].
#' @return The context with the reference configurations, tables, indexes and
#'   prepared mapping added, along with the reference resources for the selected
#'   gear. Pass this context as `resources` to export rules that use the prepared
#'   catalogues or correspondences.
#' @details Uses saved catalogue snapshots when available. Otherwise it retrieves
#'   the required tables and saves them before preparing lookups. Form and mapping
#'   lookups use the same tables in memory. A prepared context can be reused.
#' @export
prepare_export_references <- function(export_context) {
  if (!inherits(export_context, "export_context")) {
    stop("Load the context with load_export_context().", call. = FALSE)
  }
  if (!is.null(export_context$mapping_references)) return(export_context)
  paths <- export_context$paths$workspace
  mapping <- export_context$mapping_definition
  observe_catalogue <- prepare_export_catalogue(export_context$observe_form_model,
    paths$observe_catalogue_directory, observe_export_tables(mapping, export_context$settings$gear),
    sources_path = paths$observe_catalogues_sources_path,
    read_configuration = function(sources_path) read_observe_export_catalogue_configuration(
      export_context$settings, sources_path))
  ros_catalogue <- prepare_export_catalogue(export_context$ros_form_model,
    paths$ros_catalogue_directory, ros_mapping_tables(mapping),
    sources_path = paths$ros_catalogues_sources_path,
    read_configuration = read_ros_export_catalogue_configuration)

  configurations <- list(observe = observe_catalogue$configuration, ros = ros_catalogue$configuration)
  tables <- list(observe = observe_catalogue$tables, ros = ros_catalogue$tables)
  export_context$reference_configurations <- configurations
  export_context$reference_tables <- tables
  export_context$observe_references <- form.model::prepare_form_catalogue_lookups(
    export_context$observe_form_model, configurations$observe, catalogues = tables$observe
  )$references
  export_context$ros_references <- form.model::prepare_form_catalogue_lookups(
    export_context$ros_form_model, configurations$ros, catalogues = tables$ros
  )$references
  mapping_catalogues <- tables
  if (identical(export_context$settings$gear, ros.form.model::ROS_GEAR_LL))
    mapping_catalogues <- select_ll_mapping_catalogues(tables)
  export_context$mapping_references <- form.model::prepare_catalogue_mapping(
    mapping, configurations, catalogues = mapping_catalogues
  )
  if (identical(export_context$settings$gear, ros.form.model::ROS_GEAR_LL))
    export_context <- prepare_ll_export_references(export_context)
  export_context
}

# Internal helpers ----------------------------------------------------------

#' Get the row rules shared by all export gears
#' @return A named list of row selection callbacks.
#' @keywords internal
get_shared_export_row_rules <- function() {
  list(
    one_row = select_one_row,
    each_related_row = select_each_related_row
  )
}

#' Get the field rules shared by all export gears
#' @return A named list of field callbacks.
#' @keywords internal
get_shared_export_field_rules <- function() {
  list(
    input = read_export_input,
    constant = read_export_constant,
    constant_to_cache = cache_export_constant,
    copy = copy_source_value,
    catalogue_mapping = resolve_catalogue_mapping,
    knots_to_metres_per_second = convert_knots_to_metres_per_second,
    identity = resolve_source_identity,
    identity_to_cache = form.tools::export_identity_cache_write,
    identity_from_cache = form.tools::export_identity_cache_read,
    format_set_id = format_observe_set_id,
    person_full_name = read_observe_person_name,
    personnel_fishing_master_nationality = resolve_fishing_master_nationality,
    vessel_identity = read_vessel_identity,
    vessel_measurement = read_vessel_measurement,
    vessel_attributes_hull_material = resolve_vessel_hull_material,
    vessel_attributes_main_engine_1_make = read_vessel_engine_make,
    vessel_attributes_main_engine_1_power_value = read_vessel_engine_power_kw,
    vessel_attributes_main_engine_1_power_unit = read_vessel_engine_power_unit,
    harbour_port = resolve_harbour_port,
    harbour_coordinate = read_harbour_coordinate,
    date_at_time = combine_trip_date_and_time
  )
}
