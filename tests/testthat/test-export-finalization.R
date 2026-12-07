test_that("the trip ID follows the ROS parent keys and retains the ObServe source ID", {
  model <- ros.form.model::load_ros_form_model(ros.form.model::ROS_GEAR_LL, "4.2.0")
  provisional_id <- "trip#1"
  source_rows <- list("O-INFO" = list(list(keys = provisional_id)))
  export_result <- list(
    tables = list(
      "O-INFO" = data.frame(observed_trip_id = provisional_id, observer_identification_iotc_id = "IOTCOBS1"),
      "V-INFO" = data.frame(observed_trip_id = provisional_id, identification_iotc_number = "IOTC12345"),
      "V-TRIP" = data.frame(observed_trip_id = provisional_id,
        vessel_departure_date_time = as.POSIXct("2026-01-24 00:30:00", tz = "Asia/Dubai")),
      "E-SET" = data.frame(observed_trip_id = provisional_id, set_id = "1"),
      "E-SET-CATCHES" = data.frame(observed_trip_id = provisional_id, set_id = "1", catch_id = "2"),
      "E-SET-CATCH-SPECIMENS" = data.frame(observed_trip_id = c(provisional_id, provisional_id, "other-trip"),
        set_id = "1", catch_id = "2", specimen_id = c("3", "4", "5")),
      "E-SET-TAG-DETAILS" = data.frame(observed_trip_id = provisional_id, set_id = "1", catch_id = "2",
        specimen_id = "3", tag_id = provisional_id),
      "META" = data.frame(observed_trip_id = provisional_id)
    ),
    diagnostics = data.frame(sheet = character(), field = character(), row = integer(),
      rule = character(), status = character(), message = character(),
      source_keys = I(list()), details = I(list())),
    source_rows = source_rows
  )

  export_context <- list(ros_form_model = model)
  result <- finalize_trip_identity(export_result, export_context)
  expected_id <- "2026-01-23/IOTCOBS1/IOTC12345/LL"
  expect_identical(result$tables[["O-INFO"]]$observed_trip_id, expected_id)
  expect_identical(result$tables[["E-SET-CATCH-SPECIMENS"]]$observed_trip_id,
    c(expected_id, expected_id, "other-trip"))
  expect_identical(result$tables[["E-SET-TAG-DETAILS"]]$observed_trip_id, expected_id)
  expect_identical(result$tables[["E-SET-TAG-DETAILS"]]$tag_id, provisional_id)
  expect_identical(result$tables$META$observed_trip_id, provisional_id)
  expect_identical(result$source_rows, source_rows)

  export_result$tables[["V-INFO"]]$identification_iotc_number <- NA_character_
  unresolved <- finalize_trip_identity(export_result, export_context)
  expect_identical(unresolved$tables, export_result$tables)
  expect_identical(unresolved$diagnostics$status, "unresolved")
  expect_identical(unresolved$diagnostics$details[[1L]]$missing, "vessel_iotc_id")
})

test_that("trip key propagation follows key positions when field names differ", {
  sheets <- list(
    "O-INFO" = list(primary_key = "observed_trip_id"),
    Set = list(primary_key = c("set_id", "trip"), parent_key = list(sheet = "O-INFO", fields = "trip")),
    Catch = list(parent_key = list(sheet = "Set", fields = c("parent_set", "parent_trip"))),
    Unrelated = list(primary_key = "observed_trip_id")
  )
  expect_identical(find_ros_trip_keys(sheets, "O-INFO", "observed_trip_id"),
    c("O-INFO" = "observed_trip_id", Set = "trip", Catch = "parent_trip"))
})

test_that("the shared port country rule supports the longline and purse-seine fields", {
  ports <- data.frame(code = "REUREU", country_code = "REU")
  export_context <- list(ros_references = list(
    "code_lists/refs_admin.ports/code" = form.model::build_lookup_index(ports, column = "code")))
  fill_port_countries <- get_finalization_rules()$port_countries
  port_type <- c(ll = "port", ps = "in_port")

  for (gear in names(port_type)) {
    model <- ros.form.model::load_ros_form_model(gear, "4.2.0")
    fields <- names(form.model::get_form_sheets(model)[["V-TRIP"]]$fields)
    prefix <- paste0("vessel_", c("departure", "return"), "_", port_type[[gear]])
    port_fields <- paste0(prefix, "_port")
    country_fields <- paste0(prefix, "_country")
    expect_true(all(c(port_fields, country_fields) %in% fields))

    trip <- data.frame(departure_port = "REUREU", return_port = NA_character_,
      departure_country = NA_character_, return_country = NA_character_)
    names(trip) <- c(port_fields, country_fields)
    result <- fill_port_countries(list(tables = list("V-TRIP" = trip)), export_context)
    expect_identical(result$tables[["V-TRIP"]][[country_fields[[1L]]]], "REU")
    expect_identical(result$tables[["V-TRIP"]][[country_fields[[2L]]]], NA_character_)
  }
})
