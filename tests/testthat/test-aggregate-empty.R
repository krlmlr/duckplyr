# Expected values are what dplyr returns for a tibble with the same data.
# sum() of integer and logical input returns a double in duckplyr,
# these results are compared with expect_equal().

test_that("sum(na.rm = TRUE) of missing values only is 0 (tidyverse/duckplyr#627)", {
  out <-
    duckdb_tibble(x = NA_real_, .prudence = "stingy") |>
    mutate(y = sum(x, na.rm = TRUE)) |>
    collect()

  expect_identical(out, tibble(x = NA_real_, y = 0))
})

test_that("sum() in summarise() matches dplyr for doubles", {
  df <- duckdb_tibble(
    g = c(1, 1, 2, 2, 3),
    d = c(NA, 2, 3, 4, 5),
    n = NA_real_,
    .prudence = "stingy"
  )

  out <-
    df |>
    summarise(
      d_rm = sum(d, na.rm = TRUE),
      d_na = sum(d),
      n_rm = sum(n, na.rm = TRUE),
      n_na = sum(n)
    ) |>
    collect()

  expect_identical(
    out,
    tibble(d_rm = 14, d_na = NA_real_, n_rm = 0, n_na = NA_real_)
  )

  out <-
    df |>
    summarise(
      d_rm = sum(d, na.rm = TRUE),
      d_na = sum(d),
      n_rm = sum(n, na.rm = TRUE),
      n_na = sum(n),
      .by = g
    ) |>
    arrange(g) |>
    collect()

  expect_identical(
    out,
    tibble(
      g = c(1, 2, 3),
      d_rm = c(2, 7, 5),
      d_na = c(NA, 7, 5),
      n_rm = c(0, 0, 0),
      n_na = NA_real_
    )
  )
})

test_that("sum() in summarise() matches dplyr for integers and logicals", {
  df <- duckdb_tibble(
    g = c(1, 1, 2, 2, 3),
    i = c(1:4, NA),
    l = c(TRUE, FALSE, NA, TRUE, TRUE),
    ni = NA_integer_,
    nl = NA,
    .prudence = "stingy"
  )

  out <-
    df |>
    summarise(
      i_rm = sum(i, na.rm = TRUE),
      i_na = sum(i),
      l_rm = sum(l, na.rm = TRUE),
      l_na = sum(l),
      ni_rm = sum(ni, na.rm = TRUE),
      ni_na = sum(ni),
      nl_rm = sum(nl, na.rm = TRUE),
      nl_na = sum(nl),
      .by = g
    ) |>
    arrange(g) |>
    collect()

  expect_equal(
    out,
    tibble(
      g = c(1, 2, 3),
      i_rm = c(3L, 7L, 0L),
      i_na = c(3L, 7L, NA),
      l_rm = c(1L, 1L, 1L),
      l_na = c(1L, NA, 1L),
      ni_rm = c(0L, 0L, 0L),
      ni_na = NA_integer_,
      nl_rm = c(0L, 0L, 0L),
      nl_na = NA_integer_
    )
  )
})

test_that("sum() of empty input is 0", {
  df <- duckdb_tibble(
    g = c(1, 2),
    i = 1:2,
    d = c(1.5, NA),
    l = c(TRUE, NA),
    .prudence = "stingy"
  )

  out <-
    df |>
    filter(g > 5) |>
    summarise(
      d_rm = sum(d, na.rm = TRUE),
      d_na = sum(d)
    ) |>
    collect()

  expect_identical(out, tibble(d_rm = 0, d_na = 0))

  out <-
    df |>
    filter(g > 5) |>
    summarise(
      i_rm = sum(i, na.rm = TRUE),
      i_na = sum(i),
      l_rm = sum(l, na.rm = TRUE),
      l_na = sum(l)
    ) |>
    collect()

  expect_equal(out, tibble(i_rm = 0L, i_na = 0L, l_rm = 0L, l_na = 0L))

  out <-
    df |>
    filter(g > 5) |>
    mutate(d_rm = sum(d, na.rm = TRUE), .keep = "none") |>
    collect()

  expect_identical(out, tibble(d_rm = numeric()))
})

test_that("sum(na.rm = TRUE) in mutate() matches dplyr", {
  df <- duckdb_tibble(
    g = c(1, 1, 2, 2, 3),
    d = c(NA, 2, 3, 4, 5),
    i = c(1:4, NA),
    n = NA_real_,
    .prudence = "stingy"
  )

  out <-
    df |>
    mutate(
      d_rm = sum(d, na.rm = TRUE),
      n_rm = sum(n, na.rm = TRUE),
      .keep = "none"
    ) |>
    collect()

  expect_identical(out, tibble(d_rm = rep(14, 5), n_rm = rep(0, 5)))

  out <-
    df |>
    mutate(
      d_rm = sum(d, na.rm = TRUE),
      n_rm = sum(n, na.rm = TRUE),
      .by = g,
      .keep = "none"
    ) |>
    collect()

  expect_identical(
    out,
    tibble(g = c(1, 1, 2, 2, 3), d_rm = c(2, 2, 7, 7, 5), n_rm = rep(0, 5))
  )

  out <-
    df |>
    mutate(i_rm = sum(i, na.rm = TRUE), .by = g, .keep = "none") |>
    collect()

  expect_equal(out, tibble(g = c(1, 1, 2, 2, 3), i_rm = c(3L, 3L, 7L, 7L, 0L)))
})

test_that("sum() nested in expressions matches dplyr", {
  df <- duckdb_tibble(
    g = c(1, 1, 2, 2, 3),
    d = c(NA, 2, 3, 4, 5),
    n = NA_real_,
    .prudence = "stingy"
  )

  out <-
    df |>
    summarise(
      mean = sum(d, na.rm = TRUE) / n(),
      zero = sum(n, na.rm = TRUE) / n(),
      .by = g
    ) |>
    arrange(g) |>
    collect()

  expect_identical(
    out,
    tibble(g = c(1, 2, 3), mean = c(1, 3.5, 5), zero = c(0, 0, 0))
  )

  out <-
    df |>
    mutate(
      share = d / sum(d, na.rm = TRUE),
      shifted = d + sum(n, na.rm = TRUE),
      .by = g,
      .keep = "none"
    ) |>
    collect()

  expect_identical(
    out,
    tibble(
      g = c(1, 1, 2, 2, 3),
      share = c(NA, 1, 3 / 7, 4 / 7, 1),
      shifted = c(NA, 2, 3, 4, 5)
    )
  )

  out <-
    df |>
    mutate(s = sum(n, na.rm = TRUE), .by = g) |>
    filter(s == 0, d > 3) |>
    select(g, s) |>
    collect()

  expect_identical(out, tibble(g = c(2, 3), s = c(0, 0)))
})

test_that("sum() with NaN and infinite values matches dplyr", {
  df <- duckdb_tibble(
    g = c(1, 1, 2, 2, 3),
    nan = c(NaN, 1, NA, 2, NaN),
    inf = c(Inf, -Inf, Inf, 2, -Inf),
    .prudence = "stingy"
  )

  out <-
    df |>
    summarise(
      nan_rm = sum(nan, na.rm = TRUE),
      inf_rm = sum(inf, na.rm = TRUE),
      inf_na = sum(inf),
      .by = g
    ) |>
    arrange(g) |>
    collect()

  expect_identical(
    out,
    tibble(
      g = c(1, 2, 3),
      nan_rm = c(1, 2, 0),
      inf_rm = c(NaN, Inf, -Inf),
      inf_na = c(NaN, Inf, -Inf)
    )
  )

  out <-
    df |>
    filter(g != 2) |>
    summarise(nan_na = sum(nan), .by = g) |>
    arrange(g) |>
    collect()

  expect_identical(out, tibble(g = c(1, 3), nan_na = c(NaN, NaN)))

  out <-
    df |>
    mutate(
      nan_rm = sum(nan, na.rm = TRUE),
      inf_rm = sum(inf, na.rm = TRUE),
      .by = g,
      .keep = "none"
    ) |>
    collect()

  expect_identical(
    out,
    tibble(
      g = c(1, 1, 2, 2, 3),
      nan_rm = c(1, 1, 2, 2, 0),
      inf_rm = c(NaN, NaN, Inf, Inf, -Inf)
    )
  )
})

test_that("sum() of large integers does not overflow", {
  out <-
    duckdb_tibble(i = rep(.Machine$integer.max, 3), .prudence = "stingy") |>
    summarise(s = sum(i), s_rm = sum(i, na.rm = TRUE)) |>
    collect()

  expect_identical(out, tibble(s = 6442450941, s_rm = 6442450941))
})

test_that("any() and all() in summarise() match dplyr", {
  df <- duckdb_tibble(
    g = c(1, 1, 2, 2, 3, 3, 4),
    l = c(TRUE, FALSE, NA, TRUE, NA, FALSE, NA),
    .prudence = "stingy"
  )

  out <-
    df |>
    summarise(
      any_rm = any(l, na.rm = TRUE),
      any_na = any(l),
      all_rm = all(l, na.rm = TRUE),
      all_na = all(l),
      .by = g
    ) |>
    arrange(g) |>
    collect()

  expect_identical(
    out,
    tibble(
      g = c(1, 2, 3, 4),
      any_rm = c(TRUE, TRUE, FALSE, FALSE),
      any_na = c(TRUE, TRUE, NA, NA),
      all_rm = c(FALSE, TRUE, FALSE, TRUE),
      all_na = c(FALSE, NA, FALSE, NA)
    )
  )

  out <-
    df |>
    summarise(
      any_rm = any(l, na.rm = TRUE),
      any_na = any(l),
      all_rm = all(l, na.rm = TRUE),
      all_na = all(l)
    ) |>
    collect()

  expect_identical(
    out,
    tibble(any_rm = TRUE, any_na = TRUE, all_rm = FALSE, all_na = FALSE)
  )

  out <-
    df |>
    summarise(any_gt = any(g > 3), all_gt = all(g > 0), none = !any(l)) |>
    collect()

  expect_identical(out, tibble(any_gt = TRUE, all_gt = TRUE, none = FALSE))
})

test_that("any() and all() of empty input are FALSE and TRUE", {
  out <-
    duckdb_tibble(g = 1, l = TRUE, .prudence = "stingy") |>
    filter(g > 5) |>
    summarise(
      any_rm = any(l, na.rm = TRUE),
      any_na = any(l),
      all_rm = all(l, na.rm = TRUE),
      all_na = all(l)
    ) |>
    collect()

  expect_identical(
    out,
    tibble(any_rm = FALSE, any_na = FALSE, all_rm = TRUE, all_na = TRUE)
  )
})

test_that("any(na.rm = TRUE) and all(na.rm = TRUE) in mutate() match dplyr", {
  df <- duckdb_tibble(
    g = c(1, 1, 2, 2, 3, 3, 4),
    l = c(TRUE, FALSE, NA, TRUE, NA, FALSE, NA),
    .prudence = "stingy"
  )

  out <-
    df |>
    mutate(
      any_rm = any(l, na.rm = TRUE),
      all_rm = all(l, na.rm = TRUE),
      .by = g,
      .keep = "none"
    ) |>
    collect()

  expect_identical(
    out,
    tibble(
      g = c(1, 1, 2, 2, 3, 3, 4),
      any_rm = c(TRUE, TRUE, TRUE, TRUE, FALSE, FALSE, FALSE),
      all_rm = c(FALSE, FALSE, TRUE, TRUE, FALSE, FALSE, TRUE)
    )
  )

  out <-
    df |>
    mutate(
      any_rm = any(l, na.rm = TRUE),
      all_rm = all(l, na.rm = TRUE),
      .keep = "none"
    ) |>
    collect()

  expect_identical(out, tibble(any_rm = rep(TRUE, 7), all_rm = rep(FALSE, 7)))
})

test_that("sum(), any() and all() of a constant fall back", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "false")

  stingy <- duckdb_tibble(g = c(1, 1, 2), .prudence = "stingy")
  expect_error(summarise(stingy, s = sum(1)), "refers to a column")
  expect_error(
    summarise(stingy, s = sum(NA, na.rm = TRUE)),
    "refers to a column"
  )
  expect_error(summarise(stingy, s = any(TRUE)), "refers to a column")
  expect_error(summarise(stingy, s = all(FALSE)), "refers to a column")
  expect_error(mutate(stingy, s = sum(2, na.rm = TRUE)), "refers to a column")

  lavish <- duckdb_tibble(g = c(1, 1, 2), .prudence = "lavish")

  out <- collect(summarise(lavish, s = sum(1), .by = g))
  expect_identical(out, tibble(g = c(1, 2), s = c(1, 1)))

  out <- collect(summarise(lavish, s = sum(NA, na.rm = TRUE), a = any(TRUE)))
  expect_identical(out, tibble(s = 0L, a = TRUE))

  out <- collect(mutate(lavish, s = sum(2, na.rm = TRUE)))
  expect_identical(out, tibble(g = c(1, 1, 2), s = c(2, 2, 2)))
})

test_that("unsupported shapes of sum(), any() and all() fall back", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "false")

  df <- tibble(
    g = c(1, 1, 2),
    d = c(1, NA, 3),
    l = c(TRUE, NA, FALSE),
    s = c("a", "b", "c")
  )
  stingy <- duckdb_tibble(!!!df, .prudence = "stingy")
  lavish <- duckdb_tibble(!!!df, .prudence = "lavish")

  # Window functions with na.rm = FALSE
  expect_error(mutate(stingy, s = sum(d)), "not supported in window functions")
  expect_error(mutate(stingy, s = any(l)), "not supported in window functions")
  expect_identical(
    collect(mutate(lavish, r = sum(d), .by = g, .keep = "none")),
    tibble(g = c(1, 1, 2), r = c(NA, NA, 3))
  )
  expect_identical(
    collect(mutate(lavish, r = any(l), .by = g, .keep = "none")),
    tibble(g = c(1, 1, 2), r = c(TRUE, TRUE, FALSE))
  )

  # More than one argument
  expect_error(summarise(stingy, r = sum(d, g)), "needs exactly one argument")
  expect_identical(
    collect(summarise(lavish, r = sum(d, g, na.rm = TRUE))),
    tibble(r = 8)
  )

  # Non-logical input to any() and all()
  expect_error(
    summarise(stingy, r = any(d > 0, g)),
    "needs exactly one argument"
  )
  expect_error(
    summarise(stingy, r = all(s == "a", na.rm = NA)),
    "Invalid value for"
  )

  # Aggregates in filter()
  expect_error(filter(stingy, d < sum(d, na.rm = TRUE)), "aggregates")
  expect_identical(
    collect(filter(lavish, d < sum(d, na.rm = TRUE))),
    df[c(1, 3), ]
  )
})

test_that("a missing value divided by a sum of zero is NA", {
  df <- duckdb_tibble(
    g = c(1, 1, 2),
    d = c(1, 2, NA),
    i = c(1L, 2L, NA),
    .prudence = "stingy"
  )

  out <-
    df |>
    mutate(
      share = d / sum(d, na.rm = TRUE),
      percent = 100 * d / sum(d, na.rm = TRUE),
      .by = g,
      .keep = "none"
    ) |>
    collect()

  expect_identical(
    out,
    tibble(
      g = c(1, 1, 2),
      share = c(1 / 3, 2 / 3, NA),
      percent = c(100 / 3, 200 / 3, NA)
    )
  )

  out <-
    df |>
    summarise(
      mean = mean(d) / sum(d, na.rm = TRUE),
      first = first(d) / sum(d, na.rm = TRUE),
      max = max(i) / sum(i, na.rm = TRUE),
      sum = sum(d) / sum(d, na.rm = TRUE),
      .by = g
    ) |>
    arrange(g) |>
    collect()

  expect_identical(
    out,
    tibble(
      g = c(1, 2),
      mean = c(0.5, NA),
      first = c(1 / 3, NA),
      max = c(2 / 3, NA),
      sum = c(1, NA)
    )
  )
})

test_that("sum(), any() and all() of `.env$x` fall back if a column has the same name", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "false")

  d <- 100

  stingy <- duckdb_tibble(g = c(1, 1, 2), d = c(1, 2, 3), .prudence = "stingy")
  expect_error(summarise(stingy, s = sum(.env$d)), "refers to a column")
  expect_error(
    summarise(stingy, s = sum(.env$d, na.rm = TRUE), .by = g),
    "refers to a column"
  )
  expect_error(
    mutate(stingy, s = sum(.env$d, na.rm = TRUE)),
    "refers to a column"
  )
  expect_error(summarise(stingy, s = any(.env$d > 1)), "refers to a column")

  lavish <- duckdb_tibble(g = c(1, 1, 2), d = c(1, 2, 3), .prudence = "lavish")

  out <- collect(summarise(lavish, s = sum(.env$d), a = all(.env$d > 1)))
  expect_identical(out, tibble(s = 100, a = TRUE))

  out <- collect(summarise(lavish, s = sum(.env$d, na.rm = TRUE), .by = g))
  expect_identical(out, tibble(g = c(1, 2), s = c(100, 100)))

  out <- collect(mutate(lavish, s = sum(.env$d, na.rm = TRUE), .keep = "none"))
  expect_identical(out, tibble(s = c(100, 100, 100)))

  # A column in the same argument is aggregated
  out <- collect(summarise(stingy, s = sum(d + .env$d), s2 = sum(.data$d)))
  expect_identical(out, tibble(s = 306, s2 = 6))
})
