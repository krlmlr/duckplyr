# Compares `mutate(z = expr)` on a stingy duckplyr frame with dplyr on a tibble,
# defined inside each test so that every block runs on its own.
# The expected values call the dplyr methods for data frames directly,
# via the dplyr namespace that duckplyr keeps in `dplyr`:
# attaching duckplyr overwrites them, also for plain tibbles.

test_that("if_else() with named arguments matches dplyr", {
  expect_if_else_equal <- function(df, ...) {
    duck <- duckdb_tibble(!!!df, .prudence = "stingy")
    expect_identical(
      as_tibble(collect(mutate(duck, ...))),
      dplyr$mutate.data.frame(df, ...)
    )
  }
  df <- tibble(x = c(1L, 2L, NA, 4L), y = c(1.5, NA, 3.5, 4.5))

  # tidyverse/duckplyr#730
  expect_if_else_equal(df, z = if_else(x >= 2, true = TRUE, false = FALSE))
  expect_if_else_equal(df, z = if_else(x >= 2L, false = 0, true = y))
  expect_if_else_equal(
    df,
    z = if_else(condition = x >= 2L, true = y, false = 0)
  )
  expect_if_else_equal(
    df,
    z = if_else(false = "n", condition = x >= 2L, true = "y")
  )
  # Partial matching
  expect_if_else_equal(df, z = if_else(cond = x >= 2L, tr = "y", fa = "n"))
  expect_if_else_equal(
    df,
    z = dplyr::if_else(x >= 2L, tr = "y", fa = "n", mis = "m")
  )
})

test_that("if_else() matches dplyr for values of various types", {
  expect_if_else_equal <- function(df, ...) {
    duck <- duckdb_tibble(!!!df, .prudence = "stingy")
    expect_identical(
      as_tibble(collect(mutate(duck, ...))),
      dplyr$mutate.data.frame(df, ...)
    )
  }
  df <- tibble(
    g = c(1L, 1L, 2L, 2L, 2L),
    l = c(TRUE, FALSE, NA, TRUE, FALSE),
    i = c(1L, NA, 3L, 4L, 5L),
    x = c(1.5, NA, 3.5, 4.5, 5.5),
    s = c("a", NA, "c", "d", "e"),
    d = as.Date("2024-01-01") + 0:4,
    t = as.POSIXct("2024-01-01", tz = "UTC") + 0:4,
    f = factor(c("a", "b", "a", NA, "b"))
  )
  d0 <- as.Date("2020-02-29")
  fab <- factor("a", levels = c("a", "b"))

  for (data in list(df, df[0, ])) {
    expect_if_else_equal(data, z = if_else(l, 1, 2))
    expect_if_else_equal(data, z = if_else(l, 1L, 2L))
    expect_if_else_equal(data, z = if_else(l, i, x))
    expect_if_else_equal(data, z = if_else(l, 1L, x))
    expect_if_else_equal(data, z = if_else(l, TRUE, i))
    expect_if_else_equal(data, z = if_else(l, l, FALSE))
    expect_if_else_equal(data, z = if_else(l, s, "none"))
    expect_if_else_equal(data, z = if_else(l, "y", "n"))
    expect_if_else_equal(data, z = if_else(l, "y", NA))
    expect_if_else_equal(data, z = if_else(l, NA, x))
    expect_if_else_equal(data, z = if_else(l, s, NA_character_))
    expect_if_else_equal(data, z = if_else(l, d, d0))
    expect_if_else_equal(data, z = if_else(l, d, NA))
    expect_if_else_equal(data, z = if_else(l, t, NA))
    expect_if_else_equal(data, z = if_else(l, d, t))
    expect_if_else_equal(data, z = if_else(l, f, f))
    expect_if_else_equal(data, z = if_else(l, f, NA))
    expect_if_else_equal(data, z = if_else(l, f, s))
    expect_if_else_equal(data, z = if_else(l, f, "none"))
    expect_if_else_equal(data, z = if_else(l, lag(f), f))
    # A factor constant with strings is a string
    expect_if_else_equal(data, z = if_else(l, fab, "x"))
    expect_if_else_equal(data, z = if_else(l, s, fab))
    expect_if_else_equal(data, z = if_else(l, f, fab, missing = "m"))
    expect_if_else_equal(
      data,
      z = if_else(l, coalesce(s, fab), suppressWarnings(fab))
    )
    # Same type for `default` in `lag()`
    expect_if_else_equal(data, z = if_else(l, lag(s, default = "z"), "a"))
    expect_if_else_equal(data, z = if_else(lag(l, default = NA), 1, 2))
    # Computed values
    expect_if_else_equal(data, z = if_else(is.na(i), 0L, i * 2L))
    expect_if_else_equal(data, z = if_else(is.na(x), 0, x / 2))
    expect_if_else_equal(data, z = if_else(l, lag(x), 0))
    expect_if_else_equal(data, z = if_else(l, lag(s), "none"))
    expect_if_else_equal(data, z = if_else(l, sub("a", "b", s), ("none")))
    expect_if_else_equal(data, z = if_else(l, if_else(i > 3L, "a", "b"), "c"))
    expect_if_else_equal(data, z = if_else(l, coalesce(s, "x"), "y") == "x")
    # Grouped
    expect_if_else_equal(data, z = if_else(l, lag(x), 0), .by = g)
    expect_if_else_equal(data, z = if_else(i > 1L, row_number(), 0L), .by = g)
    expect_if_else_equal(
      data,
      z = if_else(l, mean(x, na.rm = TRUE), 0),
      .by = g
    )
  }
})

test_that("if_else() matches dplyr for various conditions", {
  expect_if_else_equal <- function(df, ...) {
    duck <- duckdb_tibble(!!!df, .prudence = "stingy")
    expect_identical(
      as_tibble(collect(mutate(duck, ...))),
      dplyr$mutate.data.frame(df, ...)
    )
  }
  df <- tibble(
    g = c(1L, 1L, 2L, 2L, 2L),
    l = c(TRUE, FALSE, NA, TRUE, FALSE),
    i = c(1L, NA, 3L, 4L, 5L),
    s = c("a", NA, "c", "d", "e")
  )
  yes <- TRUE

  for (data in list(df, df[0, ])) {
    expect_if_else_equal(data, z = if_else(l, 1, 2))
    expect_if_else_equal(data, z = if_else(.data$l, 1, 2))
    expect_if_else_equal(data, z = if_else((l), 1, 2))
    expect_if_else_equal(data, z = if_else(!l, 1, 2))
    expect_if_else_equal(data, z = if_else(l & i > 1L, 1, 2))
    expect_if_else_equal(data, z = if_else(l | i > 1L, 1, 2))
    expect_if_else_equal(data, z = if_else(i != 3L, 1, 2))
    expect_if_else_equal(data, z = if_else(is.na(s), 1, 2))
    expect_if_else_equal(data, z = if_else(s %in% c("a", "c"), 1, 2))
    expect_if_else_equal(data, z = if_else(grepl("[ac]", s), 1, 2))
    expect_if_else_equal(data, z = if_else(lag(l), 1, 2))
    expect_if_else_equal(data, z = if_else(lead(l, default = FALSE), 1, 2))
    expect_if_else_equal(data, z = if_else(coalesce(l, FALSE), 1, 2))
    expect_if_else_equal(data, z = if_else(if_else(l, i > 1L, FALSE), 1, 2))
    # Scalar condition with scalar values
    expect_if_else_equal(data, z = if_else(TRUE, 1, 2))
    expect_if_else_equal(data, z = if_else(NA, 1, 2))
    expect_if_else_equal(data, z = if_else(yes, 1, 2))
    expect_if_else_equal(data, z = if_else(.env$yes, 1, 2))
    expect_if_else_equal(data, z = if_else(n() > 2L, "big", "small"))
    expect_if_else_equal(data, z = if_else(n() > 2L, "big", "small"), .by = g)
    expect_if_else_equal(
      data,
      z = if_else(first(l), "first", "other"),
      .by = g
    )
  }
})

test_that("if_else(missing = ) matches dplyr", {
  expect_if_else_equal <- function(df, ...) {
    duck <- duckdb_tibble(!!!df, .prudence = "stingy")
    expect_identical(
      as_tibble(collect(mutate(duck, ...))),
      dplyr$mutate.data.frame(df, ...)
    )
  }
  df <- tibble(
    g = c(1L, 1L, 2L, 2L, 2L),
    l = c(TRUE, FALSE, NA, TRUE, NA),
    i = c(1L, NA, 3L, 4L, 5L),
    x = c(1.5, NA, 3.5, 4.5, 5.5),
    s = c("a", NA, "c", "d", "e"),
    d = as.Date("2024-01-01") + 0:4,
    f = factor(c("a", "b", "a", NA, "b"))
  )
  other <- "other"

  for (data in list(df, df[0, ])) {
    expect_if_else_equal(data, z = if_else(l, 1, 2, missing = 3))
    expect_if_else_equal(data, z = if_else(l, 1, 2, 3))
    expect_if_else_equal(data, z = if_else(l, 1L, 2L, missing = 3))
    expect_if_else_equal(data, z = if_else(l, 1L, 2L, missing = -1L))
    expect_if_else_equal(data, z = if_else(l, i, 0L, missing = x))
    expect_if_else_equal(data, z = if_else(l, "y", "n", missing = "m"))
    expect_if_else_equal(data, z = if_else(l, s, "n", missing = other))
    expect_if_else_equal(data, z = if_else(l, s, "n", missing = .env$other))
    expect_if_else_equal(data, z = if_else(l, "y", "n", missing = NA))
    expect_if_else_equal(data, z = if_else(l, "y", "n", missing = NULL))
    expect_if_else_equal(data, z = if_else(l, NA, NA, missing = "m"))
    expect_if_else_equal(data, z = if_else(l, d, NA, missing = d))
    expect_if_else_equal(data, z = if_else(l, f, f, missing = f))
    expect_if_else_equal(data, z = if_else(l, f, f, missing = "m"))
    expect_if_else_equal(data, z = if_else(l, x, 0, missing = lag(x)))
    expect_if_else_equal(data, z = if_else(l, x, 0, missing = lag(x)), .by = g)
    expect_if_else_equal(
      data,
      z = if_else(l, "a", if_else(i > 3L, "b", "c", "d"), "e")
    )
  }
})

test_that("if_else() matches dplyr in summarise() and filter()", {
  df <- tibble(
    g = c(1L, 1L, 2L, 2L, 2L, 3L),
    l = c(TRUE, FALSE, NA, TRUE, NA, NA),
    i = c(1L, 2L, 3L, 4L, 5L, NA),
    x = c(1.5, 2.5, 3.5, 4.5, 5.5, NA)
  )

  for (data in list(df, df[0, ])) {
    duck <- duckdb_tibble(!!!data, .prudence = "stingy")

    # Aggregates of an empty input differ from dplyr without `if_else()` too
    if (nrow(data) > 0) {
      expect_identical(
        duck |>
          summarise(
            a = if_else(n() > 2L, "big", "small"),
            b = if_else(mean(x) > 3, mean(x) * 2, 0, missing = -1),
            c = mean(if_else(l, x, 0)),
            d = mean(if_else(l, x, 0, missing = 10), na.rm = TRUE)
          ) |>
          collect() |>
          as_tibble(),
        data |>
          dplyr$summarise.data.frame(
            a = if_else(n() > 2L, "big", "small"),
            b = if_else(mean(x) > 3, mean(x) * 2, 0, missing = -1),
            c = mean(if_else(l, x, 0)),
            d = mean(if_else(l, x, 0, missing = 10), na.rm = TRUE)
          )
      )
    }

    expect_identical(
      duck |>
        summarise(
          a = if_else(n() > 2L, "big", "small"),
          b = if_else(mean(x) > 3, mean(x) * 2, 0, missing = -1),
          c = mean(if_else(l, x, 0)),
          d = mean(if_else(l, x, 0, missing = 10), na.rm = TRUE),
          .by = g
        ) |>
        arrange(g) |>
        collect() |>
        as_tibble(),
      data |>
        dplyr$summarise.data.frame(
          a = if_else(n() > 2L, "big", "small"),
          b = if_else(mean(x) > 3, mean(x) * 2, 0, missing = -1),
          c = mean(if_else(l, x, 0)),
          d = mean(if_else(l, x, 0, missing = 10), na.rm = TRUE),
          .by = g
        ) |>
        dplyr$arrange.data.frame(g)
    )

    expect_identical(
      as_tibble(collect(filter(duck, if_else(l, x > 1, FALSE)))),
      dplyr$filter.data.frame(data, if_else(l, x > 1, FALSE))
    )
    expect_identical(
      as_tibble(collect(filter(
        duck,
        if_else(l, x > 4, i < 3L, missing = TRUE)
      ))),
      dplyr$filter.data.frame(data, if_else(l, x > 4, i < 3L, missing = TRUE))
    )
    expect_identical(
      as_tibble(collect(filter(duck, if_else(is.na(l), "m", "n") == "m"))),
      dplyr$filter.data.frame(data, if_else(is.na(l), "m", "n") == "m")
    )
  }
})

test_that("if_else() falls back where DuckDB is more lenient than dplyr", {
  df <- tibble(
    g = c(1L, 1L, 2L, 2L, 2L),
    l = c(TRUE, FALSE, NA, TRUE, FALSE),
    i = c(1L, NA, 3L, 4L, 5L),
    x = c(1.5, NA, 3.5, 4.5, 5.5),
    s = c("a", NA, "c", "d", "e"),
    d = as.Date("2024-01-01") + 0:4,
    f = factor(c("a", "b", "a", NA, "b")),
    f2 = factor(c("x", "y", "x", "y", NA))
  )
  stingy <- duckdb_tibble(!!!df, .prudence = "stingy")
  lavish <- duckdb_tibble(!!!df, .prudence = "lavish")
  one <- "1"
  fab <- factor("a", levels = c("a", "b"))

  # dplyr fails
  expect_fallback_error <- function(...) {
    expect_error(dplyr$mutate.data.frame(df, ...))
    expect_error(mutate(stingy, ...), "stingy")
    expect_error(collect(mutate(lavish, ...)))
  }
  # Non-logical condition
  expect_fallback_error(z = if_else(i, 1, 2))
  expect_fallback_error(z = if_else(x, 1, 2))
  expect_fallback_error(z = if_else(s, 1, 2))
  expect_fallback_error(z = if_else(f, 1, 2))
  expect_fallback_error(z = if_else(1, x, 2))
  expect_fallback_error(z = if_else(.data$i, 1, 2))
  expect_fallback_error(z = if_else(i + 1L, 1, 2))
  expect_fallback_error(z = if_else(lag(i), 1, 2))
  expect_fallback_error(z = if_else(coalesce(i, 0L), 1, 2))
  expect_fallback_error(z = if_else(max(l, na.rm = TRUE), 1, 2))
  expect_fallback_error(z = if_else(if_else(l, 1, 0), 1, 2))
  # Scalar condition with a value per row
  expect_fallback_error(z = if_else(TRUE, x, 2))
  expect_fallback_error(z = if_else(NA, x, 2))
  expect_fallback_error(z = if_else(1 > 0, x, 2))
  expect_fallback_error(z = if_else(n() > 2L, x, 2))
  expect_fallback_error(z = if_else(n() > 2L, x, 2), .by = g)
  expect_fallback_error(z = if_else(first(l), 1, 2, missing = lag(x)))
  # `default` of a different type in `lag()` and `lead()`
  expect_fallback_error(z = if_else(lag(l, default = 2), 1, 2))
  expect_fallback_error(z = if_else(l, lag(s, default = 1), "a"))
  expect_fallback_error(z = if_else(l, lead(x, default = "1"), 2))
  # Incompatible types
  expect_fallback_error(z = if_else(l, fab, 2))
  expect_fallback_error(z = if_else(l, "1", 2))
  expect_fallback_error(z = if_else(l, "a", 2))
  expect_fallback_error(z = if_else(l, ("1"), i))
  expect_fallback_error(z = if_else(l, suppressWarnings("1"), i))
  expect_fallback_error(z = if_else(l, one, x))
  expect_fallback_error(z = if_else(l, .env$one, x))
  expect_fallback_error(z = if_else(l, "TRUE", l))
  expect_fallback_error(z = if_else(l, "2020-01-01", d))
  expect_fallback_error(z = if_else(l, "1", i + 1L))
  expect_fallback_error(z = if_else(l, "1", lag(i)))
  expect_fallback_error(z = if_else(l, if_else(l, 1, 2), "3"))
  expect_fallback_error(z = if_else(l, s, x))
  expect_fallback_error(z = if_else(l, d, 1))
  expect_fallback_error(z = if_else(l, f, i))
  expect_fallback_error(z = if_else(l, 1, 2, missing = "3"))
  expect_fallback_error(z = if_else(l, "1", "2", missing = 3))
  expect_fallback_error(z = if_else(l, s, s, missing = i))

  # dplyr succeeds
  expect_fallback_equal <- function(...) {
    expect_error(mutate(stingy, ...), "stingy")
    expect_identical(
      as_tibble(collect(mutate(lavish, ...))),
      dplyr$mutate.data.frame(df, ...)
    )
  }
  # Factors with different levels
  expect_fallback_equal(z = if_else(l, f, f2))
  expect_fallback_equal(z = if_else(l, lag(f), lag(f2)))
  expect_fallback_equal(z = if_else(l, first(f), last(f2)))
  expect_fallback_equal(z = if_else(l, f, f, missing = f2))
  expect_fallback_equal(z = if_else(l, f, coalesce(f2, f)))
  # A factor constant is passed to DuckDB as a string
  fna <- factor(NA, levels = c("a", "b"))
  expect_fallback_equal(z = if_else(l, f, fab))
  expect_fallback_equal(z = if_else(l, fab, fab))
  expect_fallback_equal(z = if_else(l, f, fna))
  expect_fallback_equal(z = if_else(l, f, f, missing = fab))
  expect_fallback_equal(z = if_else(l, f, f, missing = .env$fab))
  expect_fallback_equal(z = if_else(l, coalesce(f, fab), f))
  expect_fallback_equal(z = if_else(l, first(f), fab))
  # All values are `NA`
  expect_fallback_equal(z = if_else(l, NA, NA))
  expect_fallback_equal(z = if_else(l, NA, lag(NA)))
  expect_fallback_equal(z = if_else(l, NA, NA, missing = NA))
  # Unsupported arguments
  expect_fallback_equal(z = if_else(l, 1, 2, ptype = integer()))
  expect_fallback_equal(z = if_else(l, 1, 2, missing = 3, ptype = integer()))
})

test_that("deeply nested if_else() is translated", {
  df <- tibble(i = c(1L, 50L, 100L, 101L, NA))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  chr <- "other"
  num <- 0
  for (k in 100:1) {
    chr <- expr(if_else(i == !!k, !!as.character(k), !!chr))
    num <- expr(if_else(i == !!k, !!(k + 0.5), !!num, missing = -1))
  }

  expect_identical(
    as_tibble(collect(mutate(duck, chr = !!chr, num = !!num))),
    dplyr$mutate.data.frame(df, chr = !!chr, num = !!num)
  )

  # `suppressWarnings()` adds to the depth of the expression in DuckDB
  wrapped <- "other"
  for (k in 30:1) {
    wrapped <- expr(suppressWarnings(
      if_else(i == !!k, !!as.character(k), !!wrapped)
    ))
  }

  expect_identical(
    as_tibble(collect(mutate(duck, wrapped = !!wrapped))),
    dplyr$mutate.data.frame(df, wrapped = !!wrapped)
  )
})

test_that("if_else_info() knows all functions that can be translated", {
  # A function that is unknown here is not accepted as `condition`,
  # add it to `if_else_info()` when adding it to `rel_find_packages()`.
  names <- names(as.list(body(rel_find_packages)[[2]]))
  names <- setdiff(names, c("", "desc"))
  expect_gt(length(names), 40)

  data <- tibble(a = TRUE)
  for (name in names) {
    call <- switch(
      name,
      "$" = quote(.data$a),
      "n" = quote(n()),
      call2(name, quote(a))
    )
    expect_false(
      if_else_info(call, data, baseenv())$type %in% c("opaque", "passthrough"),
      label = paste0("if_else_info() does not know ", name, "()")
    )
  }

  expect_identical(
    if_else_info(quote(unknown(a)), data, baseenv())$type,
    "opaque"
  )
  expect_identical(
    if_else_info(quote(dd$f(a)), data, baseenv())$type,
    "passthrough"
  )
  expect_identical(
    if_else_info(quote(dd::f(a)), data, baseenv())$type,
    "passthrough"
  )

  duck <- duckdb_tibble(s = c("a", "b"), .prudence = "stingy")
  expect_identical(
    collect(mutate(duck, z = if_else(dd$regexp_matches(s, "a"), 1, 2)))$z,
    c(1, 2)
  )
})
