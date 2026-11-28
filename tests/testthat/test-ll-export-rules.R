test_that("floatline slots rank distinct lengths and report omissions once", {
  compositions <- data.frame(
    length = c(45, 18, 9, 18, 27),
    proportion = c(23L, 12L, 30L, 12L, 23L)
  )
  field_rule <- get_ll_export_field_rules()$floatline_length
  slots <- lapply(seq_len(3L), function(slot) {
    field_rule(list(compositions = compositions), NULL, list(slot = slot))
  })
  expect_identical(slots[[1L]]$value, 9)
  expect_identical(slots[[1L]]$status, "warning")
  expect_identical(slots[[1L]]$details$omitted_lengths_m, 45)
  expect_identical(slots[[1L]]$details$omitted_proportions, 23L)
  expect_identical(slots[2:3], list(18, 27))

  inputs <- list(compositions = compositions[1L, , drop = FALSE])
  expect_identical(field_rule(inputs, NULL, list(slot = 1L)), 45)
  expect_identical(field_rule(inputs, NULL, list(slot = 2L)), NA_real_)
  inputs$compositions <- compositions[FALSE, , drop = FALSE]
  expect_null(field_rule(inputs, NULL, list(slot = 1L)))
})

test_that("branchline bounds use positive finite lengths", {
  field_rule <- get_ll_export_field_rules()$branchline_extreme
  inputs <- list(lengths = c(20, NA_real_, 0, -1, Inf, 4))
  expect_identical(field_rule(inputs, NULL, list(bound = "minimum")), 4)
  expect_identical(field_rule(inputs, NULL, list(bound = "maximum")), 20)

  inputs$lengths <- c(NA_real_, 0, -1, Inf)
  expect_null(field_rule(inputs, NULL, list(bound = "minimum")))
  expect_null(field_rule(inputs, NULL, list(bound = "maximum")))
})

test_that("light rows require positive lights and basket counts", {
  sets <- data.frame(lightsticksPerBasketCount = c(2L, 0L, NA_integer_, 2L, 2L),
    totalBasketsCount = c(12L, 12L, 12L, 0L, NA_integer_))
  row_rule <- get_ll_export_row_rules()$light_rows
  expect_identical(row_rule(list(records = sets), NULL, NULL), list(1L))

  field_rule <- get_ll_export_field_rules()$light_total
  expect_identical(field_rule(list(lights_per_basket = 2L, baskets = 12L), NULL, NULL), 24L)
})

test_that("sinker weight uses flagged components and reports partial weights", {
  rule <- get_ll_export_field_rules()$average_sinker_weight_g
  inputs <- list(components = data.frame(
    weightedSnap = TRUE, weightedSwivel = TRUE, snapWeight = 0.02, swivelWeight = 0.03))
  expect_equal(rule(inputs, NULL, NULL), 50)

  inputs$components$swivelWeight <- NA_real_
  unresolved <- rule(inputs, NULL, NULL)
  expect_identical(unresolved$status, "unresolved")
  expect_identical(unresolved$details$missing_fields, "swivelWeight")

  inputs$components$weightedSnap <- FALSE
  inputs$components$weightedSwivel <- NA
  expect_identical(rule(inputs, NULL, NULL), 0)
})

test_that("a set links to its sole branchline configuration", {
  rule <- get_ll_export_field_rules()$branchline_details_configuration_number
  expect_identical(rule(list(configurations = "first"), NULL, NULL), "first")
  expect_null(rule(list(configurations = character()), NULL, NULL))

  configurations <- c("first", "second")
  ambiguous <- rule(list(configurations = configurations), NULL, NULL)
  expect_identical(ambiguous$status, "warning")
  expect_identical(ambiguous$value, NA_character_)
  expect_identical(ambiguous$details$configuration_ids, configurations)
})

test_that("the branchline count uses the resolved configuration ID", {
  rule <- get_ll_export_field_rules()$branchline_details_num_branchlines_set
  context <- list(target_row = list(branchline_details_configuration_number = "configuration"))
  expect_identical(rule(list(hooks = 1200L), context, NULL), 1200L)
  expect_identical(rule(list(hooks = NA_integer_), context, NULL), NA_integer_)

  context$target_row$branchline_details_configuration_number <- NA_character_
  expect_null(rule(list(hooks = 1200L), context, NULL))
})

test_that("other mitigation slots map recorded codes and leave unused slots blank", {
  codes <- sprintf("%02d", seq_len(15L))
  mitigation_types <- data.frame(topiaid = paste0("id-", codes), code = codes)
  context <- list(resources = list(observe_references = list(
    "code_lists/ll_common.mitigationtype/topiaid" = list(data = mitigation_types))))
  rule <- get_ll_export_field_rules()$mitigation_slots
  slots <- lapply(seq_len(4L), function(slot) {
    rule(list(measures = rev(mitigation_types$topiaid)), context, list(slot = slot))
  })
  expect_identical(slots, list("AA", "OT", NA_character_, NA_character_))
  expect_null(rule(list(measures = character()), NULL, list(slot = 1L)))
  expect_identical(rule(list(measures = c("id-08", "id-10", "id-11", "id-13", "id-14")),
    context, list(slot = 1L)), NA_character_)

  result <- rule(list(measures = c("id-04", "unknown-id")), context, list(slot = 1L))
  expect_identical(result$status, "warning")
  expect_identical(result$value, "AA")
  expect_identical(result$details$mitigation_ids, "unknown-id")
})

test_that("hook rows use actual sizes and group only within a set", {
  references <- list(observe_references = list(
    "code_lists/ll_common.hooktype/topiaid" = list(data = data.frame(
      topiaid = c("circle", "round-circle", "j-hook"), code = c("01", "05", "11"))),
    "code_lists/ll_common.hooksize/topiaid" = list(data = data.frame(
      topiaid = c("recorded", "unknown", "unsupported"), code = c("16/0", "Unknown", "17/0")))),
    ros_references = list("code_lists/refs_fishery.hook_and_terminal_devices/code" =
      list(data = data.frame(code = c("C14", "C16", "J09")))))
  context <- list(resources = references)
  hooks <- data.frame(
    fishingSet = c("set-1", "set-1", "set-1", "set-2", "set-2", "set-3"),
    topiaId = paste0("hook-", seq_len(6L)),
    hookType = c("circle", "round-circle", "circle", "circle", "j-hook", "circle"),
    hookSize = c("recorded", "recorded", "unknown", "recorded", NA, "unsupported"),
    proportion = c(30L, 40L, 30L, 90L, 10L, 100L)
  )
  group_hooks <- get_ll_export_row_rules()$hook_composition_rows
  selection <- group_hooks(list(records = hooks), context, NULL)
  expect_identical(unname(selection$groups), list(c(1L, 2L), 4L))
  expect_identical(selection$status, "warning")
  expect_identical(selection$details$compositions$reason,
    c("missing_size", "missing_size", "unsupported_type_size"))

  field_rules <- get_ll_export_field_rules()
  inputs <- list(hooks = hooks[selection$groups[[1L]], ])
  expect_identical(field_rules$hooks_and_terminal_devices_type(inputs, context, NULL), "C16")
  expect_identical(field_rules$hooks_and_terminal_devices_percentage(inputs, context, NULL), 70L)

  empty_selection <- group_hooks(list(records = hooks[3L, ]), context, NULL)
  expect_length(empty_selection$groups, 0L)
  expect_identical(empty_selection$status, "warning")
})

test_that("catch fate codes are checked against the resolved fate type", {
  observe_fates <- form.references::reference_index(data.frame(
    topiaid = c("escaped", "retained", "discarded"), code = c("ESC", "RET", "DIS")),
    "topiaid", ignore_case = FALSE)
  ros_fates <- form.references::reference_index(data.frame(
    type_of_fate_code = c("DI", "DI", "RE"), code = c("ES", "UN", "UN")), "code")
  context <- list(resources = list(
    observe_references = list("code_lists/ll_common.catchfate/topiaid" = observe_fates),
    ros_references = list("code_lists/refs_biology.fates/code" = ros_fates)))
  rule <- get_ll_export_field_rules()$fate_code

  context$target_row <- list(fate_type = "DI")
  expect_identical(rule(list(fate = "escaped"), context, NULL), "ES")
  expect_identical(rule(list(fate = "discarded"), context, NULL), "UN")

  context$target_row$fate_type <- "RE"
  expect_identical(rule(list(fate = "retained"), context, NULL), "UN")
  result <- rule(list(fate = "escaped"), context, NULL)
  expect_identical(result$status, "unresolved")
  expect_identical(result$details, list(observe_fate = "ESC", fate_type = "RE", fate_code = "ES"))
})

test_that("catch IDs start at one for each set and survive input reordering", {
  catches <- data.frame(
    fishingSet = c("set-1", "set-2", "set-1"),
    topiaId = c("catch-b", "catch-c", "catch-a")
  )
  assign_ids <- function(records) {
    context <- list(field = "catch_id", identity_cache = new.env(parent = emptyenv()))
    cache_catch_ids(records, context, NULL)
    vapply(catches$topiaId, function(id) {
      form.tools::export_identity_cache_read(list(source_id = id), context, NULL)
    }, character(1), USE.NAMES = FALSE)
  }
  expected <- c("0002", "0001", "0001")
  expect_identical(assign_ids(catches), expected)
  expect_identical(assign_ids(catches[c(3L, 1L, 2L), ]), expected)
})

test_that("specimens require an individual catch, a recorded length and an exported parent", {
  catches <- data.frame(topiaId = c("measured", "unmeasured", "grouped", "skipped"),
    acquisitionMode = c(0L, 0L, 1L, 0L), count = 1L)
  measurements <- data.frame(catch = c("measured", "measured", "unmeasured", "grouped", "skipped"),
    size = c(30, 45, NA, 50, 55))
  context <- list(field = "catch_id", identity_cache = new.env(parent = emptyenv()))
  for (catch_id in catches$topiaId[1:3]) {
    form.tools::export_identity_cache_write(list(source_id = catch_id, value = "0001"), context, NULL)
  }
  rule <- get_ll_export_row_rules()$specimen_rows

  expect_identical(rule(list(records = catches, measurements = measurements), context, NULL), list(1L))
})

test_that("multiple specimen weights produce one finding and leave all weight fields blank", {
  weights <- data.frame(topiaId = c("weight-1", "weight-2"), weight = c(20, 30))
  rule <- get_ll_export_field_rules()$weight_component

  processing <- rule(list(measures = weights), NULL, list(component = "weight_processing_type"))
  expect_identical(processing$status, EXPORT_RESULT_STATUS_WARNING)
  expect_identical(processing$value, NA_character_)
  expect_identical(processing$details$measurements, weights)
  expect_null(rule(list(measures = weights), NULL, list(component = "weight_value_kg")))
  expect_null(rule(list(measures = weights), NULL, list(component = "weight_estimation_method")))
})

test_that("an unknown ObServe weight reference produces a finding and keeps the weight", {
  weights <- data.frame(topiaId = "weight-1", weight = 20.5, weightMeasureType = "missing-type")
  types <- form.references::reference_index(data.frame(topiaid = "known-type"), "topiaid")
  context <- list(resources = list(observe_references = list("code_lists/common.weightmeasuretype/topiaid" = types)))
  rule <- get_ll_export_field_rules()$weight_component

  processing <- rule(list(measures = weights), context, list(component = "weight_processing_type"))
  expect_identical(processing$status, EXPORT_RESULT_STATUS_WARNING)
  expect_identical(processing$value, NA_character_)
  expect_identical(processing$details$source_value, "missing-type")
  expect_identical(rule(list(measures = weights), context, list(component = "weight_value_kg")), 20.5)
})
