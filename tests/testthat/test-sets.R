test_that("stingy union_all()", {
  data <- duckdb_tibble(x = 1, .prudence = "stingy")
  out <- collect(union_all(data, tibble(x = 2)))
  expect_equal(out, tibble(x = c(1, 2)))
})

test_that("set operations do not materialize logical columns", {
  x <- duckdb_tibble(
    a = c(1, 2, 3),
    l = c(TRUE, FALSE, NA),
    .prudence = "stingy"
  )
  y <- duckdb_tibble(a = c(3, 4), l = c(NA, TRUE), .prudence = "stingy")
  x_df <- tibble(a = c(1, 2, 3), l = c(TRUE, FALSE, NA))
  y_df <- tibble(a = c(3, 4), l = c(NA, TRUE))

  expect_equal(
    collect(union_all(x, y)),
    dplyr::union_all(x_df, y_df)
  )
  expect_equal(
    arrange(collect(union(x, y)), a),
    arrange(dplyr::union(x_df, y_df), a)
  )
  expect_equal(
    arrange(collect(intersect(x, y)), a),
    arrange(dplyr::intersect(x_df, y_df), a)
  )
  expect_equal(
    arrange(collect(setdiff(x, y)), a),
    arrange(dplyr::setdiff(x_df, y_df), a)
  )
  expect_equal(
    arrange(collect(symdiff(x, y)), a),
    arrange(dplyr::symdiff(x_df, y_df), a)
  )
})

test_that("set operations do not materialize classed columns", {
  time <- as.POSIXct("2020-01-01", tz = "UTC")
  x_df <- tibble(
    time = time + 0:1,
    date = as.Date("2020-01-01") + 0:1,
    diff = as.difftime(1:2, units = "secs"),
    fct = factor(c("a", "b"))
  )
  y_df <- tibble(
    time = time + 2,
    date = as.Date("2020-01-03"),
    diff = as.difftime(3, units = "secs"),
    fct = factor("a", levels = c("a", "b"))
  )
  x <- as_duckdb_tibble(x_df, prudence = "stingy")
  y <- as_duckdb_tibble(y_df, prudence = "stingy")

  expect_equal(
    collect(union_all(x, y)),
    dplyr::union_all(x_df, y_df)
  )
})

test_that("set operations keep treating all-NA logical columns as compatible", {
  x <- duckdb_tibble(a = NA)
  y <- duckdb_tibble(a = "x")

  expect_equal(
    collect(union_all(x, y)),
    dplyr::union_all(tibble(a = NA), tibble(a = "x"))
  )
  expect_equal(
    collect(union_all(y, x)),
    dplyr::union_all(tibble(a = "x"), tibble(a = NA))
  )
})

test_that("set operations still reject incompatible types", {
  expect_snapshot(error = TRUE, {
    union_all(duckdb_tibble(a = TRUE), duckdb_tibble(a = "x"))
    union_all(duckdb_tibble(a = 1), duckdb_tibble(a = "x"))
    intersect(
      duckdb_tibble(a = 1, .prudence = "stingy"),
      duckdb_tibble(a = "x", .prudence = "stingy")
    )
  })
})

test_that("set operations work with ts columns", {
  x_df <- tibble(a = 1:3, k = stats::ts(1:3))
  y_df <- tibble(a = 2:4, k = stats::ts(2:4))
  # A ts column cannot be converted to a relation
  x <- x_df
  class(x) <- c("duckplyr_df", class(x))
  y <- y_df
  class(y) <- c("duckplyr_df", class(y))

  expect_equal(
    collect(union_all(x, y)),
    dplyr::union_all(x_df, y_df)
  )
  expect_equal(
    arrange(collect(union(x, y)), a),
    arrange(dplyr::union(x_df, y_df), a)
  )
  expect_equal(
    arrange(collect(intersect(x, y)), a),
    arrange(dplyr::intersect(x_df, y_df), a)
  )
  expect_equal(
    arrange(collect(setdiff(x, y)), a),
    arrange(dplyr::setdiff(x_df, y_df), a)
  )
})

test_that("set operations explain unreadable all-NA logical columns", {
  expect_snapshot(error = TRUE, {
    union_all(
      duckdb_tibble(a = NA, .prudence = "stingy"),
      duckdb_tibble(a = "x", .prudence = "stingy")
    )
  })
})

test_that("set operations explain all-NA logical columns over the thrifty limit", {
  x <- duckdb_tibble(i = 1:10, .prudence = c(rows = 5)) %>%
    mutate(a = NA) %>%
    select(a)

  expect_snapshot(error = TRUE, {
    union_all(x, duckdb_tibble(a = "x"))
    union_all(duckdb_tibble(a = "x"), x)
  })
})
