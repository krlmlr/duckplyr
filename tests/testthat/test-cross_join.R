test_that("cross_join() matches dplyr for several column types", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(
    i = c(1L, NA, 3L),
    d = c(1.5, NA, -Inf),
    s = c("a", NA, ""),
    l = c(TRUE, NA, FALSE),
    dt = as.Date(c("2024-01-01", NA, "1969-12-31"))
  )
  y <- tibble(
    f = factor(c("u", NA, "v", "u")),
    t = as.POSIXct(c(0, NA, 1e9, 0), tz = "UTC"),
    n = c(2, NA, 2, 2)
  )

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy")
  )

  expect_s3_class(out, "duckplyr_df")
  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() keeps the order of both inputs", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = sample(1000), b = rep(c("u", "v"), 500))
  y <- tibble(c = sample(50), d = c(NA, 2:50) + 0.5)

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy")
  )

  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() keeps ties and duplicated rows", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = c(1L, 1L, 2L, 1L), b = c("u", "u", "v", "u"))
  y <- tibble(c = c(TRUE, TRUE, NA, TRUE))

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy")
  )

  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() with zero rows in x", {
  x <- tibble(a = integer(), b = character())
  y <- tibble(c = c(1.5, NA), d = as.Date(c("2024-01-01", NA)))

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy")
  )

  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() with zero rows in y", {
  x <- tibble(a = 1:3, b = c("u", NA, "w"))
  y <- tibble(c = double(), d = as.Date(character()))

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy")
  )

  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() with zero rows in both inputs", {
  x <- tibble(a = integer(), b = character())
  y <- tibble(a = logical(), d = factor(character(), levels = c("u", "v")))

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy")
  )

  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() applies the default suffix to colliding names", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:3, b = c("u", NA, "w"), c = c(1.5, 2.5, NA))
  y <- tibble(c = c(TRUE, NA), a = c("p", "q"), e = 4:5)

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy")
  )

  expect_named(out, c("a.x", "b", "c.x", "c.y", "a.y", "e"))
  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() applies a custom suffix to colliding names", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:3, b = c("u", NA, "w"))
  y <- tibble(a = c(TRUE, NA), b = c("p", "q"))

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy"),
    suffix = c("", "_y")
  )

  expect_named(out, c("a", "b", "a_y", "b_y"))
  expect_identical(
    collect(out),
    dplyr::cross_join(x, y, suffix = c("", "_y"))
  )

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy"),
    suffix = c("_x", "")
  )

  expect_identical(
    collect(out),
    dplyr::cross_join(x, y, suffix = c("_x", ""))
  )
})

test_that("cross_join() resolves a suffixed name that is already taken", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:2, a.y = c("u", "v"), a.x = c(TRUE, NA))
  y <- tibble(a = c(1.5, NA, 3.5), a.y = 4:6)

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy")
  )

  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() of a table with itself", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = c(2L, NA, 1L), b = c("u", "u", NA))
  df <- duckdb_tibble(!!!x, .prudence = "stingy")

  out <- cross_join(df, df)

  expect_identical(collect(out), dplyr::cross_join(x, x))
})

test_that("cross_join() accepts a plain data frame as y", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:3)
  y <- data.frame(b = c("u", NA))

  out <- cross_join(duckdb_tibble(!!!x, .prudence = "stingy"), y)

  expect_s3_class(out, "duckplyr_df")
  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() stays lazy on a stingy frame", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- duckdb_tibble(a = 1:3, .prudence = "stingy")
  y <- duckdb_tibble(b = c("u", NA), .prudence = "stingy")

  out <- cross_join(x, y)

  expect_s3_class(out, "prudent_duckplyr_df")
  expect_error(nrow(out), "Materialization is disabled")
  expect_identical(
    collect(out),
    tibble(a = rep(1:3, each = 2), b = rep(c("u", NA), 3))
  )
})

test_that("cross_join() falls back for names that differ only by case", {
  x <- tibble(a = 1:3, b = c("u", NA, "w"))
  y <- tibble(A = c(TRUE, NA), c = c(1.5, 2.5))

  expect_error(
    cross_join(
      duckdb_tibble(!!!x, .prudence = "stingy"),
      duckdb_tibble(!!!y, .prudence = "stingy")
    ),
    "case-insensitive"
  )

  out <- cross_join(duckdb_tibble(!!!x), duckdb_tibble(!!!y))
  expect_identical(collect(out), dplyr::cross_join(x, y))

  # The suffix can also produce such a collision
  y <- tibble(a = c(TRUE, NA), A.x = c(1.5, 2.5))

  expect_error(
    cross_join(
      duckdb_tibble(!!!x, .prudence = "stingy"),
      duckdb_tibble(!!!y, .prudence = "stingy")
    ),
    "case-insensitive"
  )

  out <- cross_join(duckdb_tibble(!!!x), duckdb_tibble(!!!y))
  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() falls back for inputs without columns", {
  x <- tibble(a = 1:3)
  y <- vctrs::new_data_frame(list(), n = 2L, class = c("tbl_df", "tbl"))

  expect_snapshot(error = TRUE, {
    cross_join(duckdb_tibble(!!!x, .prudence = "stingy"), y)
  })

  out <- cross_join(duckdb_tibble(!!!x), y)
  expect_identical(collect(out), dplyr::cross_join(x, y))

  out <- cross_join(as_duckplyr_df_impl(y), x)
  expect_identical(collect(out), dplyr::cross_join(y, x))

  out <- cross_join(as_duckplyr_df_impl(y), y)
  expect_identical(collect(out), dplyr::cross_join(y, y))
})

test_that("cross_join() falls back for columns DuckDB can't represent", {
  x <- tibble(a = 1:2)
  y <- tibble(b = list(1, "u", NULL))

  expect_error(
    cross_join(duckdb_tibble(!!!x, .prudence = "stingy"), y)
  )

  out <- cross_join(duckdb_tibble(!!!x), y)
  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() copies y with copy = TRUE", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:3)
  y <- tibble(b = c("u", NA))

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy"),
    copy = TRUE
  )

  expect_identical(collect(out), dplyr::cross_join(x, y, copy = TRUE))
})

test_that("cross_join() raises the errors of dplyr", {
  x <- tibble(a = 1:3)
  y <- tibble(a = c("u", NA))

  expect_snapshot(error = TRUE, {
    cross_join(duckdb_tibble(!!!x), y, suffix = "_z")
    cross_join(duckdb_tibble(!!!x), y, by = "a")
    cross_join(
      duckdb_tibble(!!!x),
      tibble(b = 1, b = 2, .name_repair = "minimal")
    )
    cross_join(duckdb_tibble(!!!x), 1:3)
  })
})

test_that("cross_join() with grouped y behaves as dplyr", {
  x <- tibble(a = 1:3)
  y <- dplyr::group_by(tibble(b = c("u", NA, "u"), c = 1:3), b)

  out <- cross_join(duckdb_tibble(!!!x), y)
  expect_identical(collect(out), dplyr::cross_join(x, y))
})

test_that("cross_join() returns the same rows without order preservation", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "FALSE")

  x <- tibble(a = c(3L, 1L, NA, 2L), b = c("u", "v", "w", NA))
  y <- tibble(c = c(2.5, NA, 1.5), d = c(TRUE, FALSE, NA))

  out <- cross_join(
    duckdb_tibble(!!!x, .prudence = "stingy"),
    duckdb_tibble(!!!y, .prudence = "stingy")
  )

  # The order of the rows is not defined here, only their set
  expect_identical(
    dplyr::arrange(collect(out), a, b, c, d),
    dplyr::arrange(dplyr::cross_join(x, y), a, b, c, d)
  )
})
