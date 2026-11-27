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
