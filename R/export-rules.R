# Internal helpers ----------------------------------------------------------

#' Select the only source record for one output row
#' @param inputs,context,parameters Arguments supplied by the export engine.
#' @return One group containing the only source row.
#' @keywords internal
select_one_row <- function(inputs, context, parameters) {
  if (!is.data.frame(inputs$records) || nrow(inputs$records) != 1L)
    stop("one_row requires exactly one source record.", call. = FALSE)
  list(1L)
}

#' Select one output row per related source record
#' @param inputs Related source records selected by the row binding as `records`.
#' @param context,parameters Arguments supplied by the export engine.
#' @return A list containing one source row index per output row.
#' @keywords internal
select_each_related_row <- function(inputs, context, parameters) {
  as.list(seq_len(nrow(inputs$records)))
}

#' Read a value supplied in the batch YAML
#' @param inputs,context,parameters Arguments supplied by the export engine.
#' @return The input value or an omitted result for a blank optional field.
#' @keywords internal
read_export_input <- function(inputs, context, parameters) {
  value <- inputs$value
  if (is.null(value) || is.na(value)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  value
}

#' Return a constant declared in the export configuration
#' @param inputs,context Arguments supplied by the export engine.
#' @param parameters Rule parameters containing `value`.
#' @return The configured value.
#' @keywords internal
read_export_constant <- function(inputs, context, parameters) {
  parameters$value
}

#' Copy a source value into the target field
#' @param inputs Source value supplied as `value`.
#' @param context,parameters Arguments supplied by the export engine.
#' @return The source value as supplied.
#' @keywords internal
copy_source_value <- function(inputs, context, parameters) {
  inputs$value
}

#' Map an ObServe catalogue value to a ROS code
#' @param inputs ObServe identifier supplied as `value`.
#' @param context Rule context containing the prepared catalogue mappings.
#' @param parameters Rule parameters containing the ROS catalogue table ID as `target`.
#' @return The mapped code, an omitted result for missing input, or an unresolved diagnostic.
#' @keywords internal
resolve_catalogue_mapping <- function(inputs, context, parameters) {
  mapped <- form.references::map_reference_values(context$resources$mapping_references,
    parameters$target, inputs$value)
  if (identical(mapped$status, "resolved")) return(mapped$target_value)
  if (identical(mapped$status, "missing_input")) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  list(status = EXPORT_RESULT_STATUS_UNRESOLVED,
    message = paste0("Review the ObServe correspondence for ", parameters$target, "."),
    details = list(source_value = mapped$source_value,
      mapping_status = mapped$status, mapping_stage = mapped$stage))
}

#' Convert a recorded speed from knots to metres per second
#' @param inputs Speed in knots supplied as `value`.
#' @param context,parameters Arguments supplied by the export engine.
#' @return Speed in metres per second, or an omitted result for a missing speed.
#' @keywords internal
convert_knots_to_metres_per_second <- function(inputs, context, parameters) {
  speed <- inputs$value
  if (is.na(speed)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  speed * (1852 / 3600)
}

#' Resolve the provisional identity for the first export pass
#' @param inputs Source identifier supplied by the export engine.
#' @param context Current export rule context.
#' @param parameters Identity key supplied by the declaration.
#' @return The source trip identifier or an unresolved diagnostic for other keys.
#' @keywords internal
resolve_source_identity <- function(inputs, context, parameters) {
  if (identical(parameters[["key"]], "trip")) return(inputs$value)
  list(status = EXPORT_RESULT_STATUS_UNRESOLVED, message = "This identity still needs an agreed export rule.")
}

#' Cache an identity under the current target field name
#' @param inputs Source identifier supplied as `value`.
#' @param context Target field and identity cache for the current export run.
#' @param parameters Arguments supplied by the export engine.
#' @return The identifier stored for the target field.
#' @keywords internal
cache_export_identity <- function(inputs, context, parameters) {
  value <- form.tools::require_nonempty_string(inputs$value, context$field)
  cache <- context$identity_cache
  if (!is.environment(cache)) stop("The export run must provide an identity cache.", call. = FALSE)
  existing <- cache[[context$field]]
  if (!is.null(existing) && !identical(existing, value))
    stop("Conflicting cached identity for ", context$field, ".", call. = FALSE)
  cache[[context$field]] <- value
  value
}

#' Read the identity cached for the current target field
#' @param inputs,parameters Arguments supplied by the export engine.
#' @param context Target field and identity cache for the current export run.
#' @return The cached identifier or an unresolved diagnostic.
#' @keywords internal
read_cached_identity <- function(inputs, context, parameters) {
  value <- context$identity_cache[[context$field]]
  if (is.null(value))
    return(list(status = EXPORT_RESULT_STATUS_UNRESOLVED,
      message = paste0("No cached identity for ", context$field, ".")))
  value
}

#' Format an ObServe set number as a ROS set identifier
#' @param inputs ObServe set number supplied as `number`.
#' @param context,parameters Arguments supplied by the export engine.
#' @return A four-digit text identifier or an unresolved diagnostic.
#' @keywords internal
format_observe_set_id <- function(inputs, context, parameters) {
  number <- inputs$number
  if (length(number) != 1L || is.na(number) || number < 0L || number > 9999L)
    return(list(status = EXPORT_RESULT_STATUS_UNRESOLVED,
      message = "Expected one ObServe set number that fits four digits."))
  sprintf("%04d", number)
}

#' Assemble a full name from the ObServe person record
#' @param inputs ObServe person identifier supplied as `value`.
#' @param context Rule context containing the prepared ObServe person lookup.
#' @param parameters Arguments supplied by the export engine.
#' @return The available name parts, an omitted result for a blank name,
#'   or an unresolved diagnostic when the person lookup fails.
#' @keywords internal
read_observe_person_name <- function(inputs, context, parameters) {
  person <- find_observe_person(inputs$value, context$resources$observe_references)
  if (is.null(person))
    return(list(status = EXPORT_RESULT_STATUS_UNRESOLVED, message = "Expected one ObServe person for the trip."))
  name_parts <- trimws(c(person$firstname, person$lastname))
  name_parts <- name_parts[!is.na(name_parts) & nzchar(name_parts)]
  if (!length(name_parts)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  paste(name_parts, collapse = " ")
}

#' Find an ObServe person by their technical identifier
#' @param person_id Technical identifier recorded on the trip.
#' @param observe_references Prepared ObServe reference lookups.
#' @return One person record or `NULL` when the lookup cannot resolve it.
#' @keywords internal
find_observe_person <- function(person_id, observe_references) {
  people <- observe_references[["registries/common.person/topiaid"]]
  if (is.null(people))
    stop("Prepare the ObServe person lookup before exporting a person.", call. = FALSE)
  rows <- form.references::reference_match_rows(people, person_id)[[1L]]
  if (length(rows) == 1L) people$data[rows, , drop = FALSE] else NULL
}

#' Map the ObServe captain's country for the ROS fishing master
#' @param inputs ObServe captain identifier supplied as `value`.
#' @param context Rule context containing the person lookup and country mapping.
#' @param parameters Arguments supplied by the export engine.
#' @return The ROS country code or a diagnostic when the country is unresolved.
#' @keywords internal
resolve_fishing_master_nationality <- function(inputs, context, parameters) {
  captain <- find_observe_person(inputs$value, context$resources$observe_references)
  mapped <- form.references::map_reference_values(context$resources$mapping_references,
    "refs_admin.countries", list(captain$country))
  if (identical(mapped$status, "resolved")) return(mapped$target_value)
  list(status = EXPORT_RESULT_STATUS_UNRESOLVED,
    message = "Could not map the ObServe captain's country to a ROS country code.",
    details = list(mapping_status = mapped$status))
}

#' Copy a vessel identity field from ObServe
#' @param inputs ObServe vessel identifier supplied as `value`.
#' @param context Rule context containing the ObServe vessel lookup.
#' @param parameters The ObServe vessel property to copy.
#' @return The recorded value, or an omitted value if it cannot be filled.
#' @keywords internal
read_vessel_identity <- function(inputs, context, parameters) {
  vessel <- find_observe_vessel(inputs$value, context$resources$observe_references)
  value <- vessel[[parameters$property]]
  if (is.null(value) || is.na(value) || !nzchar(trimws(value)))
    return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  value
}

#' Find an ObServe vessel by its technical identifier
#' @param vessel_id Technical identifier recorded on the trip.
#' @param observe_references Prepared ObServe reference lookups.
#' @return One vessel record or `NULL` when the lookup cannot resolve it.
#' @keywords internal
find_observe_vessel <- function(vessel_id, observe_references) {
  vessels <- observe_references[["registries/common.vessel/topiaid"]]
  rows <- form.references::reference_match_rows(vessels, vessel_id)[[1L]]
  if (length(rows) == 1L) vessels$data[rows, , drop = FALSE] else NULL
}

#' Read a numeric vessel attribute from ObServe
#' @param inputs ObServe vessel identifier supplied as `value`.
#' @param context Rule context containing the ObServe vessel lookup.
#' @param parameters Vessel property and optional number of rounding digits.
#' @return The observed number, optionally rounded, or an omitted result.
#' @keywords internal
read_vessel_measurement <- function(inputs, context, parameters) {
  vessel <- find_observe_vessel(inputs$value, context$resources$observe_references)
  value <- as.numeric(vessel[[parameters$property]])
  if (!length(value) || !is.finite(value)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  if (!is.null(parameters$digits)) value <- round(value, parameters$digits)
  value
}

#' Map the ObServe vessel hull material to a ROS code
#' @param inputs ObServe vessel identifier supplied as `value`.
#' @param context Rule context containing the vessel lookup and hull material mapping.
#' @param parameters Arguments supplied by the export engine.
#' @return The ROS code, an omitted result, or an unresolved diagnostic.
#' @keywords internal
resolve_vessel_hull_material <- function(inputs, context, parameters) {
  vessel <- find_observe_vessel(inputs$value, context$resources$observe_references)
  material <- vessel$hullmaterial
  if (is.null(material) || is.na(material) || !nzchar(material))
    return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  mapped <- form.references::map_reference_values(context$resources$mapping_references,
    "refs_fishery.hull_material_types", material)
  if (identical(mapped$status, "resolved")) return(mapped$target_value)
  list(status = EXPORT_RESULT_STATUS_UNRESOLVED, message = "Could not map the ObServe vessel hull material.",
    details = list(mapping_status = mapped$status))
}

#' Read the main engine make from the ObServe catalogue
#' @param inputs ObServe vessel identifier supplied as `value`.
#' @param context Rule context containing the ObServe vessel lookup and engine make table.
#' @param parameters Arguments supplied by the export engine.
#' @return The recorded make label or an omitted result.
#' @keywords internal
read_vessel_engine_make <- function(inputs, context, parameters) {
  vessel <- find_observe_vessel(inputs$value, context$resources$observe_references)
  make <- vessel$enginemake
  if (is.null(make) || is.na(make) || !nzchar(make)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  engines <- context$resources$reference_tables$observe$code_lists$data[["common.enginemake"]]
  label <- engines$label1[engines$topiaid %in% make]
  if (length(label) != 1L || is.na(label) || !nzchar(trimws(label)))
    return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  label
}

#' Read the main engine power in whole kilowatts
#' @param inputs ObServe vessel identifier supplied as `value`.
#' @param context Rule context containing the ObServe vessel lookup.
#' @param parameters Arguments supplied by the export engine.
#' @return Power in whole kW, or an omitted result.
#' @keywords internal
read_vessel_engine_power_kw <- function(inputs, context, parameters) {
  vessel <- find_observe_vessel(inputs$value, context$resources$observe_references)
  if (is.null(vessel)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  kilowatts <- as.numeric(vessel$powerkw)
  if (!length(kilowatts) || !is.finite(kilowatts))
    kilowatts <- as.numeric(vessel$powercv) * 0.73549875
  if (!length(kilowatts) || !is.finite(kilowatts)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  round(kilowatts)
}

#' Supply the power unit when the main engine power was filled
#' @param inputs,parameters Arguments supplied by the export engine.
#' @param context Rule context containing the preceding field values.
#' @return The canonical kW code or an omitted result.
#' @keywords internal
read_vessel_engine_power_unit <- function(inputs, context, parameters) {
  power <- context$target_row[["vessel_attributes_main_engine_1_power_value"]]
  if (is.null(power) || is.na(power)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  "kW"
}

#' Resolve the ROS port code for an ObServe harbour
#' @param inputs ObServe harbour identifier supplied as `value`.
#' @param context Rule context containing harbour and ROS port references.
#' @param parameters Arguments supplied by the export engine.
#' @return A ROS port code, an omitted result, or an unresolved diagnostic.
#' @keywords internal
resolve_harbour_port <- function(inputs, context, parameters) {
  resources <- context$resources
  harbour <- find_observe_harbour(inputs$value, resources$observe_references)
  locode <- harbour$locode
  if (is.null(locode) || is.na(locode) || !nzchar(trimws(locode)))
    return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  locode <- toupper(trimws(locode))
  candidates <- character()
  if (grepl("^[A-Z]{2}[A-Z0-9]{3}$", locode)) {
    countries <- resources$ros_references[["code_lists/refs_admin.countries/code"]]$data
    country_codes <- countries$code[countries$code_iso2 %in% substr(locode, 1L, 2L)]
    candidates <- paste0(country_codes, substr(locode, 3L, 5L), recycle0 = TRUE)
  }
  ports <- resources$ros_references[["code_lists/refs_admin.ports/code"]]
  rows <- unique(unlist(form.references::reference_match_rows(ports, candidates), use.names = FALSE))
  if (length(rows) == 1L) return(ports$data$code[[rows]])

  mapping <- resources$mapping_references
  if (!is.null(mapping$alternatives[["refs_admin.ports"]])) {
    mapped <- form.references::map_reference_values(mapping, "refs_admin.ports", inputs$value)
    if (identical(mapped$status, "resolved")) return(mapped$target_value)
  }
  list(status = EXPORT_RESULT_STATUS_UNRESOLVED,
    message = "Could not resolve one ROS port for the ObServe harbour.",
    details = list(locode = locode, candidates = candidates))
}

#' Read a coordinate from the recorded ObServe harbour
#' @param inputs ObServe harbour identifier supplied as `value`.
#' @param context Rule context containing the ObServe harbour lookup.
#' @param parameters Coordinate column to copy.
#' @return The recorded numeric coordinate or an omitted result.
#' @keywords internal
read_harbour_coordinate <- function(inputs, context, parameters) {
  harbour <- find_observe_harbour(inputs$value, context$resources$observe_references)
  value <- harbour[[parameters$property]]
  if (is.null(value) || is.na(value) || !nzchar(trimws(value)))
    return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  as.numeric(value)
}

#' Find an ObServe harbour by its technical identifier
#' @param harbour_id Technical identifier recorded on the trip.
#' @param observe_references Prepared ObServe reference lookups.
#' @return One harbour record or `NULL` when the lookup cannot resolve it.
#' @keywords internal
find_observe_harbour <- function(harbour_id, observe_references) {
  harbours <- observe_references[["code_lists/common.harbour/topiaid"]]
  rows <- form.references::reference_match_rows(harbours, harbour_id)[[1L]]
  if (length(rows) == 1L) harbours$data[rows, , drop = FALSE] else NULL
}

#' Combine a recorded trip date with a reporting time
#' @param inputs ObServe trip date supplied as `value`.
#' @param context Arguments supplied by the export engine.
#' @param parameters Reporting time and timezone.
#' @return A date-time in the specified timezone or an omitted result.
#' @keywords internal
combine_trip_date_and_time <- function(inputs, context, parameters) {
  date <- inputs$value
  if (is.na(date)) return(list(status = EXPORT_RESULT_STATUS_OMITTED))
  as.POSIXct(paste(date, parameters$time), format = "%Y-%m-%d %H:%M", tz = parameters$timezone)
}
