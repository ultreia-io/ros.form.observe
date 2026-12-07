# Public operations ---------------------------------------------------------

#' Finalize the ROS fields for one trip
#' @param export_result Assembled result passed by [form.tools::run_form_export()].
#' @param export_context Prepared context from [prepare_export()].
#' @return The result with finalized ROS fields and export diagnostics.
#' @details [export_ros_trip()] supplies this function to the export engine.
#'   Rules run in the order stored in the export context. The last rule builds
#'   the ROS trip ID and updates the keys that carry it throughout the form.
#' @export
finalize_ros_trip <- function(export_result, export_context) {
  for (rule in export_context$finalization_rules) {
    export_result <- rule(export_result, export_context)
  }
  export_result$ready_to_write <- all(export_result$diagnostics$status == EXPORT_RESULT_STATUS_WARNING) &&
    setequal(names(export_result$tables), names(form.model::get_form_sheets(export_context$ros_form_model)))
  export_result
}

# Internal helpers ----------------------------------------------------------

#' Get the finalization rules in execution order
#' @return A named list of result transformations.
#' @keywords internal
get_finalization_rules <- function() {
  list(
    observer_identity = finalize_observer_identity,
    vessel_identity = finalize_vessel_identity,
    skipper_details = copy_fishing_master_to_skipper,
    port_countries = fill_trip_port_countries,
    trip_identity = finalize_trip_identity
  )
}

#' Fill the IOTC observer ID from the exported observer name
#' @param export_result Export result with the first-pass O-INFO row.
#' @param export_context Context containing the ROS observer lookup.
#' @return The updated export result.
#' @keywords internal
finalize_observer_identity <- function(export_result, export_context) {
  sheet <- "O-INFO"
  id_field <- "observer_identification_iotc_id"
  name_field <- "observer_identification_full_name"
  observer_information <- export_result$tables[[sheet]]
  if (!is.data.frame(observer_information) ||
      !all(c(id_field, name_field) %in% names(observer_information)) ||
      nrow(observer_information) > 1L)
    stop("Expected a first-pass export result for one trip with O-INFO observer fields.", call. = FALSE)
  if (!nrow(observer_information)) return(export_result)

  observers <- export_context$ros_references[["registries/ros_meta.observer/full_name"]]
  if (is.null(observers))
    stop("Prepare the ROS observer registry lookup before finalizing a trip.", call. = FALSE)

  resolution <- resolve_iotc_observer_id(observer_information[[name_field]][[1L]], observers)
  record_trip_identity(export_result, sheet, id_field, "resolve_iotc_observer_id", resolution)
}

#' Fill one identity field and record its diagnostic
#' @param export_result Export result with the target row.
#' @param sheet,field,rule Target location and rule name.
#' @param resolution Resolved value or an unresolved message and evidence.
#' @return The updated export result.
#' @keywords internal
record_trip_identity <- function(export_result, sheet, field, rule, resolution) {
  export_result$tables[[sheet]][[field]] <- resolution$value
  diagnostics <- export_result$diagnostics
  previous <- which(diagnostics$sheet == sheet & diagnostics$field == field &
    diagnostics$rule == rule)
  if (length(previous)) diagnostics <- diagnostics[-previous, , drop = FALSE]
  if (!is.null(resolution$message)) {
    diagnostics <- rbind(diagnostics, data.frame(sheet = sheet, field = field, row = 1L,
      rule = rule, status = EXPORT_RESULT_STATUS_UNRESOLVED, message = resolution$message,
      source_keys = I(list(export_result$source_rows[[sheet]][[1L]])),
      details = I(list(resolution$details))))
  }
  export_result$diagnostics <- diagnostics
  export_result
}

#' Resolve the assembled observer name in the ROS registry
#' @param observer_name Name assembled in the first pass.
#' @param observers Prepared ROS observer name lookup.
#' @return A list with the IOTC observer ID or an unresolved message and evidence.
#' @keywords internal
resolve_iotc_observer_id <- function(observer_name, observers) {
  if (is.na(observer_name) || !nzchar(observer_name))
    return(list(value = NA_character_, message = "The observer name is missing for the ROS registry lookup."))
  rows <- form.model::find_matching_row_indices(observers, observer_name)[[1L]]
  if (length(rows) != 1L)
    return(list(value = NA_character_, message = "Expected one ROS observer registry match for the full name.",
      details = list(matches = length(rows))))
  identifier <- observers$data$iotc_observer_identifier[[rows]]
  if (is.na(identifier) || !nzchar(trimws(identifier)))
    return(list(value = NA_character_, message = "The matching ROS registry record has no IOTC observer ID."))
  list(value = identifier)
}

#' Resolve a missing IOTC vessel number from IMO or IRCS
#' @param export_result Export result with any first-pass vessel information.
#' @param export_context Context containing the ROS vessel lookups.
#' @return The export result with the recovered IOTC number or a diagnostic.
#' @keywords internal
finalize_vessel_identity <- function(export_result, export_context) {
  sheet <- "V-INFO"
  field <- "identification_iotc_number"
  vessel <- export_result$tables[[sheet]]
  if (is.null(vessel) || !nrow(vessel)) return(export_result)
  iotc_id <- vessel[[field]][[1L]]
  if (!is.na(iotc_id) && nzchar(trimws(iotc_id))) return(export_result)

  identifiers <- c(imo_identifier = vessel$identification_imo_number,
    ircs_identifier = vessel$identification_ircs)
  resolution <- list(value = find_iotc_vessel_id(identifiers, export_context$ros_references))
  if (is.na(resolution$value))
    resolution$message <- "Could not resolve one IOTC vessel number from IMO or IRCS."
  record_trip_identity(export_result, sheet, field, "finalize_vessel_identity", resolution)
}

#' Find the IOTC vessel number associated with IMO or IRCS
#' @param identifiers Available values named by their ROS lookup columns.
#' @param ros_references Prepared ROS reference lookups.
#' @return The IOTC number if the matches agree, or `NA_character_`.
#' @keywords internal
find_iotc_vessel_id <- function(identifiers, ros_references) {
  identifiers <- identifiers[!is.na(identifiers) & nzchar(trimws(identifiers))]
  candidates <- lapply(names(identifiers), function(column) {
    vessels <- ros_references[[paste0("registries/ros_meta.vessel/", column)]]
    rows <- form.model::find_matching_row_indices(vessels, identifiers[[column]])[[1L]]
    vessels$data$iotc_vessel_identifier[rows]
  })
  candidates <- candidates[lengths(candidates) > 0L]
  if (!length(candidates)) return(NA_character_)
  agreed <- Reduce(intersect, candidates)
  if (length(agreed) != 1L || is.na(agreed) || !nzchar(trimws(agreed))) return(NA_character_)
  agreed[[1L]]
}

#' Copy the fishing master details to the skipper fields
#' @param export_result Export result with any first-pass V-INFO rows.
#' @param export_context Prepared export context.
#' @return The export result with the skipper name and nationality filled in.
#' @keywords internal
copy_fishing_master_to_skipper <- function(export_result, export_context) {
  vessel <- export_result$tables[["V-INFO"]]
  if (is.null(vessel)) return(export_result)
  vessel$personnel_skipper_captain_full_name <- vessel$personnel_fishing_master_full_name
  vessel$personnel_skipper_captain_nationality <- vessel$personnel_fishing_master_nationality
  export_result$tables[["V-INFO"]] <- vessel
  export_result
}

#' Fill departure and return countries from the resolved ROS ports
#' @param export_result Export result with any first-pass V-TRIP row.
#' @param export_context Context containing the ROS port lookup.
#' @return The export result with the port countries filled when available.
#' @keywords internal
fill_trip_port_countries <- function(export_result, export_context) {
  trip <- export_result$tables[["V-TRIP"]]
  if (is.null(trip) || !nrow(trip)) return(export_result)
  ports <- export_context$ros_references[["code_lists/refs_admin.ports/code"]]
  country_fields <- grep("_port_country$", names(trip), value = TRUE)
  for (country_field in country_fields) {
    port_field <- sub("_country$", "_port", country_field)
    if (!port_field %in% names(trip)) next

    rows <- form.model::find_matching_row_indices(ports, trip[[port_field]])[[1L]]
    trip[[country_field]] <- if (length(rows) == 1L) ports$data$country_code[[rows]] else NA_character_
  }
  export_result$tables[["V-TRIP"]] <- trip
  export_result
}

#' Build the final ROS trip ID from the exported trip fields
#' @param export_result Export result after the other finalization rules.
#' @param export_context Context containing the target ROS form model.
#' @return The result with the trip keys updated or an unresolved diagnostic.
#' @keywords internal
finalize_trip_identity <- function(export_result, export_context) {
  trip_sheet <- "O-INFO"
  trip_field <- "observed_trip_id"
  observer <- export_result$tables[[trip_sheet]]
  if (is.null(observer) || !nrow(observer)) return(export_result)

  provisional_id <- observer[[trip_field]][1L]
  vessel <- export_result$tables[["V-INFO"]]
  departure <- export_result$tables[["V-TRIP"]]$vessel_departure_date_time
  components <- list(
    departure_date = if (length(departure)) format(departure[1L], "%Y-%m-%d", tz = "UTC"),
    observer_iotc_id = observer$observer_identification_iotc_id[1L],
    vessel_iotc_id = vessel$identification_iotc_number[1L]
  )
  required <- c(list(provisional_trip_id = provisional_id), components)
  missing <- names(required)[vapply(required, function(value) {
    !length(value) || is.na(value) || !nzchar(trimws(value))
  }, logical(1))]
  if (length(missing)) {
    return(record_trip_identity(export_result, trip_sheet, trip_field, "trip_identity",
      list(value = provisional_id, message = "The ROS trip ID is missing required values.",
        details = list(missing = missing))))
  }

  model <- export_context$ros_form_model
  gear_group <- toupper(form.model::form_definition(model)$form$id)
  trip_id <- paste(c(unlist(components, use.names = FALSE), gear_group), collapse = "/")
  trip_keys <- find_ros_trip_keys(form.model::get_form_sheets(model), trip_sheet, trip_field)
  for (sheet in intersect(names(trip_keys), names(export_result$tables))) {
    field <- trip_keys[[sheet]]
    rows <- which(export_result$tables[[sheet]][[field]] == provisional_id)
    if (length(rows)) export_result$tables[[sheet]][[field]][rows] <- trip_id
  }
  record_trip_identity(export_result, trip_sheet, trip_field, "trip_identity", list(value = trip_id))
}

#' Find the form fields that carry the trip key
#' @param sheets ROS form sheets in declaration order.
#' @param trip_sheet,trip_field Location of the trip's primary key.
#' @return The key field name for each sheet that carries the trip ID.
#' @keywords internal
find_ros_trip_keys <- function(sheets, trip_sheet, trip_field) {
  trip_keys <- stats::setNames(trip_field, trip_sheet)
  for (sheet in names(sheets)) {
    parent_key <- sheets[[sheet]]$parent_key
    parent <- parent_key$sheet
    if (is.null(parent) || !parent %in% names(trip_keys)) next

    parent_fields <- unlist(sheets[[parent]]$primary_key, use.names = FALSE)
    position <- match(trip_keys[[parent]], parent_fields)
    if (!is.na(position))
      trip_keys[sheet] <- unlist(parent_key$fields, use.names = FALSE)[[position]]
  }
  trip_keys
}
