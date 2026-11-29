# Row rules ------------------------------------------------------------------

#' Select sets with a positive recorded light count
#' @param inputs Set records with lights per basket and total baskets.
#' @param context,parameters Arguments supplied by the export engine.
#' @return One source row index per selected set.
#' @keywords internal
row_select_sets_with_lights <- function(inputs, context, parameters) {
  sets <- inputs$records
  as.list(which(sets$lightsticksPerBasketCount > 0L & sets$totalBasketsCount > 0L))
}

#' Group hook compositions by fishing set and ROS hook code
#' @param inputs ObServe hook composition records for the trip.
#' @param context Rule context with prepared hook reference lookups.
#' @param parameters Arguments supplied by the export engine.
#' @return Row groups and, when needed, a warning listing skipped compositions.
#' @keywords internal
row_group_hook_compositions <- function(inputs, context, parameters) {
  hooks <- inputs$records
  if (!nrow(hooks)) return(list())

  resolved <- resolve_hook_codes(hooks, context$resources)
  kept <- which(!is.na(resolved$code))
  groups <- split(kept, list(hooks$fishingSet[kept], resolved$code[kept]), drop = TRUE)
  skipped <- is.na(resolved$code)
  if (!any(skipped)) return(groups)

  details <- data.frame(hooks[skipped, c("fishingSet", "topiaId", "proportion"), drop = FALSE],
    resolved[skipped, c("type", "size", "reason"), drop = FALSE], row.names = NULL)
  list(status = EXPORT_RESULT_STATUS_WARNING, groups = groups,
    message = "Some hook compositions have missing or unsupported types or sizes.",
    details = list(compositions = details))
}

#' Group bait compositions by set, ROS species and ROS condition
#' @param inputs ObServe bait composition records for the trip.
#' @param context Rule context with the prepared bait correspondences.
#' @param parameters Arguments supplied by the export engine.
#' @return Row groups and, when needed, a warning listing skipped compositions.
#' @keywords internal
row_group_bait_compositions <- function(inputs, context, parameters) {
  bait <- inputs$records
  if (!nrow(bait)) return(list())

  mappings <- context$resources$mapping_references
  species <- form.references::map_reference_values(mappings, "refs_biology.bait_species", bait$baitType)
  conditions <- form.references::map_reference_values(mappings, "refs_biology.bait_conditions",
    bait$baitSettingStatus)
  skipped <- species$status != "resolved" | conditions$status != "resolved"
  kept <- which(!skipped)
  groups <- split(kept, list(bait$fishingSet[kept], species$target_value[kept],
    conditions$target_value[kept]), drop = TRUE)
  if (!any(skipped)) return(groups)

  details <- data.frame(
    bait[skipped, c("fishingSet", "topiaId", "baitType", "baitSettingStatus", "proportion"), drop = FALSE],
    species_status = species$status[skipped], condition_status = conditions$status[skipped], row.names = NULL)
  list(status = EXPORT_RESULT_STATUS_WARNING, groups = groups,
    message = "Some bait compositions have an unresolved species or condition.",
    details = list(compositions = details))
}

#' Select catches with a resolved ROS species
#' @param inputs ObServe catch records for the trip.
#' @param context Rule context with the species configuration, prepared catalogues and identity cache.
#' @param parameters Arguments supplied by the export engine.
#' @return One source row index per resolved catch, with a warning for skipped catches.
#' @keywords internal
row_select_catches_with_resolved_species <- function(inputs, context, parameters) {
  catches <- inputs$records
  species_field <- context$resources$export_configuration$sheets[["E-SET-CATCHES"]]$fields$species
  species_ids <- unique(catches$species)
  resolved <- vapply(species_ids, function(id) {
    is.character(resolve_catalogue_mapping(list(value = id), context, species_field$parameters))
  }, logical(1))
  kept <- catches$species %in% species_ids[resolved]
  cache_catch_ids(catches[kept, c("fishingSet", "topiaId"), drop = FALSE], context, parameters)
  groups <- as.list(which(kept))
  if (all(kept)) return(groups)

  skipped <- catches[!kept, c("fishingSet", "topiaId", "species"), drop = FALSE]
  catalogue <- context$resources$observe_references[["code_lists/common.species/topiaid"]]$data
  skipped$faocode <- catalogue$faocode[match(skipped$species, catalogue$topiaid)]
  list(status = EXPORT_RESULT_STATUS_WARNING, groups = groups,
    message = "Some catches were skipped because their species could not be mapped.",
    details = list(catches = skipped))
}

#' Select individually recorded catches with a length and an exported parent
#' @param inputs ObServe catch records and length measurements for the trip.
#' @param context Rule context with the exported catch IDs in the identity cache.
#' @param parameters Arguments supplied by the export engine.
#' @return One source row index per eligible individual catch.
#' @keywords internal
row_select_measured_specimens <- function(inputs, context, parameters) {
  catches <- inputs$records
  # ObServe stores the INDIVIDUAL acquisition mode as ordinal zero.
  candidates <- which(catches$acquisitionMode %in% 0L & catches$count %in% 1L &
    catches$topiaId %in% inputs$measurements$catch[!is.na(inputs$measurements$size)])
  context$field <- "catch_id"
  has_parent <- vapply(catches$topiaId[candidates], function(catch_id) {
    is.character(form.tools::export_identity_cache_read(list(source_id = catch_id), context, parameters))
  }, logical(1))
  as.list(candidates[has_parent])
}

#' Select exported specimens of species of special interest
#' @param inputs ObServe catch records for the trip.
#' @param context Rule context with the cached IDs, exported catches and ROS species catalogue.
#' @param parameters Arguments supplied by the export engine.
#' @return One source row index per exported SSI specimen.
#' @keywords internal
row_select_ssi_specimens <- function(inputs, context, parameters) {
  read_cached_ids <- function(source_ids, field) {
    context$field <- field
    vapply(source_ids, function(id) {
      cached <- form.tools::export_identity_cache_read(list(source_id = id), context, parameters)
      if (is.character(cached)) cached else NA_character_
    }, character(1), USE.NAMES = FALSE)
  }

  catches <- inputs$records
  selected <- which(!is.na(read_cached_ids(catches$topiaId, "specimen_id")))
  if (!length(selected)) return(list())

  species <- context$resources$ros_references[["code_lists/refs_biology.species/code"]]$data
  ssi_codes <- species$code[species$is_ssi %in% "1"]
  exported <- context$target_tables[["E-SET-CATCHES"]]
  ssi_catches <- exported[exported$species %in% ssi_codes, , drop = FALSE]

  set_ids <- read_cached_ids(catches$fishingSet[selected], "set_id")
  catch_ids <- read_cached_ids(catches$topiaId[selected], "catch_id")
  ssi_keys <- paste(ssi_catches$set_id, ssi_catches$catch_id, sep = "/")
  matched <- !is.na(set_ids) & !is.na(catch_ids) & paste(set_ids, catch_ids, sep = "/") %in% ssi_keys
  as.list(selected[matched])
}

# Field rules ----------------------------------------------------------------

#' Count distinct sets linked to observation activities that allow sets
#' @param inputs Extracted sets and activities for one trip.
#' @param context Rule context containing the prepared ObServe references.
#' @param parameters Arguments supplied by the export engine.
#' @return The count of conducted sets.
#' @keywords internal
field_count_conducted_sets <- function(inputs, context, parameters) {
  activity_types <- context$resources$observe_references[["code_lists/ll_common.vesselactivity/topiaid"]]$data
  if (is.null(activity_types))
    stop("Prepare the ObServe activity catalogue before counting the conducted sets.", call. = FALSE)
  eligible_types <- tolower(activity_types$observation) %in% "true" &
    tolower(activity_types$allowset) %in% "true"
  eligible_type_ids <- activity_types$topiaid[eligible_types]
  activities <- inputs$activities
  eligible_activity_ids <- activities$topiaId[activities$vesselActivity %in% eligible_type_ids]
  sets <- inputs$sets
  length(unique(sets$topiaId[sets$activity %in% eligible_activity_ids]))
}

#' Reuse the conducted-set count for the observed-set total
#' @param inputs,parameters Arguments supplied by the export engine.
#' @param context Rule context containing the earlier values of the current row.
#' @return The conducted-set count, or an omitted result when the count is missing.
#' @keywords internal
field_reuse_conducted_set_count <- function(inputs, context, parameters) {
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
field_resolve_vessel_flag <- function(inputs, context, parameters) {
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
field_resolve_licensed_targets <- function(inputs, context, parameters) {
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
field_resolve_trip_equipment <- function(inputs, context, parameters) {
  if (any(inputs$used, na.rm = TRUE)) return("TRUE")

  mitigation_types <- context$resources$observe_references[["code_lists/ll_common.mitigationtype/topiaid"]]$data
  if (is.null(mitigation_types))
    stop("Prepare the ObServe mitigation catalogue before resolving trip equipment.", call. = FALSE)
  equipment_ids <- mitigation_types$topiaid[mitigation_types$code %in% parameters$code]
  if (any(inputs$mitigation_types %in% equipment_ids)) "TRUE" else "NAV"
}

#' Estimate the number of ordinary floats set from the basket count
#' @param inputs Recorded total number of baskets supplied as `baskets`.
#' @param context,parameters Arguments supplied by the export engine.
#' @return One less than the basket count, or `NULL` if the count is missing or nonpositive.
#' @keywords internal
field_calculate_total_floats <- function(inputs, context, parameters) {
  baskets <- inputs$baskets
  if (!isTRUE(baskets > 0L)) return(NULL)
  baskets - 1L
}

#' Select one of the three most-used floatline lengths for a set
#' @param inputs Floatline composition rows with lengths in metres and proportions.
#' @param context Rule context supplied by the export engine.
#' @param parameters Rule parameters containing the target `slot` (1, 2 or 3).
#' @return The selected length, with a warning on the first slot if other lengths
#'   were left out, or a missing value when no length is available for this slot.
#' @keywords internal
field_select_floatline_length <- function(inputs, context, parameters) {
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
field_resolve_leader_material_type <- function(inputs, context, parameters) {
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
field_sum_leader_material_proportions <- function(inputs, context, parameters) {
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
field_select_branchline_length_bound <- function(inputs, context, parameters) {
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
field_select_trip_target_species <- function(inputs, context, parameters) {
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
field_calculate_set_light_total <- function(inputs, context, parameters) {
  inputs$lights_per_basket * inputs$baskets
}

#' Resolve whether a set used weighted branchlines
#' @param inputs ObServe weighted snap and weighted swivel flags.
#' @param context,parameters Arguments supplied by the export engine.
#' @return The ROS code `"TRUE"` when either flag is true, or `"FALSE"` otherwise.
#' @keywords internal
field_resolve_branchline_weighting <- function(inputs, context, parameters) {
  if (any(inputs$weighted_snap, inputs$weighted_swivel, na.rm = TRUE)) "TRUE" else "FALSE"
}

#' Estimate the sinker weight from weighted branchline components
#' @param inputs ObServe snap and swivel weighting flags and weights in kilograms.
#' @param context,parameters Arguments supplied by the export engine.
#' @return The combined weight in grams or a diagnostic identifying missing weights.
#' @keywords internal
field_calculate_sinker_weight_g <- function(inputs, context, parameters) {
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
field_estimate_weighted_branchline_percentage <- function(inputs, context, parameters) {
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
field_resolve_branchline_configuration_id <- function(inputs, context, parameters) {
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
field_copy_configured_branchline_count <- function(inputs, context, parameters) {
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
field_select_other_mitigation_measure <- function(inputs, context, parameters) {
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

#' Read the ROS code shared by a group of hook compositions
#' @param inputs ObServe hook types and sizes from one row group.
#' @param context Rule context with prepared hook reference lookups.
#' @param parameters Arguments supplied by the export engine.
#' @return The group's ROS hook code.
#' @keywords internal
field_read_grouped_hook_code <- function(inputs, context, parameters) {
  resolve_hook_codes(inputs$hooks[1L, , drop = FALSE], context$resources)$code
}

#' Sum the recorded shares for one hook code in a fishing set
#' @param inputs Recorded proportions for the selected hook compositions.
#' @param context,parameters Arguments supplied by the export engine.
#' @return The sum of the selected percentages.
#' @keywords internal
field_sum_hook_proportions <- function(inputs, context, parameters) {
  sum(inputs$hooks$proportion)
}

#' Read the catalogue code shared by a bait composition group
#' @param inputs One column of ObServe catalogue IDs for the group, supplied as `value`.
#' @param context Rule context with the prepared bait correspondences.
#' @param parameters Rule parameters containing the target catalogue table ID.
#' @return The group's ROS species or condition code.
#' @keywords internal
field_read_grouped_bait_code <- function(inputs, context, parameters) {
  resolve_catalogue_mapping(list(value = inputs$value[1L, 1L]), context, parameters)
}

#' Sum the recorded bait shares within a group
#' @param inputs Recorded proportions of the bait compositions in the group.
#' @param context,parameters Arguments supplied by the export engine.
#' @return The sum of the recorded percentages.
#' @keywords internal
field_sum_bait_proportions <- function(inputs, context, parameters) {
  sum(inputs$bait$proportion)
}

#' Resolve the detailed ROS fate of an ObServe catch
#' @param inputs ObServe catch fate ID supplied as `fate`.
#' @param context Rule context with the previously resolved fate type and prepared catalogues.
#' @param parameters Arguments supplied by the export engine.
#' @return The detailed ROS fate code or an unresolved diagnostic.
#' @keywords internal
field_resolve_catch_fate_code <- function(inputs, context, parameters) {
  source <- context$resources$observe_references[["code_lists/ll_common.catchfate/topiaid"]]
  target <- context$resources$ros_references[["code_lists/refs_biology.fates/code"]]
  if (is.null(source) || is.null(target))
    stop("Prepare the ObServe and ROS fate catalogues before exporting catch fates.", call. = FALSE)

  source_rows <- form.references::reference_match_rows(source, inputs$fate)[[1L]]
  source_fate <- source$data$code[source_rows]
  codes <- c(ESC = "ES", RET = "UN", DIS = "UN")
  fate_code <- unname(codes[source_fate])
  fate_type <- context$target_row[["fate_type"]]
  if (length(fate_code) == 1L && !is.na(fate_code) &&
      sum(target$data$type_of_fate_code %in% fate_type & target$data$code %in% fate_code) == 1L)
    return(fate_code)

  list(status = EXPORT_RESULT_STATUS_UNRESOLVED,
    message = "Could not resolve a unique ROS fate type and code for the catch.",
    details = list(observe_fate = source_fate, fate_type = fate_type, fate_code = fate_code))
}

#' Read one component of a recorded specimen length
#' @param inputs ObServe length measurements for one specimen.
#' @param context Rule context with the prepared measurement correspondences.
#' @param parameters The length slot and component to fill.
#' @return One field value. The first type field reports omitted measurements.
#' @keywords internal
field_select_specimen_length <- function(inputs, context, parameters) {
  if (!nrow(inputs$measures)) return(NULL)

  lengths <- resolve_specimen_lengths(inputs$measures, context$resources$mapping_references)
  selected <- which(is.na(lengths$reason))
  value <- lengths[[parameters$component]][selected[parameters$slot]]
  if (parameters$slot != 1L || parameters$component != "type" || length(selected) == nrow(lengths))
    return(value)

  omitted <- lengths[!is.na(lengths$reason),
    c("topiaId", "sizeMeasureType", "size", "sizeMeasureMethod", "reason"), drop = FALSE]
  source_types <- context$resources$observe_references[["code_lists/common.sizemeasuretype/topiaid"]]$data
  omitted$type_code <- source_types$code[match(omitted$sizeMeasureType, source_types$topiaid)]
  status <- if (length(selected)) EXPORT_RESULT_STATUS_WARNING else EXPORT_RESULT_STATUS_UNRESOLVED
  list(status = status, value = value,
    message = "Some ObServe length measurements could not be exported.",
    details = list(measurements = omitted))
}

#' Fill one field from the specimen's sole weight measurement
#' @param inputs ObServe weight measurements for one specimen.
#' @param context Rule context with the prepared references and correspondences.
#' @param parameters The weight component to fill.
#' @return A recorded weight, a mapped code or a finding for an omitted value.
#' @keywords internal
field_resolve_specimen_weight <- function(inputs, context, parameters) {
  measures <- inputs$measures
  if (!nrow(measures)) return(NULL)

  component <- parameters$component
  if (nrow(measures) > 1L) {
    if (component != "weight_processing_type") return(NULL)
    return(list(status = EXPORT_RESULT_STATUS_WARNING, value = NA_character_,
      message = "Several ObServe weights were recorded for this specimen.",
      details = list(measurements = measures)))
  }
  if (component == "weight_value_kg") return(measures$weight[[1L]])

  reference <- switch(component,
    weight_processing_type = list(column = "weightMeasureType", source = "common.weightmeasuretype",
      target = "refs_fishery.fish_processing_types"),
    weight_estimation_method = list(column = "weightMeasureMethod", source = "common.weightmeasuremethod",
      target = "refs_biology.weight_measurement_tools"))
  source_id <- measures[[reference$column]][[1L]]
  source_index <- context$resources$observe_references[[paste("code_lists", reference$source, "topiaid", sep = "/")]]
  source_rows <- form.references::reference_match_rows(source_index, source_id)[[1L]]
  details <- list(measurement_id = measures$topiaId[[1L]], source_table = reference$source,
    source_value = source_id, target_table = reference$target)

  if (length(source_rows) != 1L) {
    return(list(status = EXPORT_RESULT_STATUS_WARNING, value = NA_character_,
      message = "The ObServe weight reference did not identify one catalogue entry.",
      details = details))
  }

  mapped <- form.references::map_reference_values(context$resources$mapping_references,
    reference$target, source_id)
  if (identical(mapped$status, "resolved")) return(mapped$target_value)

  list(status = EXPORT_RESULT_STATUS_WARNING, value = NA_character_,
    message = "The ObServe weight reference did not resolve to a ROS code.",
    details = c(details, list(mapping_status = mapped$status, mapping_stage = mapped$stage)))
}

#' Resolve the ROS depredation source for a specimen
#' @param inputs ObServe depredation flag and linked predator species IDs.
#' @param context Rule context with prepared species and source correspondences.
#' @param parameters Arguments supplied by the export engine.
#' @return A ROS source code or a finding when the predator entries cannot be resolved to one source.
#' @keywords internal
field_resolve_depredation_source <- function(inputs, context, parameters) {
  if (!isTRUE(inputs$depredated)) return(NULL)
  if (!length(inputs$predators)) return("UN")

  mapped <- form.references::map_reference_values(context$resources$mapping_references,
    "refs_biology.depredation_sources", unique(inputs$predators))
  categories <- unique(mapped$target_value)
  all_resolved <- all(mapped$status == "resolved")
  if (all_resolved && length(categories) == 1L) return(categories[[1L]])

  species <- context$resources$observe_references[["code_lists/common.species/topiaid"]]$data
  predators <- data.frame(source_id = mapped$source_value,
    fao_code = species$faocode[match(mapped$source_value, species$topiaid)],
    ros_source = mapped$target_value, mapping_status = mapped$status, mapping_stage = mapped$stage)
  message <- if (all_resolved) "The recorded predators map to different ROS depredation sources." else
    "At least one recorded predator has no resolved ROS depredation source."
  list(status = EXPORT_RESULT_STATUS_WARNING, value = NA_character_, message = message,
    details = list(predators = predators))
}

#' Map the recorded release condition and flag a contradiction with capture
#' @param inputs ObServe release condition in `value` and the catch fate ID.
#' @param context Rule context with prepared catalogues and the exported capture condition.
#' @param parameters Arguments supplied by the export engine.
#' @return A ROS condition code or a finding.
#' @keywords internal
field_resolve_release_condition <- function(inputs, context, parameters) {
  if (is.null(inputs$value) || is.na(inputs$value) || !nzchar(inputs$value)) {
    fates <- context$resources$observe_references[["code_lists/ll_common.catchfate/topiaid"]]
    rows <- form.references::reference_match_rows(fates, inputs$fate)[[1L]]
    if (identical(fates$data$code[rows], "DIS")) return("UN")
    return(NULL)
  }

  release <- resolve_catalogue_mapping(list(value = inputs$value), context,
    list(target = "refs_biology.individual_conditions"))
  capture <- context$target_row[["condition_at_capture"]]
  if (identical(capture, "DE") && is.character(release) &&
      release %in% c("A0", "A1", "A2", "A3", "AU")) {
    return(list(status = EXPORT_RESULT_STATUS_WARNING, value = release,
      message = "The specimen was recorded as dead at capture and alive at release.",
      details = list(condition_at_capture = capture, condition_at_release = release)))
  }
  release
}

#' Resolve the ROS gear interaction from the recorded ObServe hook position
#' @param inputs ObServe hook position ID supplied as `value`.
#' @param context Rule context with prepared position references and correspondences.
#' @param parameters Arguments supplied by the export engine.
#' @return A ROS interaction code or a finding for an unresolved recorded position.
#' @keywords internal
field_resolve_gear_interaction <- function(inputs, context, parameters) {
  if (is.null(inputs$value) || is.na(inputs$value) || !nzchar(inputs$value)) return("UK")

  mapped <- resolve_catalogue_mapping(inputs, context, list(target = "refs_biology.gear_interactions"))
  if (is.list(mapped)) {
    positions <- context$resources$observe_references[["code_lists/ll_observation.hookposition/topiaid"]]$data
    position <- match(inputs$value, positions$topiaid)
    mapped$details$source_code <- positions$code[position]
    mapped$details$source_label <- positions$label1[position]
  }
  mapped
}

#' Resolve the hook on the branchline linked to a specimen
#' @param inputs The catch's branchline ID and branchlines in its fishing set.
#' @param context Rule context containing prepared hook catalogues.
#' @param parameters Arguments supplied by the export engine.
#' @return A ROS hook code, a blank value, or a finding for an unresolved linked hook.
#' @keywords internal
field_resolve_specimen_hook <- function(inputs, context, parameters) {
  branchline_id <- inputs$branchline_id
  if (is.null(branchline_id) || is.na(branchline_id) || !nzchar(branchline_id)) return(NULL)

  row <- match(branchline_id, inputs$branchlines$topiaId)
  if (is.na(row)) {
    return(list(status = EXPORT_RESULT_STATUS_WARNING, value = NA_character_,
      message = "The linked ObServe branchline was not found in the fishing set.",
      details = list(branchline_id = branchline_id)))
  }
  branchline <- inputs$branchlines[row, , drop = FALSE]
  hook <- c(branchline$hookType, branchline$hookSize)
  if (all(is.na(hook) | !nzchar(hook))) return(NULL)

  resolved <- resolve_hook_codes(branchline, context$resources)
  if (!is.na(resolved$code)) return(resolved$code)

  list(status = EXPORT_RESULT_STATUS_WARNING, value = NA_character_,
    message = "The linked ObServe branchline has an incomplete or unsupported hook.",
    details = list(branchline_id = branchline_id, hook_type = resolved$type,
      hook_size = resolved$size, reason = resolved$reason))
}

#' Resolve the specimen's leader material from its branchline or fishing set
#' @param inputs Catch branchline ID, set branchlines and set composition material IDs.
#' @param context Rule context with the prepared line-material correspondence.
#' @param parameters Arguments supplied by the export engine.
#' @return A ROS leader material code or a finding.
#' @keywords internal
field_resolve_specimen_leader <- function(inputs, context, parameters) {
  branchline_row <- match(inputs$branchline_id, inputs$branchlines$topiaId)
  individual_material <- inputs$branchlines$tracelineType[branchline_row]
  correspondence <- list(target = "refs_fishery.line_material_types")
  if (length(individual_material) == 1L && !is.na(individual_material) && nzchar(individual_material))
    return(resolve_catalogue_mapping(list(value = individual_material), context, correspondence))

  materials <- unique(inputs$compositions)
  recorded <- !is.na(materials) & nzchar(materials)
  if (length(materials) == 1L && recorded)
    return(resolve_catalogue_mapping(list(value = materials), context, correspondence))

  message <- if (sum(recorded) > 1L) "ObServe records mixed leader materials for this set." else
    "ObServe does not provide a complete leader material for this specimen."
  list(status = EXPORT_RESULT_STATUS_UNRESOLVED, message = message,
    details = list(branchline_id = inputs$branchline_id, set_materials = materials))
}

#' Resolve whether a specimen was brought on board from its catch fate
#' @param inputs ObServe catch fate supplied as `fate`.
#' @param context Rule context with the ObServe catch-fate catalogue.
#' @param parameters Arguments supplied by the export engine.
#' @return The ROS logical response `"TRUE"` or `"NAV"`.
#' @keywords internal
field_resolve_brought_onboard <- function(inputs, context, parameters) {
  fates <- context$resources$observe_references[["code_lists/ll_common.catchfate/topiaid"]]
  rows <- form.references::reference_match_rows(fates, inputs$fate)[[1L]]
  if (identical(fates$data$code[rows], "RET")) "TRUE" else "NAV"
}

# Helpers --------------------------------------------------------------------

#' Map specimen lengths and select up to two in ObServe measurement ID order
#' @param measures Recorded ObServe length measurements for one specimen.
#' @param mappings Prepared measurement type and tool correspondences.
#' @return The ordered measurements with ROS values and reasons for any omissions.
#' @keywords internal
resolve_specimen_lengths <- function(measures, mappings) {
  measures <- measures[order(measures$topiaId, method = "radix"), , drop = FALSE]
  types <- form.references::map_reference_values(mappings, "refs_biology.measurements", measures$sizeMeasureType)
  tools <- form.references::map_reference_values(mappings, "refs_biology.measurement_tools",
    measures$sizeMeasureMethod)
  measures$type <- types$target_value
  measures$value_cm <- floor(measures$size)
  measures$measuring_tool <- tools$target_value
  measures$reason <- ifelse(is.na(measures$size), "missing_length",
    ifelse(is.na(measures$type), "unmapped_type",
      ifelse(is.na(measures$measuring_tool), "unmapped_tool", NA_character_)))
  extra <- utils::tail(which(is.na(measures$reason)), -2L)
  measures$reason[extra] <- "extra_measurement"
  measures
}

#' Assign and cache four-digit per-set IDs for the exported catches
#' @param catches Selected ObServe catch IDs and their parent fishing sets.
#' @param context Rule context with the export identity cache.
#' @param parameters Arguments supplied by the export engine.
#' @return The catch IDs are stored in the identity cache.
#' @keywords internal
cache_catch_ids <- function(catches, context, parameters) {
  order_by_set <- order(catches$fishingSet, catches$topiaId, method = "radix")
  ordered <- catches[order_by_set, , drop = FALSE]
  numbers <- sequence(rle(ordered$fishingSet)$lengths)
  if (any(numbers > 9999L))
    stop("A fishing set exceeds the four-digit catch ID range.", call. = FALSE)

  context$field <- "catch_id"
  for (index in seq_len(nrow(ordered))) {
    form.tools::export_identity_cache_write(list(
      value = sprintf("%04d", numbers[[index]]), source_id = ordered$topiaId[[index]]),
      context, parameters)
  }
}

#' Resolve recorded ObServe types and sizes against the ROS hook catalogue
#' @param hooks Data frame with ObServe hook type and size IDs.
#' @param resources Export context with prepared ObServe and ROS references.
#' @return A data frame of ObServe codes, ROS codes and reasons for missing codes.
#' @keywords internal
resolve_hook_codes <- function(hooks, resources) {
  types <- resources$observe_references[["code_lists/ll_common.hooktype/topiaid"]]$data
  sizes <- resources$observe_references[["code_lists/ll_common.hooksize/topiaid"]]$data
  target <- resources$ros_references[["code_lists/refs_fishery.hook_and_terminal_devices/code"]]$data
  if (is.null(types) || is.null(sizes) || is.null(target))
    stop("Prepare the ObServe and ROS hook catalogues before exporting hooks.", call. = FALSE)

  type <- types$code[match(hooks$hookType, types$topiaid)]
  size <- sizes$code[match(hooks$hookSize, sizes$topiaid)]
  families <- c(
    "01" = "C", "05" = "C", "06" = "C",
    "02" = "J", "11" = "J", "12" = "J",
    "07" = "H", "08" = "H", "09" = "H", "10" = "H",
    "04" = "S", "03" = "T"
  )
  family <- unname(families[type])
  fractional <- family %in% c("C", "J") & grepl("^[0-9]{1,2}/0$", size)
  sun <- family %in% c("H", "T") & grepl("^[0-9][.][0-9] sun$", size)
  spanish <- family %in% "S" & grepl("^[0-9]{1,2}$", size)
  suffix <- rep(NA_character_, length(size))
  suffix[fractional] <- sprintf("%02d", as.integer(sub("/0$", "", size[fractional])))
  suffix[sun] <- gsub("[^0-9]", "", size[sun])
  suffix[spanish] <- sprintf("%02d", as.integer(size[spanish]))

  code <- paste0(family, suffix)
  code[!code %in% target$code] <- NA_character_
  reason <- ifelse(is.na(family), "unsupported_type",
    ifelse(is.na(size) | size %in% "Unknown", "missing_size", "unsupported_type_size"))
  reason[!is.na(code)] <- NA_character_
  data.frame(type = type, size = size, code = code, reason = reason, stringsAsFactors = FALSE)
}
