test_that("`^` agrees with dplyr for special values", {
  # Exponents with exact results only, see below for fractional exponents.
  x <- c(NA, NaN, Inf, -Inf, 0, 1, -1, 2, -2, 0.5, -0.5, 4, 1e200, -1e200)
  y <- c(NA, NaN, Inf, -Inf, 0, 1, -1, 2, -2, 3, -3, 2^40, 2^40 + 1)
  grid <- expand.grid(x = x, y = y)
  # R documents the result as platform dependent if one operand is NA and the other is NaN.
  mixed <- is.na(grid$x) & is.na(grid$y) & (is.nan(grid$x) != is.nan(grid$y))
  df <- tibble::tibble(x = grid$x[!mixed], y = grid$y[!mixed])

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(r = x^y) %>%
    collect()
  ref <- dplyr::mutate(df, r = x^y)

  expect_identical(out, ref)
  # NA and NaN are distinct, also the sign of zero
  expect_identical(is.nan(out$r), is.nan(ref$r))
  expect_identical(1 / out$r, 1 / ref$r)
})

test_that("`^` ignores missing values for exponent zero and base one", {
  df <- tibble::tibble(x = c(NA, NaN, 0, 1, 2), i = c(NA, 0L, 1L, 2L, -1L))

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = x^0,
      b = 1^x,
      c = i^0L,
      d = 1L^i,
      e = x^NA_real_,
      f = NA_real_^x,
      g = i^NA_integer_,
      h = NaN^i
    ) %>%
    collect()
  ref <- dplyr::mutate(
    df,
    a = x^0,
    b = 1^x,
    c = i^0L,
    d = 1L^i,
    e = x^NA_real_,
    f = NA_real_^x,
    g = i^NA_integer_,
    h = NaN^i
  )

  expect_identical(out, ref)
  expect_identical(lapply(out, is.nan), lapply(ref, is.nan))
  expect_identical(out$a, rep(1, 5))
  expect_identical(out$b, rep(1, 5))
})

test_that("`^` returns a double for integer operands", {
  df <- tibble::tibble(
    i = c(NA, 0L, 1L, 2L, -3L, 46341L, .Machine$integer.max),
    j = c(2L, NA, 0L, 31L, 3L, 2L, 2L),
    x = c(2, 0, NA, 0.5, -1, 1, 3)
  )

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(a = i^j, b = i^2L, c = 2L^j, d = i^x, e = x^j, f = i^2) %>%
    collect()
  ref <- dplyr::mutate(
    df,
    a = i^j,
    b = i^2L,
    c = 2L^j,
    d = i^x,
    e = x^j,
    f = i^2
  )

  expect_identical(out, ref)
  expect_type(out$a, "double")
  expect_type(out$b, "double")
})

test_that("`^` agrees with dplyr for fractional exponents and overflow", {
  df <- tibble::tibble(
    x = c(-8, 8, 0, 2, NA, 1e300, -1e300, 0.3),
    y = c(1 / 3, 1 / 3, 0.5, -0.5, 0.5, 1.5, 3, 1e3)
  )

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(a = x^y, b = x^0.5, c = x^(1 / 3), d = x^2, e = 10^x, f = x^-1.5) %>%
    collect()
  ref <- dplyr::mutate(
    df,
    a = x^y,
    b = x^0.5,
    c = x^(1 / 3),
    d = x^2,
    e = 10^x,
    f = x^-1.5
  )

  expect_equal(out, ref)
  expect_identical(lapply(out, is.nan), lapply(ref, is.nan))
  expect_identical(lapply(out, is.na), lapply(ref, is.na))
  expect_identical(lapply(out, is.infinite), lapply(ref, is.infinite))
  # A negative base with a fractional exponent, and overflow
  expect_identical(out$a[[1]], NaN)
  expect_identical(out$d[6:7], c(Inf, Inf))
  expect_identical(out$a[[7]], -Inf)
})

test_that("`^` keeps the precedence and the associativity of R", {
  df <- tibble::tibble(x = c(-2, 3, NA, 0.5), i = c(2L, -1L, 3L, NA))
  two <- 2

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = -x^2, b = (-x)^2, c = x^-1, d = 2^3^2, e = (2^3)^2, f = x**2,
      g = x^i^2, h = -x^-i, k = x^two, l = x^.env$two, m = .data$x^2, n = (x)^(2)
    ) %>%
    collect()
  # fmt: skip
  ref <- dplyr::mutate(
    df,
    a = -x^2, b = (-x)^2, c = x^-1, d = 2^3^2, e = (2^3)^2, f = x**2,
    g = x^i^2, h = -x^-i, k = x^two, l = x^.env$two, m = .data$x^2, n = (x)^(2)
  )

  expect_identical(out, ref)
  expect_identical(out$d, rep(512, 4))
})

test_that("`^` works with zero rows", {
  df <- tibble::tibble(x = double(), i = integer(), g = character())

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(a = x^2, b = i^i, c = 2^i) %>%
    collect()
  ref <- dplyr::mutate(df, a = x^2, b = i^i, c = 2^i)
  expect_identical(out, ref)

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    summarise(a = sum(x^2)^0.5, b = n()^2, .by = g) %>%
    collect()
  ref <- dplyr::summarise(df, a = sum(x^2)^0.5, b = n()^2, .by = g)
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
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    summarise(
      a = sum(x)^2, b = sum(x, na.rm = TRUE)^2, c = n()^2, d = 2^n(),
      e = sum(i)^2, f = sum(i, na.rm = TRUE)^0.5, g2 = max(i, na.rm = TRUE)^min(i, na.rm = TRUE),
      h = sum(x^2, na.rm = TRUE), k = first(x)^2, l = n_distinct(i)^2, m = sum(x^2)^0
    ) %>%
    collect()
  # fmt: skip
  ref <- dplyr::summarise(
    df,
    a = sum(x)^2, b = sum(x, na.rm = TRUE)^2, c = n()^2, d = 2^n(),
    e = sum(i)^2, f = sum(i, na.rm = TRUE)^0.5, g2 = max(i, na.rm = TRUE)^min(i, na.rm = TRUE),
    h = sum(x^2, na.rm = TRUE), k = first(x)^2, l = n_distinct(i)^2, m = sum(x^2)^0
  )
  expect_identical(out, ref)

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    summarise(
      a = sum(x)^2, b = sum(x, na.rm = TRUE)^2, c = n()^2, d = 2^n(),
      e = sum(i)^2, f = sum(i, na.rm = TRUE)^0.5, g2 = max(i, na.rm = TRUE)^min(i, na.rm = TRUE),
      h = sum(x^2, na.rm = TRUE), k = first(x)^2, l = n_distinct(i)^2, m = sum(x^2)^0,
      .by = g
    ) %>%
    collect()
  # fmt: skip
  ref <- dplyr::summarise(
    df,
    a = sum(x)^2, b = sum(x, na.rm = TRUE)^2, c = n()^2, d = 2^n(),
    e = sum(i)^2, f = sum(i, na.rm = TRUE)^0.5, g2 = max(i, na.rm = TRUE)^min(i, na.rm = TRUE),
    h = sum(x^2, na.rm = TRUE), k = first(x)^2, l = n_distinct(i)^2, m = sum(x^2)^0,
    .by = g
  )
  expect_identical(out, ref)
})

test_that("`^` works on mean(), sd() and median() in summarise()", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")
  df <- tibble::tibble(
    g = c("a", "a", "a", "b", "b", "b", "b", "c"),
    x = c(1.5, 2.5, 7, NA, 4, 0.25, -3, 1)
  )

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    summarise(
      a = mean(x)^2, b = mean(x, na.rm = TRUE)^2, c = sd(x)^2, d = sd(x, na.rm = TRUE)^2,
      e = median(x, na.rm = TRUE)^2, f = mean(x, na.rm = TRUE)^sd(x, na.rm = TRUE),
      .by = g
    ) %>%
    collect()
  # fmt: skip
  ref <- dplyr::summarise(
    df,
    a = mean(x)^2, b = mean(x, na.rm = TRUE)^2, c = sd(x)^2, d = sd(x, na.rm = TRUE)^2,
    e = median(x, na.rm = TRUE)^2, f = mean(x, na.rm = TRUE)^sd(x, na.rm = TRUE),
    .by = g
  )

  expect_equal(out, ref)
  expect_identical(lapply(out, is.na), lapply(ref, is.na))
  expect_identical(lapply(out, is.nan), lapply(ref, is.nan))
})

test_that("`^` works on window functions in mutate()", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")
  df <- tibble::tibble(
    g = c("a", "a", "b", "b", "b", "c"),
    x = c(1.5, 2.5, NA, 4, 0.25, -3),
    i = c(1L, 2L, 3L, NA, 5L, 6L)
  )

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = sum(x, na.rm = TRUE)^2, b = x^sum(i, na.rm = TRUE), c = n()^2,
      d = lag(x)^2, e = row_number()^i, f = (x - min(x, na.rm = TRUE))^2
    ) %>%
    collect()
  # fmt: skip
  ref <- dplyr::mutate(
    df,
    a = sum(x, na.rm = TRUE)^2, b = x^sum(i, na.rm = TRUE), c = n()^2,
    d = lag(x)^2, e = row_number()^i, f = (x - min(x, na.rm = TRUE))^2
  )
  expect_identical(out, ref)

  # fmt: skip
  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    mutate(
      a = sum(x, na.rm = TRUE)^2, b = x^sum(i, na.rm = TRUE), c = n()^2,
      d = lag(x)^2, e = row_number()^i, f = (x - min(x, na.rm = TRUE))^2,
      .by = g
    ) %>%
    collect()
  # fmt: skip
  ref <- dplyr::mutate(
    df,
    a = sum(x, na.rm = TRUE)^2, b = x^sum(i, na.rm = TRUE), c = n()^2,
    d = lag(x)^2, e = row_number()^i, f = (x - min(x, na.rm = TRUE))^2,
    .by = g
  )
  expect_identical(out, ref)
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
  expect_identical(out, dplyr::filter(df, x^2 > 3))

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    filter(x^i == 1, i^2 >= 0) %>%
    collect()
  expect_identical(out, dplyr::filter(df, x^i == 1, i^2 >= 0))

  out <- duckdb_tibble(!!!df, .prudence = "stingy") %>%
    arrange(desc(x^2), desc(i^3)) %>%
    collect()
  expect_identical(out, dplyr::arrange(df, desc(x^2), desc(i^3)))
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
  expect_error(mutate(duck, r = (x > 1)^2), "stingy")
  expect_error(mutate(duck, r = is.na(x)^2), "stingy")
  expect_error(mutate(duck, r = (d + 1)^2), "stingy")
  expect_error(summarise(duck, r = max(s)^2), "stingy")
  expect_error(summarise(duck, r = min(d)^2), "stingy")
  expect_error(summarise(duck, r = first(s)^2), "stingy")
})

test_that("`^` on a lavish frame agrees with dplyr if it falls back", {
  df <- tibble::tibble(
    x = c(1.5, NA, 3),
    s = c("1", "2", "3"),
    l = c(TRUE, FALSE, NA),
    f = factor(c("a", "b", "c"))
  )
  duck <- duckdb_tibble(!!!df, .prudence = "lavish")

  out <- collect(mutate(duck, a = l^2, b = x^l, c = (x > 1)^2, d = x^TRUE))
  ref <- dplyr::mutate(df, a = l^2, b = x^l, c = (x > 1)^2, d = x^TRUE)
  expect_identical(out, ref)

  expect_warning(out <- collect(mutate(duck, a = f^2)), "not meaningful")
  expect_identical(out$a, rep(NA, 3))

  expect_error(mutate(duck, a = s^2), "non-numeric argument")
  expect_error(dplyr::mutate(df, a = s^2), "non-numeric argument")
  expect_error(mutate(duck, a = x^"2"), "non-numeric argument")
})
