# Internal helpers ----------------------------------------------------------

#' Get the row rules for longline exports
#' @return A named list of longline row selection callbacks.
#' @keywords internal
get_ll_export_row_rules <- function() {
  list(
    light_rows = row_select_sets_with_lights,
    hook_composition_rows = row_group_hook_compositions,
    bait_composition_rows = row_group_bait_compositions,
    catch_rows = row_select_catches_with_resolved_species,
    specimen_rows = row_select_measured_specimens,
    ssi_rows = row_select_ssi_specimens
  )
}

#' Get the field rules for longline exports
#' @return A named list of longline field callbacks.
#' @keywords internal
get_ll_export_field_rules <- function() {
  list(
    observed_trip_summary_number_fishing_sets_conducted = field_count_conducted_sets,
    observed_trip_summary_number_fishing_sets_observed = field_reuse_conducted_set_count,
    identification_flag_or_chartering_state = field_resolve_vessel_flag,
    licensed_target_species = field_resolve_licensed_targets,
    trip_equipment = field_resolve_trip_equipment,
    number_total_floats_set = field_calculate_total_floats,
    floatline_length = field_select_floatline_length,
    leader_material_type = field_resolve_leader_material_type,
    leader_material_percentage = field_sum_leader_material_proportions,
    branchline_extreme = field_select_branchline_length_bound,
    trip_targets = field_select_trip_target_species,
    light_total = field_calculate_set_light_total,
    branchline_weighted = field_resolve_branchline_weighting,
    average_sinker_weight_g = field_calculate_sinker_weight_g,
    percent_branchline_weighted = field_estimate_weighted_branchline_percentage,
    branchline_details_configuration_number = field_resolve_branchline_configuration_id,
    branchline_details_num_branchlines_set = field_copy_configured_branchline_count,
    mitigation_slots = field_select_other_mitigation_measure,
    hooks_and_terminal_devices_type = field_read_grouped_hook_code,
    hooks_and_terminal_devices_percentage = field_sum_hook_proportions,
    grouped_bait_code = field_read_grouped_bait_code,
    bait_percentage = field_sum_bait_proportions,
    fate_code = field_resolve_catch_fate_code,
    length_component = field_select_specimen_length,
    weight_component = field_resolve_specimen_weight,
    predator_class = field_resolve_depredation_source,
    condition_at_release = field_resolve_release_condition,
    gear_interaction = field_resolve_gear_interaction,
    hook_type = field_resolve_specimen_hook,
    leader_material = field_resolve_specimen_leader,
    brought_onboard = field_resolve_brought_onboard
  )
}

#' Select length entries for the longline specimen mappings
#' @param catalogues Prepared ObServe and ROS catalogue tables.
#' @return Catalogue tables for mapping, with measurement types and tools scoped to length.
#' @keywords internal
select_ll_mapping_catalogues <- function(catalogues) {
  for (table in c("refs_biology.measurements", "refs_biology.measurement_tools")) {
    entries <- catalogues$ros$code_lists$data[[table]]
    catalogues$ros$code_lists$data[[table]] <-
      entries[entries$type_of_measurement_code %in% "LN", , drop = FALSE]
  }
  catalogues
}

#' Prepare the reference resources used by longline rules
#' @param export_context Context with prepared ObServe and ROS references.
#' @return The context with licensed target groups when the rule uses them.
#' @keywords internal
prepare_ll_export_references <- function(export_context) {
  licensed_targets <- export_context$export_configuration$sheets[["V-INFO"]]$fields[["licensed_target_species"]]
  if (identical(licensed_targets$rule, "licensed_target_species") &&
      identical(licensed_targets$status, EXPORT_DECLARATION_STATUS_SPECIFIED)) {
    paths <- export_context$paths$workspace
    target_codes <- export_context$reference_tables$ros$code_lists$data[["refs_fishery_config.target_species"]]$code
    export_context$licensed_target_groups <- read_licensed_target_groups(paths$licensed_targets_path, target_codes)
  }
  export_context
}

#' Read the permitted FAO species for each ROS Target Species code
#' @param path Path to the licensed-target correspondence table.
#' @param target_codes Codes in the selected ROS Target Species catalogue.
#' @return A data frame containing each ROS code, its match mode and its species.
#' @keywords internal
read_licensed_target_groups <- function(path, target_codes) {
  groups <- utils::read.csv(path, colClasses = "character", check.names = FALSE, row.names = NULL)
  if (!identical(names(groups), c("code", "match", "species")) || !nrow(groups) ||
      anyDuplicated(groups$code) || any(!groups$code %in% target_codes) ||
      any(!groups$match %in% c("exact", "subset")) || anyNA(groups$species))
    stop("Invalid licensed-target correspondence table: ", path, call. = FALSE)
  groups$species <- lapply(strsplit(trimws(groups$species), "[[:space:]]+"), unique)
  if (any(lengths(groups$species) == 0L))
    stop("Each licensed-target group must list its FAO species: ", path, call. = FALSE)
  groups
}
