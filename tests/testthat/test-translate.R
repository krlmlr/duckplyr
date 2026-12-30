test_that("inline parens (3)", {
  df <- data.frame(a = 1, b = 2)
  expect_identical(
    rel_translate(quo((a) * (b)), df),
    rel_translate(quo((a * b)), df),
  )
})

test_that("call with named argument", {
  expect_snapshot(error = TRUE, {
    rel_translate(quo(c(1, b = 2)))
  })
})

test_that("a %in% b", {
  expect_snapshot(error = TRUE, {
    rel_translate(quo(a %in% b), data.frame(a = 1:3, b = 2:4))
  })
})

test_that("%in% translates to IN for comparable classes", {
  df <- data.frame(a = c(1, 2, NA), s = c("a", "b", NA))

  in_expr <- function(quo) {
    out <- rel_translate(quo, df)
    expect_s3_class(out, "relational_relexpr_function")
    expect_equal(out$name, "___coalesce")
    out$args[[1]]
  }

  expect_s3_class(in_expr(quo(a %in% c(1, 3))), "relational_relexpr_operator")
  expect_s3_class(in_expr(quo(a %in% 1:200)), "relational_relexpr_operator")
  expect_s3_class(in_expr(quo(s %in% letters)), "relational_relexpr_operator")
  expect_equal(in_expr(quo(a %in% c(1, 3, NA)))$op, "IN")
  expect_length(in_expr(quo(a %in% c(1, 3, NA)))$exprs, 3)

  # Different classes: comparison with R semantics, fails in DuckDB if not comparable
  expect_s3_class(
    in_expr(quo(a %in% c("1", "3"))),
    "relational_relexpr_function"
  )
  expect_s3_class(
    in_expr(quo((a + 1) %in% c(1, 3))),
    "relational_relexpr_function"
  )
  expect_snapshot(error = TRUE, {
    rel_translate(quo(a %in% as.character(1:101)), df)
  })
})

test_that("%in% never returns NA", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- data.frame(a = c(1, 2, NA), s = c("a", "b", NA), i = c(1L, 2L, NA))
  out <-
    duckdb_tibble(!!!df) |>
    mutate(
      in_num = a %in% c(1, 3),
      in_num_na = a %in% c(1, NA),
      in_na = a %in% NA_real_,
      in_empty = a %in% numeric(),
      in_long = a %in% 2:500,
      in_expr = (a + 1) %in% c(2, 4),
      in_chr = s %in% c("a", "c"),
      in_chr_na = s %in% c("a", NA),
      in_int = i %in% c(1.5, 2),
      not_in = !(a %in% c(1, 3))
    ) |>
    select(-a, -s, -i) |>
    collect()

  expect_equal(
    out,
    tibble(
      in_num = c(TRUE, FALSE, FALSE),
      in_num_na = c(TRUE, FALSE, TRUE),
      in_na = c(FALSE, FALSE, TRUE),
      in_empty = c(FALSE, FALSE, FALSE),
      in_long = c(FALSE, TRUE, FALSE),
      in_expr = c(TRUE, FALSE, FALSE),
      in_chr = c(TRUE, FALSE, FALSE),
      in_chr_na = c(TRUE, FALSE, TRUE),
      in_int = c(FALSE, TRUE, FALSE),
      not_in = c(FALSE, TRUE, TRUE)
    )
  )
})

test_that("%in% in filter() and summarise() with missing values", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- duckdb_tibble(a = c(1, 2, NA, 4))

  expect_equal(collect(filter(df, a %in% c(1, 3)))$a, 1)
  expect_equal(collect(filter(df, a %in% c(1, NA)))$a, c(1, NA))
  expect_equal(collect(filter(df, !(a %in% c(1, 2))))$a, c(NA, 4))
  expect_equal(nrow(filter(df, a %in% numeric())), 0)
  # DuckDB returns a double for the sum of a logical, dplyr an integer
  out <- collect(summarise(
    df,
    n = sum(a %in% c(1, 2)),
    n_na = sum(a %in% c(1, NA))
  ))
  expect_identical(out, tibble(n = 2, n_na = 2))
  expect_identical(
    collect(summarise(df, n = any(a %in% c(1, 2)), n_na = all(a %in% NA))),
    summarise(
      tibble(a = c(1, 2, NA, 4)),
      n = any(a %in% c(1, 2)),
      n_na = all(a %in% NA)
    )
  )
})

test_that("%in% translates to IN only up to the maximum number of values", {
  df <- data.frame(a = c(1, 2, NA))
  at_max <- seq_len(rel_translate_in_max_values)
  above_max <- seq_len(rel_translate_in_max_values + 1L)
  expect_equal(rel_translate_in_max_values, 1000L)

  out <- rel_translate(quo(a %in% at_max), df)
  expect_s3_class(out$args[[1]], "relational_relexpr_operator")
  expect_length(out$args[[1]]$exprs, rel_translate_in_max_values + 1L)
  # Missing values do not count
  expect_s3_class(
    rel_translate(quo(a %in% c(at_max, NA)), df)$args[[1]],
    "relational_relexpr_operator"
  )
  expect_snapshot(error = TRUE, {
    rel_translate(quo(a %in% above_max), df)
  })

  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "FALSE")
  data <- tibble(a = c(1, 1001, NA))

  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")
  expect_identical(
    collect(mutate(duckdb_tibble(!!!data), d = a %in% at_max)),
    mutate(data, d = a %in% at_max)
  )
  expect_error(
    mutate(duckdb_tibble(!!!data), d = a %in% above_max),
    "more than 1000 values"
  )
  # Duplicates do not count
  expect_identical(
    collect(mutate(duckdb_tibble(!!!data), d = a %in% c(at_max, 1, 1))),
    mutate(data, d = a %in% c(at_max, 1, 1))
  )

  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")
  expect_identical(
    collect(mutate(
      duckdb_tibble(!!!data, .prudence = "lavish"),
      d = a %in% above_max
    )),
    mutate(data, d = a %in% above_max)
  )
})

test_that("%in% with NaN in the values falls back", {
  df <- data.frame(a = c(1, 2, NA, NaN))
  expect_snapshot(error = TRUE, {
    rel_translate(quo(a %in% NaN), df)
    rel_translate(quo(a %in% c(1, NaN)), df)
    rel_translate(quo((a + 1) %in% c(1, NA, NaN)), df)
  })

  withr::local_envvar(
    DUCKPLYR_FORCE = "FALSE",
    DUCKPLYR_FALLBACK_INFO = "FALSE"
  )

  data <- tibble(a = c(1, 2, NA, NaN))
  out <-
    duckdb_tibble(!!!data, .prudence = "lavish") |>
    mutate(d = a %in% NaN, e = a %in% c(1, NaN), f = a %in% c(NA, NaN))
  expect_identical(
    collect(out),
    mutate(data, d = a %in% NaN, e = a %in% c(1, NaN), f = a %in% c(NA, NaN))
  )
  expect_identical(out$d, c(FALSE, FALSE, FALSE, TRUE))
  expect_identical(out$e, c(TRUE, FALSE, FALSE, TRUE))
})

test_that("%in% translates to IN only for known classes", {
  data <- tibble(
    d = as.difftime(c(60, 120, NA), units = "mins"),
    p = as.POSIXct(
      c("2024-01-01 00:00:00", "2024-01-02 00:00:00", NA),
      tz = "UTC"
    ),
    l = c(TRUE, FALSE, NA)
  )
  hours <- as.difftime(c(1, 120), units = "hours")
  times <- as.POSIXct("2024-01-02 00:00:00", tz = "UTC")

  # A difftime in minutes against a value in hours compares the numbers in R
  expect_snapshot(error = TRUE, {
    rel_translate(quo(d %in% hours), data)
  })
  expect_s3_class(
    rel_translate(quo(p %in% times), data)$args[[1]],
    "relational_relexpr_operator"
  )
  expect_s3_class(
    rel_translate(quo(l %in% TRUE), data)$args[[1]],
    "relational_relexpr_operator"
  )

  withr::local_envvar(
    DUCKPLYR_FORCE = "FALSE",
    DUCKPLYR_FALLBACK_INFO = "FALSE"
  )

  # No comparison of the result for the difftime:
  # the units of a difftime column change to seconds in a duckplyr frame,
  # which changes the result of `%in%` in R too.
  out <-
    duckdb_tibble(!!!data, .prudence = "lavish") |>
    mutate(in_p = p %in% times, in_l = l %in% TRUE)
  expect_identical(
    collect(out)[c("in_p", "in_l")],
    mutate(data, in_p = p %in% times, in_l = l %in% TRUE)[c("in_p", "in_l")]
  )
})

test_that("%in% with values of a different class falls back", {
  withr::local_envvar(
    DUCKPLYR_FORCE = "FALSE",
    DUCKPLYR_FALLBACK_INFO = "FALSE"
  )

  df <- duckdb_tibble(
    a = c(1, 2, NA),
    s = c("1", "x", NA),
    .prudence = "lavish"
  )

  expect_equal(mutate(df, d = a %in% c("1.0", "2"))$d, c(FALSE, TRUE, FALSE))
  expect_equal(mutate(df, d = s %in% 1:2)$d, c(TRUE, FALSE, FALSE))
})

test_that("comparison expression translated", {
  df <- data.frame(a = 1L, b = 2L, c = 3)
  expect_snapshot({
    show_relexpr(rel_translate(quo(a > 123L), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(quo(a > 123.0), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(quo(a == b), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(quo(a <= c), df))
  })
})

test_that("aggregation primitives", {
  df <- data.frame(a = 1L, b = TRUE)

  expect_snapshot({
    show_relexpr(rel_translate(expr(sum(a)), df))
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(sum(a, b)), df)
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(sum(a, na.rm = TRUE)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(sum(a, na.rm = FALSE)), df))
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(sum(a, na.rm = b)), df)
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(sum(a, na.rm = 1)), df)
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(sum(a)), df, need_window = TRUE)
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(min(a)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(min(a, na.rm = TRUE)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(max(a)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(max(a, na.rm = TRUE)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(any(a)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(any(a, na.rm = TRUE)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(all(a)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(all(a, na.rm = TRUE)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(mean(a)), df))
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(mean(a, b)), df)
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(mean(a, na.rm = TRUE)), df))
  })

  expect_snapshot({
    show_relexpr(rel_translate(expr(mean(a, na.rm = FALSE)), df))
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(mean(a, na.rm = b)), df)
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(mean(a, na.rm = 1)), df)
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(mean(a)), df, need_window = TRUE)
  })
})

test_that("anyNA() translation", {
  df <- data.frame(a = 1L, b = 1L)

  expect_snapshot({
    "anyNA() as aggregate"
    show_relexpr(rel_translate(expr(anyNA(a)), df))
  })

  expect_snapshot({
    "anyNA() as window function with partition"
    show_relexpr(rel_translate(
      expr(anyNA(a)),
      df,
      need_window = TRUE,
      partition = "b"
    ))
  })

  expect_true(attr(
    rel_translate(expr(anyNA(a)), df, need_window = TRUE),
    "has_window"
  ))

  expect_identical(
    rel_translate(expr(anyNA(x = a)), df),
    rel_translate(expr(anyNA(a)), df)
  )

  expect_snapshot(error = TRUE, {
    rel_translate(expr(anyNA(a, recursive = TRUE)), df)
  })

  expect_snapshot({
    "anyNA() for a double column also checks for NaN"
    show_relexpr(rel_translate(expr(anyNA(a)), data.frame(a = 1)))
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(anyNA(a + 1L)), df)
  })

  expect_snapshot(error = TRUE, {
    rel_translate(
      expr(anyNA(a)),
      data.frame(a = as.difftime(1, units = "secs"))
    )
  })
  expect_snapshot(error = TRUE, {
    rel_translate(expr(anyNA()), df)
  })
})

test_that("aggregation primitives with na.rm and window functions", {
  df <- data.frame(a = 1L, b = TRUE)

  expect_snapshot({
    "Test aggregation primitives with na.rm = TRUE in window functions"
    show_relexpr(rel_translate(
      expr(sum(a, na.rm = TRUE)),
      df,
      need_window = TRUE
    ))
  })

  expect_snapshot({
    show_relexpr(rel_translate(
      expr(min(a, na.rm = TRUE)),
      df,
      need_window = TRUE
    ))
  })

  expect_snapshot({
    show_relexpr(rel_translate(
      expr(max(a, na.rm = TRUE)),
      df,
      need_window = TRUE
    ))
  })

  expect_snapshot({
    show_relexpr(rel_translate(
      expr(mean(a, na.rm = TRUE)),
      df,
      need_window = TRUE
    ))
  })

  expect_snapshot(error = TRUE, {
    "Test error when na.rm = FALSE in window functions"
    rel_translate(expr(sum(a, na.rm = FALSE)), df, need_window = TRUE)
  })

  expect_snapshot(error = TRUE, {
    rel_translate(expr(mean(a, na.rm = FALSE)), df, need_window = TRUE)
  })
})

test_that("n() in window functions", {
  df <- data.frame(a = 1L, b = 1L)

  expect_snapshot({
    "n() as window function (no partition)"
    show_relexpr(rel_translate(expr(n()), df, need_window = TRUE))
  })

  expect_snapshot({
    "n() as window function with partition"
    show_relexpr(rel_translate(
      expr(n()),
      df,
      need_window = TRUE,
      partition = "b"
    ))
  })
})

test_that("rel_find_call() success paths", {
  env <- baseenv()

  expect_snapshot({
    "Success: Translate base function"
    rel_find_call(quote(mean), env)
  })

  expect_snapshot({
    "Success: Translate dplyr::n() function"
    "https://github.com/tidyverse/dplyr/pull/7046"
    rel_find_call(quote(n), env)
  })

  expect_snapshot({
    "Success: Translate DuckDB function with 'dd$' prefix"
    rel_find_call(quote(dd$ROW), env)
  })

  expect_snapshot({
    "Success: Translate stats function when stats is available"
    rel_find_call(quote(sd), new_environment(parent = asNamespace("stats")))
  })

  skip_if_not_installed("lubridate")

  expect_snapshot({
    "Success: Translate lubridate function"
    rel_find_call(quote(lubridate::wday), env)
  })

  expect_snapshot({
    "Success: Translate lubridate function when exported"
    rel_find_call(quote(wday), new_environment(list(wday = lubridate::wday)))
  })
})

test_that("rel_find_call() error paths", {
  env <- baseenv()

  expect_snapshot(error = TRUE, {
    "Error: Can't translate function with invalid '::' structure"
    rel_find_call(quote(pkg::""), env)
  })

  expect_snapshot(error = TRUE, {
    "Error: Can't translate function with invalid '::' components"
    rel_find_call(call("::", "pkg", 123), env, env)
  })

  expect_snapshot(error = TRUE, {
    "Error: No translation for unknown function"
    rel_find_call(quote(unknown_function), env)
  })

  expect_snapshot(error = TRUE, {
    "Error: No translation for unknown function from some package"
    rel_find_call(quote(somepkg::unknown_function), env)
  })

  expect_snapshot(error = TRUE, {
    "Error: Function not found in the environment"
    rel_find_call(quote(mean), new_environment())
  })

  expect_snapshot(error = TRUE, {
    "Error: Function does not map to the corresponding package"
    rel_find_call(quote(mean), new_environment(list(mean = stats::sd)))
  })
})

test_that("dd$ prefix", {
  out <- duckdb_tibble(a = "duckdb") |>
    mutate(b = dd$ascii(a))
  expect_equal(out, duckdb_tibble(a = "duckdb", b = 100L))
})

test_that("if_else with named arguments", {
  df <- data.frame(a = c(TRUE, FALSE, NA), b = 1:3, c = 4:6)

  # Named arguments should be normalized and work
  expect_identical(
    rel_translate(quo(if_else(a, true = b, false = c)), df),
    rel_translate(quo(if_else(a, b, c)), df)
  )

  # Arguments can be reordered using names
  expect_identical(
    rel_translate(quo(if_else(a, false = c, true = b)), df),
    rel_translate(quo(if_else(a, b, c)), df)
  )

  # condition argument can be named
  expect_identical(
    rel_translate(quo(if_else(condition = a, true = b, false = c)), df),
    rel_translate(quo(if_else(a, b, c)), df)
  )

  # missing= argument is not supported
  expect_snapshot(error = TRUE, {
    rel_translate(quo(if_else(a, true = b, false = c, missing = NA)), df)
  })

  # ptype= argument is not supported
  expect_snapshot(error = TRUE, {
    rel_translate(quo(if_else(a, true = b, false = c, ptype = integer())), df)
  })
})

test_that("aggregation functions with named arguments", {
  df <- data.frame(a = 1:3, b = c(TRUE, FALSE, TRUE))

  # sum with named na.rm reordered
  expect_identical(
    rel_translate(expr(sum(na.rm = TRUE, a)), df),
    rel_translate(expr(sum(a, na.rm = TRUE)), df)
  )

  # mean with named x
  expect_identical(
    rel_translate(expr(mean(x = a)), df),
    rel_translate(expr(mean(a)), df)
  )

  # mean with reordered named arguments
  expect_identical(
    rel_translate(expr(mean(na.rm = TRUE, x = a)), df),
    rel_translate(expr(mean(a, na.rm = TRUE)), df)
  )

  # sd with named arguments
  expect_identical(
    rel_translate(quo(sd(x = a, na.rm = TRUE)), df),
    rel_translate(quo(sd(a, na.rm = TRUE)), df)
  )

  # sd with reordered named arguments
  expect_identical(
    rel_translate(quo(sd(na.rm = TRUE, x = a)), df),
    rel_translate(quo(sd(a, na.rm = TRUE)), df)
  )

  # median with named arguments
  expect_identical(
    rel_translate(quo(median(x = a, na.rm = TRUE)), df),
    rel_translate(quo(median(a, na.rm = TRUE)), df)
  )

  # min/max with named na.rm reordered
  expect_identical(
    rel_translate(expr(min(na.rm = TRUE, a)), df),
    rel_translate(expr(min(a, na.rm = TRUE)), df)
  )

  expect_identical(
    rel_translate(expr(max(na.rm = TRUE, a)), df),
    rel_translate(expr(max(a, na.rm = TRUE)), df)
  )

  # any/all with named na.rm reordered
  expect_identical(
    rel_translate(expr(any(na.rm = TRUE, b)), df),
    rel_translate(expr(any(b, na.rm = TRUE)), df)
  )

  expect_identical(
    rel_translate(expr(all(na.rm = TRUE, b)), df),
    rel_translate(expr(all(b, na.rm = TRUE)), df)
  )

  # n_distinct with named na.rm
  expect_identical(
    rel_translate(quo(n_distinct(na.rm = TRUE, a)), df),
    rel_translate(quo(n_distinct(a, na.rm = TRUE)), df)
  )
})

test_that("grepl/sub/gsub with named arguments", {
  df <- data.frame(a = "hello world")

  # grepl with named arguments
  expect_identical(
    rel_translate(quo(grepl(pattern = "hello", x = a)), df),
    rel_translate(quo(grepl("hello", a)), df)
  )

  # grepl with reordered named arguments
  expect_identical(
    rel_translate(quo(grepl(x = a, pattern = "hello")), df),
    rel_translate(quo(grepl("hello", a)), df)
  )

  # sub with named arguments
  expect_identical(
    rel_translate(quo(sub(pattern = "hello", replacement = "bye", x = a)), df),
    rel_translate(quo(sub("hello", "bye", a)), df)
  )

  # sub with reordered named arguments
  expect_identical(
    rel_translate(quo(sub(x = a, replacement = "bye", pattern = "hello")), df),
    rel_translate(quo(sub("hello", "bye", a)), df)
  )

  # gsub with named arguments
  expect_identical(
    rel_translate(quo(gsub(pattern = "l", replacement = "r", x = a)), df),
    rel_translate(quo(gsub("l", "r", a)), df)
  )

  # gsub with reordered named arguments
  expect_identical(
    rel_translate(quo(gsub(x = a, pattern = "l", replacement = "r")), df),
    rel_translate(quo(gsub("l", "r", a)), df)
  )
})

test_that("lag/lead with named arguments", {
  df <- data.frame(a = 1:5)

  # lag with named x
  expect_identical(
    rel_translate(quo(lag(x = a)), df, need_window = TRUE),
    rel_translate(quo(lag(a)), df, need_window = TRUE)
  )

  # lag with named n
  expect_identical(
    rel_translate(quo(lag(a, n = 2L)), df, need_window = TRUE),
    rel_translate(quo(lag(a, 2L)), df, need_window = TRUE)
  )

  # lead with named x
  expect_identical(
    rel_translate(quo(lead(x = a)), df, need_window = TRUE),
    rel_translate(quo(lead(a)), df, need_window = TRUE)
  )

  # lead with named n
  expect_identical(
    rel_translate(quo(lead(a, n = 3L)), df, need_window = TRUE),
    rel_translate(quo(lead(a, 3L)), df, need_window = TRUE)
  )
})

test_that("strftime with named arguments", {
  df <- data.frame(a = as.Date("2024-01-01"))

  # strftime with reordered named arguments
  expect_identical(
    rel_translate(quo(strftime(format = "%Y", x = a)), df),
    rel_translate(quo(strftime(a, "%Y")), df)
  )
})

test_that("coalesce with two arguments works", {
  df <- data.frame(a = c(1, NA), b = c(NA, 2))

  # coalesce uses positional args (via ...) and translates correctly
  expect_snapshot({
    show_relexpr(rel_translate(quo(coalesce(a, b)), df))
  })
})

test_that("min_rank() and dense_rank() match dplyr with ties and missing values", {
  g <- c(1L, 1L, 1L, 2L, 2L, 2L, 2L)
  dfs <- list(
    integer = tibble(a = c(3L, 1L, NA, 2L, 1L, NA, 3L), g = g),
    double = tibble(a = c(3, 1, NA, 2, 1, NaN, 3), g = g),
    character = tibble(a = c("b", "a", NA, "B", "a", "c", "b"), g = g),
    non_ascii = tibble(
      a = c("\u00e4", "z", "", "\u00e9", "\U0001f986", NA, "z"),
      g = g
    ),
    logical = tibble(a = c(TRUE, NA, FALSE, TRUE, FALSE, NA, TRUE), g = g),
    factor = tibble(
      a = factor(
        c("b", "a", NA, "c", "a", "c", "b"),
        levels = c("c", "b", "a")
      ),
      g = g
    ),
    empty = tibble(a = integer(), g = integer())
  )

  for (name in names(dfs)) {
    df <- dfs[[name]]
    stingy <- as_duckdb_tibble(df, prudence = "stingy")

    expect_identical(
      stingy |>
        mutate(r = min_rank(a), d = dense_rank(a), e = min_rank(x = a) + 1L) |>
        collect(),
      df |>
        dplyr::mutate(r = min_rank(a), d = dense_rank(a), e = min_rank(a) + 1L),
      info = name
    )

    expect_identical(
      stingy |>
        mutate(r = min_rank(a), d = dplyr::dense_rank(a), .by = g) |>
        collect(),
      df |>
        dplyr::mutate(r = min_rank(a), d = dense_rank(a), .by = g),
      info = paste(name, "by")
    )
  }
})

test_that("min_rank() and dense_rank() translate to window functions", {
  df <- data.frame(a = c(1, NA), b = 1:2)

  # if_else(is.na(b), NA, as.integer(dense_rank() OVER (PARTITION BY a ORDER BY b)))
  out <- rel_translate(
    quo(dense_rank(b)),
    df,
    need_window = TRUE,
    partition = "a"
  )
  expect_true(attr(out, "has_window"))
  expect_identical(attr(out, "used"), "b")
  expect_identical(out$name, "if_else")
  expect_identical(
    out$args[[1]],
    relexpr_function("is.na", list(relexpr_reference("b")))
  )

  window <- out$args[[3]]$args[[1]]
  expect_s3_class(window, "relational_relexpr_window")
  expect_identical(window$expr, relexpr_function("dense_rank", list()))
  expect_identical(window$partitions, list(relexpr_reference("a")))
  expect_identical(window$order_bys, list(relexpr_reference("b")))

  # min_rank() maps to rank(), NaN is checked for bare doubles only
  out <- rel_translate(quo(min_rank(a)), df, need_window = TRUE)
  expect_identical(out$args[[1]]$name, "|")
  expect_identical(out$args[[3]]$args[[1]]$expr$name, "rank")
})

test_that("min_rank() and dense_rank() fail for unsupported input", {
  df <- data.frame(a = 1:3)
  b <- 3:1

  expect_snapshot(error = TRUE, {
    "Outside of mutate()"
    rel_translate(quo(min_rank(a)), df)
  })
  expect_snapshot(error = TRUE, {
    "Not a column"
    rel_translate(quo(min_rank(b)), df, need_window = TRUE)
  })
  expect_snapshot(error = TRUE, {
    "Expression"
    rel_translate(quo(dense_rank(a + 1L)), df, need_window = TRUE)
  })
  expect_snapshot(error = TRUE, {
    "Descending"
    rel_translate(quo(dense_rank(desc(a))), df, need_window = TRUE)
  })
  expect_snapshot(error = TRUE, {
    "Classed doubles can hold NaN that DuckDB does not see as missing"
    df_date <- data.frame(a = as.Date("2024-01-01") + c(1, NaN))
    rel_translate(quo(min_rank(a)), df_date, need_window = TRUE)
  })
  expect_snapshot(error = TRUE, {
    df_difftime <- data.frame(a = as.difftime(c(1, NaN), units = "secs"))
    rel_translate(quo(dense_rank(a)), df_difftime, need_window = TRUE)
  })
  expect_snapshot(error = TRUE, {
    "No argument"
    rel_translate(quo(min_rank()), df, need_window = TRUE)
  })

  stingy <- duckdb_tibble(a = 1:3, .prudence = "stingy")
  expect_error(mutate(stingy, r = min_rank(desc(a))), "column name")
  expect_error(summarise(stingy, r = min_rank(a)), "window function")
  expect_error(transmute(stingy, r = min_rank(a)), "window function")
})

test_that("%in% with a list or with NA on the comparison path falls back", {
  df <- data.frame(a = c(1, 2, NA, NaN), i = c(1L, 2L, NA, 4L))
  expect_snapshot(error = TRUE, {
    rel_translate(quo(a %in% list(1, NaN)), df)
    rel_translate(quo((a + 1) %in% c(2, NA)), df)
    rel_translate(quo(.data$a %in% c(1, NA)), df)
  })
  # No `NaN` in an integer column
  expect_s3_class(
    rel_translate(quo(i %in% c("1", NA)), df),
    "relational_relexpr_function"
  )
  # Only `NA`, also for a difftime
  expect_equal(
    rel_translate(quo(a %in% as.difftime(NA_real_, units = "secs")), df)$name,
    "___is_null"
  )
  # A constant on the left-hand side
  expect_s3_class(
    rel_translate(quo(1 %in% 1:101), df)$args[[1]],
    "relational_relexpr_operator"
  )

  withr::local_envvar(
    DUCKPLYR_FORCE = "FALSE",
    DUCKPLYR_FALLBACK_INFO = "FALSE"
  )

  data <- tibble(a = c(1, 2, NA, NaN))
  out <-
    duckdb_tibble(!!!data, .prudence = "lavish") |>
    mutate(
      in_list = a %in% list(1, NaN),
      in_expr = (a + 1) %in% c(2, NA),
      in_data = .data$a %in% c(1, NA),
      in_col = a %in% c(1, NA),
      in_const = 1 %in% 1:101
    )
  expect_identical(
    collect(out),
    mutate(
      data,
      in_list = a %in% list(1, NaN),
      in_expr = (a + 1) %in% c(2, NA),
      in_data = .data$a %in% c(1, NA),
      in_col = a %in% c(1, NA),
      in_const = 1 %in% 1:101
    )
  )
  expect_identical(out$in_expr, c(TRUE, FALSE, TRUE, FALSE))
})

test_that("%in% with numbers, factors and other classes matches dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "FALSE")

  data <- tibble(
    i = c(1L, 2L, NA, .Machine$integer.max),
    f = factor(c("a", "b", NA, "d")),
    d = as.Date("2024-01-01") + c(0, 1, NA, 3)
  )
  other <- factor(c("b", "q", "d"), levels = c("q", "d", "b"))
  beyond <- c(2, .Machine$integer.max, .Machine$integer.max + 1, -2^40)

  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")
  expect_identical(
    duckdb_tibble(!!!data) |>
      mutate(
        in_frac = i %in% c(1.5, 2, 2.5),
        in_beyond = i %in% beyond,
        in_factor = f %in% other
      ) |>
      collect(),
    data |>
      mutate(
        in_frac = i %in% c(1.5, 2, 2.5),
        in_beyond = i %in% beyond,
        in_factor = f %in% other
      )
  )

  # A class that is not listed for `IN`, with more than 100 values
  dates <- as.character(as.Date("2024-01-02") + 0:100)
  expect_snapshot(error = TRUE, {
    rel_translate(quo(d %in% dates), data)
  })
  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")
  expect_identical(
    collect(mutate(
      duckdb_tibble(!!!data, .prudence = "lavish"),
      in_d = d %in% dates
    )),
    mutate(data, in_d = d %in% dates)
  )
})

test_that("is.na() is TRUE for NaN, like in R", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- tibble(
    dbl = c(1, NA, NaN),
    int = c(1L, NA, 3L),
    chr = c("NaN", NA, "nan"),
    lgl = c(TRUE, NA, FALSE),
    date = as.Date("2024-01-01") + c(0, NA, 2),
    time = as.POSIXct("2024-01-01", tz = "UTC") + c(0, NA, 2)
  )

  out <-
    as_duckdb_tibble(df) %>%
    mutate(
      across(everything(), is.na, .names = "{.col}_na"),
      expr_na = is.na(dbl + 1),
      in_na = dbl %in% NA
    ) %>%
    collect()

  expect_identical(
    out,
    df %>%
      mutate(
        across(everything(), is.na, .names = "{.col}_na"),
        expr_na = is.na(dbl + 1),
        in_na = dbl %in% NA
      )
  )

  expect_identical(
    as_duckdb_tibble(df) %>% filter(!is.na(dbl)) %>% collect(),
    df %>% filter(!is.na(dbl))
  )
  expect_identical(
    as_duckdb_tibble(df) %>% filter(is.na(dbl)) %>% collect(),
    df %>% filter(is.na(dbl))
  )
})
