# The references are computed with base R, not with dplyr:
# with duckplyr attached, dplyr verbs on plain data frames are run by duckplyr too.

test_that("`^` agrees with R for special values", {
  # Exponents with exact results only, see below for inexact results.
  x <- c(NA, NaN, Inf, -Inf, 0, 1, -1, 2, -2, 0.5, -0.5, 4, 1e200, -1e200)
  y <- c(NA, NaN, Inf, -Inf, 0, 1, -1, 2, -2, 3, -3, 2^40, 2^40 + 1)
  grid <- expand.grid(x = x, y = y)
  # R documents the result as platform dependent if one operand is NA and the other is NaN.
  mixed <- is.na(grid$x) & is.na(grid$y) & (is.nan(grid$x) != is.nan(grid$y))
  df <- tibble::tibble(x = grid$x[!mixed], y = grid$y[!mixed])
  ref <- df$x^df$y

  # Columns as operands, and calls as operands: these use different macros.
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(r = x^y, s = (x * 1)^(y * 1)) %>%
    collect()

  expect_identical(out$r, ref)
  expect_identical(out$s, ref)
  # NA and NaN are distinct, also the sign of zero
  expect_identical(is.nan(out$r), is.nan(ref))
  expect_identical(is.nan(out$s), is.nan(ref))
  expect_identical(1 / out$r, 1 / ref)
  expect_identical(1 / out$s, 1 / ref)
  # Spot checks as literals
  expect_identical(ref[df$y %in% 0], rep(1, 14))
  expect_identical(out$r[df$y %in% 0], rep(1, 14))
  expect_identical(out$s[df$x %in% 1], rep(1, 13))
})

test_that("`^` ignores missing values for exponent zero and base one", {
  # No pairs of NA and NaN, their result is platform dependent in R.
  df <- tibble::tibble(
    x = c(NA, NaN, 0, 1, 2),
    z = c(NA, 0, 1, 2, -1),
    i = c(NA, 0L, 1L, 2L, -1L),
    j = c(0L, 0L, 1L, 2L, -1L)
  )

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = x^0, b = 1^x, c = i^0L, d = 1L^i,
      e = z^NA_real_, f = NA_real_^z, g = i^NA_integer_, h = NaN^j,
      k = (x + 0)^0, l = 1^(x + 0), m = (i + 0L)^NA_real_, n = (z + 0)^NaN
    ) %>%
    collect()

  expect_identical(out$a, rep(1, 5))
  expect_identical(out$b, rep(1, 5))
  expect_identical(out$c, rep(1, 5))
  expect_identical(out$d, rep(1, 5))
  expect_identical(out$e, c(NA, NA, 1, NA, NA))
  expect_identical(out$f, c(NA, 1, NA, NA, NA))
  expect_identical(out$g, c(NA, NA, 1, NA, NA))
  expect_identical(out$h, c(1, 1, NaN, NaN, NaN))
  expect_identical(is.nan(out$h), c(FALSE, FALSE, TRUE, TRUE, TRUE))
  expect_identical(out$k, rep(1, 5))
  expect_identical(out$l, rep(1, 5))
  expect_identical(out$m, c(NA, NA, 1, NA, NA))
  expect_identical(is.nan(out$m), rep(FALSE, 5))
  expect_identical(is.nan(out$e), rep(FALSE, 5))
  expect_identical(is.nan(out$n[-1]), c(TRUE, FALSE, TRUE, TRUE))
  expect_identical(out$n[[3]], 1)
})

test_that("`^` returns a double for integer operands", {
  df <- tibble::tibble(
    i = c(NA, 0L, 1L, 2L, -3L, 46341L, .Machine$integer.max),
    j = c(2L, NA, 0L, 31L, 3L, 2L, 2L),
    x = c(2, 0, NA, 0.5, -1, 1, 3)
  )

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = i^j, b = i^2L, c = 2L^j, d = i^x, e = x^j, f = i^2,
      g = (i + 0L)^j, h = as.integer(x)^2L
    ) %>%
    collect()
  # fmt: skip
  ref <- tibble::tibble(
    !!!df,
    a = i^j, b = i^2L, c = 2L^j, d = i^x, e = x^j, f = i^2,
    g = (i + 0L)^j, h = as.integer(x)^2L
  )

  expect_identical(out, ref)
  expect_type(out$a, "double")
  expect_type(out$b, "double")
  expect_identical(out$b, c(NA, 0, 1, 4, 9, 2147488281, 4611686014132420609))
})

test_that("`^` agrees with R for a negative base and for overflow", {
  df <- tibble::tibble(
    x = c(-8, 8, 0, 2, NA, 1e300, -1e300, 0.3),
    y = c(1 / 3, 1 / 3, 0.5, -0.5, 0.5, 1.5, 3, 1e3)
  )

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = x^y, b = x^0.5, c = x^(1 / 3), d = x^2, e = 10^x, f = x^-1.5,
      g = (x * 1)^y, h = (x * 1)^2
    ) %>%
    collect()
  # fmt: skip
  ref <- tibble::tibble(
    !!!df,
    a = x^y, b = x^0.5, c = x^(1 / 3), d = x^2, e = 10^x, f = x^-1.5,
    g = (x * 1)^y, h = (x * 1)^2
  )

  expect_identical(out, ref)
  expect_identical(lapply(out, is.nan), lapply(ref, is.nan))
  expect_identical(out$a[c(1, 3, 5:7)], c(NaN, 0, NA, Inf, -Inf))
  expect_identical(out$b[c(1, 7)], c(NaN, NaN))
  expect_identical(out$d[6:7], c(Inf, Inf))
  expect_identical(out$g[c(1, 3, 5:7)], c(NaN, 0, NA, Inf, -Inf))
  expect_identical(out$h[6:7], c(Inf, Inf))
})

test_that("`^` is bit-identical to R for inexact results", {
  # R and DuckDB may use different C functions on some platforms.
  n <- 2000
  df <- withr::with_seed(
    20261228,
    tibble::tibble(
      x = c(runif(n, 0, 100), exp(rnorm(n, 0, 20))) *
        sample(c(-1, 1), 2 * n, replace = TRUE, prob = c(0.2, 0.8)),
      y = c(rnorm(n, 0, 5), runif(n, -2, 2)),
      i = sample(-20:20, 2 * n, replace = TRUE)
    )
  )

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = x^3, b = x^0.5, c = x^-1, d = x^(1 / 3), e = x^y, f = x^i, g = i^y,
      h = (x * 1)^y, k = (x * 1)^0.5, l = (x * 1)^(i * 1L), m = (x^2)^0.25,
      n = x^4, o = (x * 1)^3, p = (x * 1)^4L, q = x^-3, r = x^5, s = x^-4L
    ) %>%
    collect()
  # fmt: skip
  ref <- tibble::tibble(
    !!!df,
    a = x^3, b = x^0.5, c = x^-1, d = x^(1 / 3), e = x^y, f = x^i, g = i^y,
    h = (x * 1)^y, k = (x * 1)^0.5, l = (x * 1)^(i * 1L), m = (x^2)^0.25,
    n = x^4, o = (x * 1)^3, p = (x * 1)^4L, q = x^-3, r = x^5, s = x^-4L
  )

  expect_identical(out, ref)
  expect_identical(lapply(out, is.nan), lapply(ref, is.nan))
  # The data does exercise inexact results
  expect_gt(sum(is.finite(ref$e) & ref$e != 0 & ref$e != 1), 1000)
})

test_that("`^` follows the running R for the exponents 3 and 4", {
  # From R 4.6.0 on, R multiplies for these exponents if -11 <= x <= 11
  # and calls pow() otherwise, earlier versions always call pow().
  # The results differ in the last bit for many values.
  below <- 11 * (1 - .Machine$double.eps)
  above <- 11 * (1 + .Machine$double.eps)
  x <- withr::with_seed(
    20261229,
    c(runif(2000, -12, 12), exp(rnorm(500, 0, 5)))
  )
  x <- c(x, 11, -11, below, -below, above, -above, 0, 1, -1, NA, NaN, Inf, -Inf)
  df <- tibble::tibble(x = x, i = rep_len(c(3L, 4L, 5L, -3L), length(x)))

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = x^3, b = x^4, c = x^3L, d = x^i, e = (x * 1)^3, f = (x * 1)^4,
      g = (x * 1)^(i * 1L), h = x^5, k = x^-3
    ) %>%
    collect()
  # fmt: skip
  ref <- tibble::tibble(
    !!!df,
    a = x^3, b = x^4, c = x^3L, d = x^i, e = (x * 1)^3, f = (x * 1)^4,
    g = (x * 1)^(i * 1L), h = x^5, k = x^-3
  )

  expect_identical(out, ref)
  expect_identical(lapply(out, is.nan), lapply(ref, is.nan))

  # The rule this test is about, in R itself, against DuckDB's plain pow()
  small <- abs(df$x) <= 11 & !is.na(df$x)
  product <- df$x * df$x * df$x
  plain <- duckdb_tibble(x = df$x[small], .prudence = "stingy") %>%
    mutate(r = dd$pow(x, 3)) %>%
    pull(r)
  if (getRversion() >= "4.6.0") {
    expect_identical(ref$a[small], product[small])
  } else {
    expect_identical(ref$a[small], plain)
  }
  # The data does tell the two rules apart
  expect_gt(sum(product[small] != plain), 100)
})

test_that("`^` keeps the precedence and the associativity of R", {
  df <- tibble::tibble(x = c(-2, 3, NA, 0.5), i = c(2L, -1L, 3L, NA))
  two <- 2

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = -x^2, b = (-x)^2, c = x^-1, d = 2^3^2, e = (2^3)^2, f = x**2,
      g = x^i^2, h = -x^-i, k = x^two, l = x^.env$two, m = .data$x^2, n = (x)^(2),
      o = suppressWarnings(x)^2, p = x^(-1), q = x^+2, r = x^-2L, s = (-2)^i, t = -2^i
    ) %>%
    collect()

  expect_identical(out$a, c(-4, -9, NA, -0.25))
  expect_identical(out$b, c(4, 9, NA, 0.25))
  expect_identical(out$c, c(-0.5, 1 / 3, NA, 2))
  expect_identical(out$d, rep(512, 4))
  expect_identical(out$e, rep(64, 4))
  expect_identical(out$f, c(4, 9, NA, 0.25))
  expect_identical(out$g, c(16, 3, NA, NA))
  expect_identical(out$h, c(-0.25, -3, NA, NA))
  expect_identical(out$k, c(4, 9, NA, 0.25))
  expect_identical(out$l, c(4, 9, NA, 0.25))
  expect_identical(out$m, c(4, 9, NA, 0.25))
  expect_identical(out$n, c(4, 9, NA, 0.25))
  expect_identical(out$o, c(4, 9, NA, 0.25))
  expect_identical(out$p, c(-0.5, 1 / 3, NA, 2))
  expect_identical(out$q, c(4, 9, NA, 0.25))
  expect_identical(out$r, c(0.25, 1 / 9, NA, 4))
  expect_identical(out$s, c(4, -0.5, -8, NA))
  expect_identical(out$t, c(-4, -0.5, -8, NA))

  # A signed constant is folded, and does not make the operand a call
  rel <- rel_translate(quo(x^-1), df)
  expect_identical(rel$name, "___pow")
  expect_identical(rel$args[[2]]$val, -1)
  rel <- rel_translate(quo((x + 1)^-1), df)
  expect_identical(rel$name, "___pow_let")
})

test_that("nested `^` is translated in linear size", {
  # A macro that repeats its operands makes this test run out of time or memory.
  df <- tibble::tibble(
    x = c(1.1, 2, 0.5, NA, 3, 1, 0, 1.5, 2.5, 0.9),
    y = c(1.2, 0.5, 2, 1, NA, 3, 1, 0.7, 1.1, 1.3)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck %>%
    mutate(
      a = x^y^y^y^y^y^y^y,
      b = (((((((x^y)^y)^y)^y)^y)^y)^y)^y,
      c = (x^y / y^x)^(x^2 / y),
      d = ((x / y) / y)^2^y
    ) %>%
    collect()
  ref <- tibble::tibble(
    !!!df,
    a = x^y^y^y^y^y^y^y,
    b = (((((((x^y)^y)^y)^y)^y)^y)^y)^y,
    c = (x^y / y^x)^(x^2 / y),
    d = ((x / y) / y)^2^y
  )
  expect_identical(out, ref)

  deep <- quote(x)
  deep_ref <- df$x
  for (level in 1:30) {
    deep <- call("^", call("(", deep), quote(y))
    deep_ref <- deep_ref^df$y
  }
  out <- collect(mutate(duck, r = !!deep))
  expect_identical(out$r, deep_ref)
})

test_that("`^` works with zero rows", {
  df <- tibble::tibble(x = double(), i = integer(), g = character())

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(a = x^2, b = i^i, c = 2^i, d = (x + 1)^i) %>%
    collect()
  ref <- tibble::tibble(
    !!!df,
    a = double(),
    b = double(),
    c = double(),
    d = double()
  )
  expect_identical(out, ref)

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    summarise(a = sum(x^2)^0.5, b = n()^2, .by = g) %>%
    collect()
  ref <- tibble::tibble(g = character(), a = double(), b = double())
  expect_identical(out, ref)
})

test_that("`^` works on aggregates in summarise()", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")
  df <- tibble::tibble(
    g = c("a", "a", "b", "b", "b", "c"),
    x = c(1.5, 2.5, NA, 4, 0.25, -3),
    i = c(1L, 2L, 3L, NA, 5L, 6L)
  )
  # fmt: skip
  ref_one <- function(d) {
    with(d, tibble::tibble(
      a = sum(x)^2, b = sum(x, na.rm = TRUE)^2, c = length(x)^2, d = 2^length(x),
      e = sum(i)^2, f = sum(i, na.rm = TRUE)^0.5, g2 = max(i, na.rm = TRUE)^min(i, na.rm = TRUE),
      h = sum(x^2, na.rm = TRUE), k = x[[1]]^2, l = length(unique(i))^2, m = sum(x^2)^0
    ))
  }

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    summarise(
      a = sum(x)^2, b = sum(x, na.rm = TRUE)^2, c = n()^2, d = 2^n(),
      e = sum(i)^2, f = sum(i, na.rm = TRUE)^0.5, g2 = max(i, na.rm = TRUE)^min(i, na.rm = TRUE),
      h = sum(x^2, na.rm = TRUE), k = first(x)^2, l = n_distinct(i)^2, m = sum(x^2)^0
    ) %>%
    collect()
  expect_identical(out, ref_one(df))
  expect_identical(out$a, NA_real_)
  expect_identical(out$b, 27.5625)
  expect_identical(out$c, 36)
  expect_identical(out$m, 1)

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    summarise(
      a = sum(x)^2, b = sum(x, na.rm = TRUE)^2, c = n()^2, d = 2^n(),
      e = sum(i)^2, f = sum(i, na.rm = TRUE)^0.5, g2 = max(i, na.rm = TRUE)^min(i, na.rm = TRUE),
      h = sum(x^2, na.rm = TRUE), k = first(x)^2, l = n_distinct(i)^2, m = sum(x^2)^0,
      .by = g
    ) %>%
    collect()
  ref <- tibble::tibble(
    g = c("a", "b", "c"),
    !!!do.call(rbind, lapply(split(df, df$g), ref_one))
  )
  expect_identical(out, ref)
  expect_identical(out$a, c(16, NA, 9))
  expect_identical(out$b, c(16, 18.0625, 9))
  expect_identical(out$d, c(4, 8, 2))
})

test_that("`^` works on mean(), sd() and median() in summarise()", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")
  df <- tibble::tibble(
    g = c("a", "a", "a", "b", "b", "b", "b", "c"),
    x = c(1.5, 2.5, 7, NA, 4, 0.25, -3, 1)
  )
  # fmt: skip
  ref_one <- function(d) {
    with(d, tibble::tibble(
      a = mean(x)^2, b = mean(x, na.rm = TRUE)^2, c = sd(x)^2, d = sd(x, na.rm = TRUE)^2,
      e = median(x, na.rm = TRUE)^2, f = mean(x, na.rm = TRUE)^sd(x, na.rm = TRUE)
    ))
  }

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    summarise(
      a = mean(x)^2, b = mean(x, na.rm = TRUE)^2, c = sd(x)^2, d = sd(x, na.rm = TRUE)^2,
      e = median(x, na.rm = TRUE)^2, f = mean(x, na.rm = TRUE)^sd(x, na.rm = TRUE),
      .by = g
    ) %>%
    collect()
  ref <- tibble::tibble(
    g = c("a", "b", "c"),
    !!!do.call(rbind, lapply(split(df, df$g), ref_one))
  )

  # The aggregates themselves agree to a tolerance only
  expect_equal(out, ref)
  expect_identical(lapply(out, is.na), lapply(ref, is.na))
  expect_identical(lapply(out, is.nan), lapply(ref, is.nan))
  expect_identical(out$e, c(6.25, 0.0625, 1))
})

test_that("`^` works on window functions in mutate()", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")
  df <- tibble::tibble(
    g = c("a", "a", "b", "b", "b", "c"),
    x = c(1.5, 2.5, NA, 4, 0.25, -3),
    i = c(1L, 2L, 3L, NA, 5L, 6L)
  )
  # fmt: skip
  ref_one <- function(d) {
    tibble::tibble(
      !!!d,
      a = sum(x, na.rm = TRUE)^2, b = x^sum(i, na.rm = TRUE), c = length(x)^2,
      d = c(NA, x[-length(x)])^2, e = seq_along(x)^i, f = (x - min(x, na.rm = TRUE))^2
    )
  }

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = sum(x, na.rm = TRUE)^2, b = x^sum(i, na.rm = TRUE), c = n()^2,
      d = lag(x)^2, e = row_number()^i, f = (x - min(x, na.rm = TRUE))^2
    ) %>%
    collect()
  expect_identical(out, ref_one(df))
  expect_identical(out$f, c(20.25, 30.25, NA, 49, 10.5625, 0))

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = sum(x, na.rm = TRUE)^2, b = x^sum(i, na.rm = TRUE), c = n()^2,
      d = lag(x)^2, e = row_number()^i, f = (x - min(x, na.rm = TRUE))^2,
      .by = g
    ) %>%
    collect()
  # The groups are contiguous
  ref <- tibble::as_tibble(do.call(rbind, lapply(split(df, df$g), ref_one)))
  expect_identical(out, ref)
  expect_identical(out$a, c(16, 16, 18.0625, 18.0625, 18.0625, 9))
  expect_identical(out$f, c(0, 1, NA, 14.0625, 0, 0))
})

test_that("`^` works in filter() and arrange()", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")
  df <- tibble::tibble(
    x = c(1.5, -2.5, NA, 4, 0.25, -3, 0),
    i = c(1L, 2L, 3L, NA, 0L, 2L, 5L)
  )

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    filter(x^2 > 3) %>%
    collect()
  expect_identical(out, df[c(2, 4, 6), ])

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    filter(x^i == 1, i^2 >= 0) %>%
    collect()
  expect_identical(out, df[5, ])

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    filter((x + 1)^2 < 2) %>%
    collect()
  expect_identical(out, df[c(5, 7), ])

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    arrange(desc(x^2), desc(i^3)) %>%
    collect()
  expect_identical(out, df[c(4, 6, 2, 1, 5, 7, 3), ])
})

test_that("`^` falls back for non-numeric columns", {
  df <- tibble::tibble(
    x = c(1.5, NA, 3),
    s = c("1", "2", "3"),
    d = as.Date("2020-01-01") + 0:2,
    t = as.POSIXct("2020-01-01", tz = "UTC") + 0:2,
    f = factor(c("a", "b", "c")),
    l = c(TRUE, FALSE, NA)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_error(mutate(duck, r = s^2), "operand of class <character>")
  expect_error(mutate(duck, r = 2^s), "operand of class <character>")
  expect_error(mutate(duck, r = .data$s^2), "operand of class <character>")
  expect_error(mutate(duck, r = (s)^2), "operand of class <character>")
  expect_error(
    mutate(duck, r = suppressWarnings(s)^2),
    "operand of class <character>"
  )
  expect_error(mutate(duck, r = d^2), "operand of class <Date>")
  expect_error(mutate(duck, r = x^d), "operand of class <Date>")
  expect_error(mutate(duck, r = t^2), "operand of class <POSIXct>")
  expect_error(mutate(duck, r = f^2), "operand of class <factor>")
  expect_error(mutate(duck, r = l^2), "operand of class <logical>")
  expect_error(mutate(duck, r = x^l), "operand of class <logical>")
  expect_error(summarise(duck, r = sum(s^2)), "operand of class <character>")
  expect_error(filter(duck, s^2 > 1), "stingy")
})

test_that("`^` falls back for non-numeric constants", {
  duck <- duckdb_tibble(x = c(1.5, NA, 3), .prudence = "stingy")
  two <- "2"
  day <- as.Date("2020-01-01")

  expect_error(mutate(duck, r = x^"2"), "operand of class <character>")
  expect_error(mutate(duck, r = "2"^x), "operand of class <character>")
  expect_error(mutate(duck, r = x^("2")), "operand of class <character>")
  expect_error(mutate(duck, r = x^two), "operand of class <character>")
  expect_error(mutate(duck, r = x^.env$two), "operand of class <character>")
  expect_error(
    mutate(duck, r = x^suppressWarnings("2")),
    "operand of class <character>"
  )
  expect_error(
    mutate(duck, r = suppressWarnings("2")^x),
    "operand of class <character>"
  )
  expect_error(
    mutate(duck, r = x^suppressWarnings(suppressWarnings(two))),
    "operand of class <character>"
  )
  expect_error(mutate(duck, r = x^day), "operand of class <Date>")
  expect_error(mutate(duck, r = x^TRUE), "operand of class <logical>")
  expect_error(mutate(duck, r = x^NA), "operand of class <logical>")
  expect_error(mutate(duck, r = NA^x), "operand of class <logical>")
})

test_that("`^` falls back for non-numeric results of calls", {
  df <- tibble::tibble(
    x = c(1.5, NA, 3),
    s = c("1", "2", "3"),
    d = as.Date("2020-01-01") + 0:2
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_error(mutate(duck, r = sub("1", "2", s)^2), "stingy")
  expect_error(mutate(duck, r = if_else(x > 1, "1", "2")^2), "stingy")
  expect_error(mutate(duck, r = x^coalesce("2", "3")), "stingy")
  expect_error(mutate(duck, r = (x > 1)^2), "stingy")
  expect_error(mutate(duck, r = is.na(x)^2), "stingy")
  expect_error(mutate(duck, r = (d + 1)^2), "stingy")
  expect_error(summarise(duck, r = max(s)^2), "stingy")
  expect_error(summarise(duck, r = min(d)^2), "stingy")
  expect_error(summarise(duck, r = first(s)^2), "stingy")
})

test_that("`^` on a lavish frame gives the result of R if it falls back", {
  df <- tibble::tibble(
    x = c(1.5, NA, 3),
    s = c("1", "2", "3"),
    l = c(TRUE, FALSE, NA),
    f = factor(c("a", "b", "c"))
  )
  duck <- duckdb_tibble(!!!df, .prudence = "lavish")

  out <- collect(mutate(duck, a = l^2, b = x^l, c = (x > 1)^2, d = x^TRUE))
  expect_identical(out$a, c(1, 0, NA))
  expect_identical(out$b, c(1.5, 1, NA))
  expect_identical(out$c, c(1, NA, 1))
  expect_identical(out$d, c(1.5, NA, 3))

  expect_warning(out <- collect(mutate(duck, a = f^2)), "not meaningful")
  expect_identical(out$a, rep(NA, 3))

  expect_error(mutate(duck, a = s^2), "non-numeric argument")
  expect_error(mutate(duck, a = x^"2"), "non-numeric argument")
  expect_error(
    mutate(duck, a = x^suppressWarnings("2")),
    "non-numeric argument"
  )
})
