test_that("stingy union_all()", {
  data <- duckdb_tibble(x = 1, .prudence = "stingy")
  out <- collect(union_all(data, tibble(x = 2)))
  expect_equal(out, tibble(x = c(1, 2)))
})

test_that("union_all() sorts by the row numbers of x and y", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  # DuckDB keeps the order of a union of two data frames in practice,
  # so that comparing results does not show if the order is restored: look at the plan
  x <- duckdb_tibble(a = c(3L, 1L, 2L), .prudence = "stingy")
  y <- duckdb_tibble(a = c(5L, 1L, 4L), .prudence = "stingy")

  out <- union_all(x, y)
  plan <- duckdb$rel_tostring(duckdb_rel_from_df(out))
  expect_match(
    plan,
    "Order \\[___row_number_x ASC, ___row_number_y ASC\\]\\s+Union"
  )
  expect_identical(collect(out), tibble(a = c(3L, 1L, 2L, 5L, 1L, 4L)))
})
