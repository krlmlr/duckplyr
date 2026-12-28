test_that(".sql$ prefix is recognized like dd$", {
  expect_identical(
    rel_find_call(quote(.sql$ROW), baseenv()),
    rel_find_call(quote(dd$ROW), baseenv())
  )

  out <- duckdb_tibble(a = "duckdb", .prudence = "stingy") |>
    mutate(b = .sql$ascii(a))
  expect_identical(collect(out), tibble::tibble(a = "duckdb", b = 100L))
})

test_that(".sql$ prefix has no dplyr fallback", {
  # Neither duckplyr nor dplyr define `.sql`
  expect_error(
    duckdb_tibble(a = "duckdb", .prudence = "stingy") |>
      mutate(b = .sql$no_such_duckdb_function(a))
  )
})
