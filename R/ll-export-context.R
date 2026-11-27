# Internal helpers ----------------------------------------------------------

#' Get the row rules for longline exports
#' @return A named list of longline row selection callbacks.
#' @keywords internal
get_ll_export_row_rules <- function() {
  list(
    light_rows = select_sets_with_lights,
    hook_composition_rows = group_hook_compositions
  )
}

#' Get the field rules for longline exports
#' @return A named list of longline field callbacks.
#' @keywords internal
get_ll_export_field_rules <- function() {
  list(
    observed_trip_summary_number_fishing_sets_conducted = count_conducted_sets,
    observed_trip_summary_number_fishing_sets_observed = reuse_conducted_set_count,
    identification_flag_or_chartering_state = resolve_vessel_flag,
    licensed_target_species = resolve_licensed_targets,
    trip_equipment = resolve_trip_equipment,
    floatline_length = select_floatline_length,
    leader_material_type = resolve_leader_material_type,
    leader_material_percentage = sum_leader_material_proportions,
    branchline_extreme = select_branchline_length_bound,
    trip_targets = select_trip_target_species,
    light_total = calculate_set_light_total,
    branchline_weighted = resolve_branchline_weighting,
    average_sinker_weight_g = calculate_sinker_weight_g,
    percent_branchline_weighted = estimate_weighted_branchline_percentage,
    branchline_details_configuration_number = resolve_branchline_configuration_id,
    branchline_details_num_branchlines_set = copy_configured_branchline_count,
    mitigation_slots = select_other_mitigation_measure,
    hooks_and_terminal_devices_type = read_grouped_hook_code,
    hooks_and_terminal_devices_percentage = sum_hook_proportions
  )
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
