# Internal helpers ----------------------------------------------------------

#' Select sets with a positive recorded light count
#' @param inputs Set records with lights per basket and total baskets.
#' @param context,parameters Arguments supplied by the export engine.
#' @return One source row index per selected set.
#' @keywords internal
select_sets_with_lights <- function(inputs, context, parameters) {
  sets <- inputs$records
  as.list(which(sets$lightsticksPerBasketCount > 0L & sets$totalBasketsCount > 0L))
}

#' Count distinct sets linked to a fishing operation
#' @param inputs Extracted sets and activities for one trip.
#' @param context Rule context containing the prepared ObServe references.
#' @param parameters Arguments supplied by the export engine.
#' @return The count of conducted sets.
#' @keywords internal
count_conducted_sets <- function(inputs, context, parameters) {
  activity_types <- context$resources$observe_references[["code_lists/ll_common.vesselactivity/topiaid"]]$data
  if (is.null(activity_types))
    stop("Prepare the ObServe activity catalogue before counting the conducted sets.", call. = FALSE)
  fishing_type_ids <- activity_types$topiaid[activity_types$code %in% "FO"]
  activities <- inputs$activities
  fishing_activity_ids <- activities$topiaId[activities$vesselActivity %in% fishing_type_ids]
  sets <- inputs$sets
  length(unique(sets$topiaId[sets$activity %in% fishing_activity_ids]))
}

#' Reuse the conducted-set count for the observed-set total
#' @param inputs,parameters Arguments supplied by the export engine.
#' @param context Rule context containing the earlier values of the current row.
#' @return The conducted-set count, or an omitted result when the count is missing.
#' @keywords internal
reuse_conducted_set_count <- function(inputs, context, parameters) {
  count <- context$target_row[["observed_trip_summary_number_fishing_sets_conducted"]]
  if (is.null(count))
    stop("Evaluate the conducted-set count before the observed-set count.", call. = FALSE)
  if (is.na(count)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  count
}

#' Map the recorded ObServe vessel flag to a ROS country code
#' @param inputs ObServe vessel identifier supplied as `value`.
#' @param context Rule context containing the vessel lookup and country mapping.
#' @param parameters Arguments supplied by the export engine.
#' @return The ROS country code or a diagnostic when the flag is unresolved.
#' @keywords internal
resolve_vessel_flag <- function(inputs, context, parameters) {
  vessel <- find_observe_vessel(inputs$value, context$resources$observe_references)
  mapped <- form.references::map_reference_values(context$resources$mapping_references,
    "refs_admin.countries", list(vessel$flagcountry))
  if (identical(mapped$status, "resolved")) return(mapped$target_value)
  list(status = EXPORT_RESULT_STATUS_UNRESOLVED,
    message = "Could not map the ObServe vessel flag to a ROS country code.",
    details = list(mapping_status = mapped$status))
}

#' Choose one ROS Target Species code for the whole trip
#' @param inputs Species identifiers from the ObServe trip.
#' @param context Rule context with prepared export references and groups in its resources.
#' @param parameters Arguments supplied by the export engine.
#' @return One ROS code or a diagnostic for an unresolved species list.
#' @keywords internal
resolve_licensed_targets <- function(inputs, context, parameters) {
  ids <- unique(inputs$species)
  if (!length(ids)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  groups <- context$resources$licensed_target_groups
  species <- context$resources$observe_references[["code_lists/common.species/topiaid"]]
  if (is.null(groups) || is.null(species))
    stop("Prepare the ObServe species lookup and licensed target groups before exporting licensed target species.",
      call. = FALSE)
  rows <- form.references::reference_match_rows(species, ids)
  unique_match <- lengths(rows) == 1L
  fao_codes <- rep(NA_character_, length(ids))
  fao_codes[unique_match] <- trimws(species$data$faocode[unlist(rows[unique_match], use.names = FALSE)])
  missing <- is.na(fao_codes) | !nzchar(fao_codes)
  codes <- sort(unique(fao_codes[!missing]))
  if (any(missing))
    return(list(status = EXPORT_RESULT_STATUS_UNRESOLVED, message = "Some trip species lack a unique FAO code.",
      details = list(fao_codes = codes, unresolved_species = ids[missing])))

  group_size <- lengths(groups$species)
  covers <- vapply(groups$species, function(members) all(codes %in% members), logical(1))
  candidates <- which(covers & group_size == length(codes))
  if (!length(candidates)) {
    allowed <- which(covers & groups$match == "subset")
    if (length(allowed)) candidates <- allowed[group_size[allowed] == min(group_size[allowed])]
  }
  if (length(candidates) == 1L) return(groups$code[[candidates]])
  reason <- if (length(candidates)) "Several ROS Target Species codes match " else "No ROS Target Species code covers "
  list(status = EXPORT_RESULT_STATUS_UNRESOLVED, message = paste0(reason, paste(codes, collapse = ", "), "."),
    details = list(fao_codes = codes, candidate_codes = groups$code[candidates]))
}

#' Report whether a trip has recorded use of longline equipment
#' @param inputs Mitigation type IDs and optional use flags for the trip's sets.
#' @param context Rule context containing the ObServe mitigation catalogue.
#' @param parameters Rule parameters containing the ObServe mitigation `code`.
#' @return `"TRUE"` for a positive use flag or matching mitigation, otherwise `"NAV"`.
#' @keywords internal
resolve_trip_equipment <- function(inputs, context, parameters) {
  if (any(inputs$used, na.rm = TRUE)) return("TRUE")

  mitigation_types <- context$resources$observe_references[["code_lists/ll_common.mitigationtype/topiaid"]]$data
  if (is.null(mitigation_types))
    stop("Prepare the ObServe mitigation catalogue before resolving trip equipment.", call. = FALSE)
  equipment_ids <- mitigation_types$topiaid[mitigation_types$code %in% parameters$code]
  if (any(inputs$mitigation_types %in% equipment_ids)) "TRUE" else "NAV"
}

#' Select one of the three most-used floatline lengths for a set
#' @param inputs Floatline composition rows with lengths in metres and proportions.
#' @param context Rule context supplied by the export engine.
#' @param parameters Rule parameters containing the target `slot` (1, 2 or 3).
#' @return The selected length, with a warning on the first slot if other lengths
#'   were left out, or a missing value when no length is available for this slot.
#' @keywords internal
select_floatline_length <- function(inputs, context, parameters) {
  compositions <- inputs$compositions
  if (!nrow(compositions)) return(NULL)

  distinct_lengths <- unique(compositions$length)
  proportions <- unname(rowsum(compositions$proportion, match(compositions$length, distinct_lengths),
    reorder = FALSE)[, 1L])
  ranking <- order(-proportions, distinct_lengths)
  slot <- parameters$slot
  value <- distinct_lengths[ranking[slot]]
  if (slot == 1L && length(ranking) > 3L) {
    omitted <- ranking[-seq_len(3L)]
    return(list(status = EXPORT_RESULT_STATUS_WARNING, value = value,
      message = "More than three floatline lengths were recorded for this set.",
      details = list(omitted_lengths_m = distinct_lengths[omitted],
        omitted_proportions = proportions[omitted])))
  }
  value
}

#' Resolve the leader material for a longline set
#' @param inputs Branchline compositions with traceline types and proportions.
#' @param context Rule context containing the prepared reference mapping.
#' @param parameters Rule parameters containing the target material table.
#' @return A single ROS material code, a missing value, or a review diagnostic.
#' @keywords internal
resolve_leader_material_type <- function(inputs, context, parameters) {
  compositions <- inputs$compositions
  if (!nrow(compositions)) return(NULL)

  mapped <- form.references::map_reference_values(context$resources$mapping_references,
    parameters$target, compositions$tracelineType)
  unresolved <- mapped$status != "resolved"
  if (any(unresolved)) {
    return(list(status = EXPORT_RESULT_STATUS_UNRESOLVED, message = "Review unmapped ObServe leader materials.",
      details = list(materials = unique(mapped[unresolved, c("source_value", "status")]))))
  }

  proportions_by_material <- tapply(compositions$proportion, mapped$target_value, sum)
  if (length(proportions_by_material) == 1L) return(names(proportions_by_material)[[1L]])
  list(status = EXPORT_RESULT_STATUS_UNRESOLVED, message = "Review the mixed leader materials for this set.",
    details = list(proportions_by_material = as.list(proportions_by_material)))
}

#' Sum the proportions for the set's resolved leader material
#' @param inputs Branchline composition proportions for the set.
#' @param context Rule context containing the earlier leader material value.
#' @param parameters Arguments supplied by the export engine.
#' @return The summed percentage or an omitted result when the material is unresolved.
#' @keywords internal
sum_leader_material_proportions <- function(inputs, context, parameters) {
  material <- context$target_row[["leader_material_type"]]
  if (is.null(material))
    stop("Export the leader material type before its percentage.", call. = FALSE)
  if (is.na(material)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  sum(inputs$proportions)
}

#' Select the minimum or maximum branchline length for a set
#' @param inputs Recorded branchline lengths in metres.
#' @param context Rule context supplied by the export engine.
#' @param parameters Rule parameters containing the requested `bound`.
#' @return The requested bound or `NULL` when no usable length was recorded.
#' @keywords internal
select_branchline_length_bound <- function(inputs, context, parameters) {
  lengths <- inputs$lengths
  usable_lengths <- lengths[is.finite(lengths) & lengths > 0]
  if (!length(usable_lengths)) return(NULL)

  switch(parameters$bound,
    minimum = min(usable_lengths),
    maximum = max(usable_lengths),
    stop("The branchline length bound must be minimum or maximum.", call. = FALSE))
}

#' Select a trip target species for a longline set
#' @param inputs ObServe trip species identifiers.
#' @param context Rule context containing the prepared species mapping.
#' @param parameters Rule parameters containing the slot (1 to 4).
#' @return A FAO species code, a missing value for an empty slot, or a diagnostic
#'   on the first slot when species could not be mapped or fit in the form.
#' @keywords internal
select_trip_target_species <- function(inputs, context, parameters) {
  mapped <- form.references::map_reference_values(context$resources$mapping_references,
    "refs_biology.species", inputs$targets)
  resolved <- mapped$status == "resolved"
  codes <- sort(unique(mapped$target_value[resolved]), method = "radix")
  code <- codes[parameters$slot]
  if (parameters$slot != 1L) return(code)

  unmapped <- unique(mapped[!resolved, c("source_value", "status")])
  omitted <- codes[-seq_len(4L)]
  if (!nrow(unmapped) && !length(omitted)) return(code)
  status <- if (is.na(code)) EXPORT_RESULT_STATUS_UNRESOLVED else EXPORT_RESULT_STATUS_WARNING
  list(status = status, value = code,
    message = "Some trip target species could not be exported.",
    details = list(unmapped_species = unmapped, omitted_codes = omitted))
}

#' Calculate the number of lights deployed in a set
#' @param inputs Recorded lights per basket and total baskets.
#' @param context,parameters Arguments supplied by the export engine.
#' @return The product of lights per basket and total baskets.
#' @keywords internal
calculate_set_light_total <- function(inputs, context, parameters) {
  inputs$lights_per_basket * inputs$baskets
}

#' Resolve whether a set used weighted branchlines
#' @param inputs ObServe weighted snap and weighted swivel flags.
#' @param context,parameters Arguments supplied by the export engine.
#' @return The ROS code `"TRUE"` when either flag is true, or `"FALSE"` otherwise.
#' @keywords internal
resolve_branchline_weighting <- function(inputs, context, parameters) {
  if (any(inputs$weighted_snap, inputs$weighted_swivel, na.rm = TRUE)) "TRUE" else "FALSE"
}

#' Estimate the sinker weight from weighted branchline components
#' @param inputs ObServe snap and swivel weighting flags and weights in kilograms.
#' @param context,parameters Arguments supplied by the export engine.
#' @return The combined weight in grams or a diagnostic identifying missing weights.
#' @keywords internal
calculate_sinker_weight_g <- function(inputs, context, parameters) {
  components <- inputs$components
  weighted <- c(components$weightedSnap, components$weightedSwivel) %in% TRUE
  weights <- c(snapWeight = components$snapWeight, swivelWeight = components$swivelWeight)
  weights <- weights[weighted]
  missing_fields <- names(weights)[is.na(weights)]
  if (length(missing_fields))
    return(list(status = EXPORT_RESULT_STATUS_UNRESOLVED,
      message = "Weights are missing for flagged branchline components.",
      details = list(missing_fields = missing_fields)))
  sum(weights) * 1000
}

#' Estimate the percentage of weighted branchlines from the set flag
#' @param inputs,parameters Arguments supplied by the export engine.
#' @param context Rule context containing the earlier `branchline_weighted` value.
#' @return `100` for `"TRUE"`, `0` for `"FALSE"`, or `NULL` for a missing response.
#' @keywords internal
estimate_weighted_branchline_percentage <- function(inputs, context, parameters) {
  weighted <- context$target_row[["branchline_weighted"]]
  if (is.null(weighted))
    stop("Export branchline_weighted before its percentage.", call. = FALSE)
  switch(weighted, "TRUE" = 100, "FALSE" = 0)
}

#' Resolve the branchline configuration for a set
#' @param inputs ObServe composition IDs linked to the fishing set.
#' @param context,parameters Arguments supplied by the export engine.
#' @return The sole composition ID, `NULL` for no match, or a blank with a
#'   warning listing the matching IDs when several compositions are linked.
#' @keywords internal
resolve_branchline_configuration_id <- function(inputs, context, parameters) {
  configurations <- inputs$configurations
  if (!length(configurations)) return(NULL)
  if (length(configurations) == 1L) return(configurations[[1L]])

  list(status = EXPORT_RESULT_STATUS_WARNING, value = NA_character_,
    message = "Several ObServe branchline configurations are linked to this set.",
    details = list(configuration_ids = configurations))
}

#' Copy the hook count for a set with one branchline configuration
#' @param inputs Recorded total hook count supplied as `hooks`.
#' @param context Rule context containing the resolved configuration ID in the current row.
#' @param parameters Arguments supplied by the export engine.
#' @return The hook count or `NULL` when the configuration ID is missing.
#' @keywords internal
copy_configured_branchline_count <- function(inputs, context, parameters) {
  configuration_id <- context$target_row[["branchline_details_configuration_number"]]
  if (is.null(configuration_id) || is.na(configuration_id)) return(NULL)
  inputs$hooks
}

#' Select a recorded code for an other-mitigation slot
#' @param inputs ObServe mitigation type IDs recorded for the set.
#' @param context Rule context containing the prepared ObServe mitigation catalogue.
#' @param parameters Rule parameters containing the target `slot` (1 to 4).
#' @return A ROS mitigation code or a missing value for an empty slot. The first
#'   slot carries a warning if any recorded types could not be mapped.
#' @keywords internal
select_other_mitigation_measure <- function(inputs, context, parameters) {
  measures <- unique(inputs$measures)
  if (!length(measures)) return(NULL)

  mitigation_types <- context$resources$observe_references[["code_lists/ll_common.mitigationtype/topiaid"]]$data
  if (is.null(mitigation_types))
    stop("Prepare the ObServe mitigation catalogue before exporting other mitigation measures.", call. = FALSE)
  codes <- mitigation_types$code[match(measures, mitigation_types$topiaid)]
  dedicated <- c("08", "10", "11", "13", "14")
  correspondence <- c(
    "04" = "AA", "07" = "AA",
    "01" = "OT", "02" = "OT", "03" = "OT", "05" = "OT",
    "06" = "OT", "09" = "OT", "12" = "OT", "15" = "OT"
  )
  mapped <- unname(correspondence[codes])
  values <- sort(unique(mapped[!is.na(mapped)]), method = "radix")
  value <- values[parameters$slot]
  unmapped <- is.na(mapped) & !codes %in% dedicated
  if (parameters$slot == 1L && any(unmapped))
    return(list(status = EXPORT_RESULT_STATUS_WARNING, value = value,
      message = "Some ObServe mitigation types could not be mapped.",
      details = list(mitigation_ids = measures[unmapped], mitigation_codes = codes[unmapped])))
  value
}
