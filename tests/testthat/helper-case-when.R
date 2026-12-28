# Data with missing values in every column, for test-case-when.R
case_when_data <- function() {
  tibble::tibble(
    a = c(1, 2, NA, 4, 7, 2),
    b = c(4, 3, 2, 1, 0, -1),
    i = c(1L, NA, 3L, 4L, 5L, 2L),
    l = c(TRUE, FALSE, NA, TRUE, FALSE, NA),
    s = c("x", "y", NA, "x", "z", "y"),
    g = c(1L, 1L, 1L, 2L, 2L, 2L),
    dt = as.Date("2020-01-01") + c(0:4, NA),
    f = factor(c("u", "v", "u", NA, "v", "u")),
    f2 = factor(c("p", "q", "p", "q", "p", "q")),
    tm = as.POSIXct("2020-01-01 10:00:00", tz = "UTC") + 0:5
  )
}

# The result of `fun` in dplyr.
# Attaching duckplyr overwrites the dplyr methods, also for tibbles,
# the reference must be computed with the methods of dplyr.
case_when_reference <- function(fun, data) {
  methods <- asNamespace("dplyr")[[".__S3MethodsTable__."]]
  registered <- methods[["mutate.data.frame"]]
  if (identical(registered, asNamespace("duckplyr")$mutate.duckplyr_df)) {
    suppressMessages(methods_restore())
    withr::defer(suppressMessages(methods_overwrite()))
  }
  tibble::as_tibble(fun(data))
}

# `fun` gives the same values and classes
# for a stingy duckplyr frame, which fails if the translation falls back,
# and for dplyr on a tibble with the same data.
expect_translated <- function(fun, data = case_when_data()) {
  expected <- case_when_reference(fun, data)
  stingy <- duckdb_tibble(!!!data, .prudence = "stingy")
  actual <- tibble::as_tibble(dplyr::collect(fun(stingy)))
  testthat::expect_identical(actual, expected)
}

# `fun` is not translated: a stingy duckplyr frame fails with `regexp`,
# a lavish duckplyr frame gives the same as dplyr, or fails if dplyr fails.
expect_not_translated <- function(fun, regexp, data = case_when_data()) {
  stingy <- duckdb_tibble(!!!data, .prudence = "stingy")
  testthat::expect_error(fun(stingy), regexp, fixed = TRUE)

  lavish <- duckdb_tibble(!!!data, .prudence = "lavish")
  expected <- tryCatch(case_when_reference(fun, data), error = function(e) NULL)
  if (is.null(expected)) {
    testthat::expect_error(fun(lavish))
  } else {
    actual <- tibble::as_tibble(dplyr::collect(fun(lavish)))
    testthat::expect_identical(actual, expected)
  }
}
