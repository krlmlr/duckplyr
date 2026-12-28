test_that("`/` matches R for special values", {
  values <- c(NA, NaN, 0, -0, 1, -1, 2.5, Inf, -Inf)
  grid <- vctrs::vec_expand_grid(a = values, b = values)

  out <-
    duckdb_tibble(!!!grid, .prudence = "stingy") |>
    mutate(r = a / b) |>
    collect()

  expected <- grid$a / grid$b
  expect_identical(out$r, expected)
  expect_identical(is.nan(out$r), is.nan(expected))
  # Sign of a zero result, identical(0, -0) is TRUE
  expect_identical(1 / out$r, 1 / expected)
  # Sign of zero in the denominator
  expect_identical(out$r[which(grid$a == 1 & grid$b == 0)], c(Inf, -Inf))
})

test_that("`/` matches R for integers and mixed types", {
  ints <- c(NA, 0L, 1L, -1L, 7L, .Machine$integer.max)
  dbls <- c(NA, NaN, 0, -0, 2.5, -Inf)

  grid <- vctrs::vec_expand_grid(a = ints, b = ints)
  out <-
    duckdb_tibble(!!!grid, .prudence = "stingy") |>
    mutate(r = a / b) |>
    collect()

  expected <- grid$a / grid$b
  expect_identical(out$r, expected)
  expect_identical(is.nan(out$r), is.nan(expected))
  expect_identical(1 / out$r, 1 / expected)

  grid <- vctrs::vec_expand_grid(i = ints, d = dbls)
  out <-
    duckdb_tibble(!!!grid, .prudence = "stingy") |>
    mutate(r1 = i / d, r2 = d / i) |>
    collect()

  expect_identical(out$r1, grid$i / grid$d)
  expect_identical(is.nan(out$r1), is.nan(grid$i / grid$d))
  expect_identical(1 / out$r1, 1 / (grid$i / grid$d))
  expect_identical(out$r2, grid$d / grid$i)
  expect_identical(is.nan(out$r2), is.nan(grid$d / grid$i))
  expect_identical(1 / out$r2, 1 / (grid$d / grid$i))
})
