test_that("formatted ROS set IDs are stored in the shared identity cache", {
  cache <- new.env(parent = emptyenv())
  set_context <- list(field = "set_id", identity_cache = cache)
  rules <- get_shared_export_field_rules()

  expect_identical(rules$identity_to_cache, form.tools::export_identity_cache_write)
  expect_identical(rules$identity_from_cache, form.tools::export_identity_cache_read)
  expect_identical(rules$format_set_id(list(number = 7L, source_id = "set#1"), set_context, NULL), "0007")
  expect_identical(rules$format_set_id(list(number = 12L, source_id = "set#2"), set_context, NULL), "0012")

  expect_identical(rules$identity_from_cache(list(source_id = "set#2"), set_context, NULL), "0012")
  expect_identical(rules$identity_from_cache(list(source_id = "set#1"), set_context, NULL), "0007")
})
