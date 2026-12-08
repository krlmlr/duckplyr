test_that("joins do not materialize POSIXct keys", {
  time <- as.POSIXct("2020-01-01", tz = "UTC")
  x_df <- tibble(id = 1:2, time = time + 0:1)
  y_df <- tibble(id = 1:3, time = time + c(0, 5, 2), value = c("a", "b", "c"))
  x <- as_duckdb_tibble(x_df, prudence = "stingy")
  y <- as_duckdb_tibble(y_df, prudence = "stingy")

  expect_equal(
    collect(left_join(x, y, by = c("id", "time"))),
    dplyr::left_join(x_df, y_df, by = c("id", "time"))
  )
  expect_equal(
    collect(inner_join(x, y, by = c("id", "time"))),
    dplyr::inner_join(x_df, y_df, by = c("id", "time"))
  )
  expect_equal(
    collect(semi_join(x, y, by = c("id", "time"))),
    dplyr::semi_join(x_df, y_df, by = c("id", "time"))
  )
  expect_equal(
    collect(anti_join(x, y, by = c("id", "time"))),
    dplyr::anti_join(x_df, y_df, by = c("id", "time"))
  )
})

test_that("joins do not materialize logical keys", {
  x_df <- tibble(id = 1:2, flag = c(TRUE, FALSE))
  y_df <- tibble(id = 1:2, flag = c(TRUE, TRUE), value = c("a", "b"))
  x <- as_duckdb_tibble(x_df, prudence = "stingy")
  y <- as_duckdb_tibble(y_df, prudence = "stingy")

  expect_equal(
    collect(left_join(x, y, by = c("id", "flag"))),
    dplyr::left_join(x_df, y_df, by = c("id", "flag"))
  )
  expect_equal(
    collect(anti_join(x, y, by = c("id", "flag"))),
    dplyr::anti_join(x_df, y_df, by = c("id", "flag"))
  )
})

test_that("joins do not materialize difftime keys", {
  x_df <- tibble(id = 1:2, diff = as.difftime(1:2, units = "secs"))
  y_df <- tibble(
    id = 1:2,
    diff = as.difftime(c(1, 3), units = "secs"),
    value = c("a", "b")
  )
  x <- as_duckdb_tibble(x_df, prudence = "stingy")
  y <- as_duckdb_tibble(y_df, prudence = "stingy")

  expect_equal(
    collect(left_join(x, y, by = c("id", "diff"))),
    dplyr::left_join(x_df, y_df, by = c("id", "diff"))
  )
  expect_equal(
    collect(semi_join(x, y, by = c("id", "diff"))),
    dplyr::semi_join(x_df, y_df, by = c("id", "diff"))
  )
})

test_that("joins do not materialize factor and Date keys", {
  x_df <- tibble(fct = factor(c("a", "b")), date = as.Date("2020-01-01") + 0:1)
  y_df <- tibble(
    fct = factor(c("a", "b")),
    date = as.Date("2020-01-01") + c(0, 5),
    value = c("a", "b")
  )
  x <- as_duckdb_tibble(x_df, prudence = "stingy")
  y <- as_duckdb_tibble(y_df, prudence = "stingy")

  expect_equal(
    collect(left_join(x, y, by = c("fct", "date"))),
    dplyr::left_join(x_df, y_df, by = c("fct", "date"))
  )
})

test_that("joins keep treating all-NA logical keys as compatible", {
  x <- duckdb_tibble(a = NA)
  y <- duckdb_tibble(a = "x")

  expect_equal(
    collect(left_join(x, y, by = "a")),
    dplyr::left_join(tibble(a = NA), tibble(a = "x"), by = "a")
  )
  expect_equal(
    collect(left_join(y, x, by = "a")),
    dplyr::left_join(tibble(a = "x"), tibble(a = NA), by = "a")
  )
})

test_that("joins still reject incompatible key types", {
  expect_snapshot(error = TRUE, {
    left_join(duckdb_tibble(a = 1), duckdb_tibble(a = "x"), by = "a")
    left_join(duckdb_tibble(a = TRUE), duckdb_tibble(a = "x"), by = "a")
    semi_join(duckdb_tibble(a = 1), duckdb_tibble(a = "x"), by = "a")
  })
})

test_that("vec_ptype_lazy() does not touch the data", {
  time <- as.POSIXct("2020-01-01", tz = "UTC")
  df <- duckdb_tibble(
    lgl = TRUE,
    int = 1L,
    dbl = 1,
    chr = "a",
    time = time,
    date = as.Date("2020-01-01"),
    diff = as.difftime(1, units = "secs"),
    fct = factor("a"),
    .prudence = "stingy"
  )

  expect_equal(
    lapply(as.list(df), vec_ptype_lazy),
    list(
      lgl = logical(),
      int = integer(),
      dbl = double(),
      chr = character(),
      time = time[0],
      date = as.Date("2020-01-01")[0],
      diff = as.difftime(1, units = "secs")[0],
      fct = factor("a")[0]
    )
  )
})

test_that("joins explain unreadable all-NA logical keys", {
  expect_snapshot(error = TRUE, {
    left_join(
      duckdb_tibble(a = NA, .prudence = "stingy"),
      duckdb_tibble(a = "x", .prudence = "stingy"),
      by = "a"
    )
  })
})

test_that("joins name the side and column of unreadable logical keys", {
  expect_snapshot(error = TRUE, {
    left_join(
      duckdb_tibble(k = "x", .prudence = "stingy"),
      duckdb_tibble(z = NA, .prudence = "stingy"),
      by = c("k" = "z")
    )
  })
})
