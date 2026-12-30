# Translation of dplyr::case_when(), compared with dplyr.
# The data and the expectations are defined in helper-case-when.R.

test_that("case_when() with a missing condition falls through to the next case", {
  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(a == 1 ~ 4, a == 2 ~ 5, .default = 6),
        r2 = case_when(a == 1 ~ 4, TRUE ~ 9),
        r3 = case_when(a == 1 ~ 4, i > 2 ~ 5, .default = 6),
        r4 = case_when(NA ~ 1, i > 2 ~ 3, .default = 2),
        r5 = case_when(l ~ "yes", !l ~ "no", is.na(l) ~ "missing"),
        r6 = case_when(a > 3 ~ 4, if_else(a == 2, NA, FALSE) ~ 5, .default = 6),
        r7 = case_when(l & a > 1 ~ 1, l | a > 1 ~ 3, .default = 2),
        r8 = case_when(s %in% c("x", NA) ~ 1, grepl("y", s) ~ 3, .default = 2)
      )
  })
})

test_that("case_when() without a default gives a missing value", {
  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(a == 1 ~ 4),
        r2 = case_when(a == 1 ~ 4, .default = NULL),
        r3 = case_when(a == 1 ~ 4, .default = NA),
        r4 = case_when(a == 1 ~ "one", a == 2 ~ "two"),
        r5 = case_when(FALSE ~ 1L, is.na(a) ~ 0L)
      )
  })
})

test_that("case_when() with an untyped NA takes the type of the other values", {
  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(a == 1 ~ "one", a == 2 ~ NA, .default = "other"),
        r2 = case_when(a == 1 ~ NA, a == 2 ~ "two"),
        r3 = case_when(a == 1 ~ "one", a == 2 ~ NA),
        r4 = case_when(a == 1 ~ NA, a == 2 ~ dt),
        r5 = case_when(a == 1 ~ NA, a == 2 ~ 1L, is.na(a) ~ NA, .default = 2L),
        r6 = case_when(a == 1 ~ NA_character_, .default = "x"),
        r7 = case_when(a == 1 ~ NA_real_),
        r8 = case_when(a == 1 ~ NA, .default = NA),
        r9 = case_when(a == 1 ~ l, .default = NA)
      )
  })
})

test_that("case_when() keeps the type that dplyr computes", {
  five <- 5
  word <- "word"
  day <- as.Date("2022-02-02")

  expect_translated(function(df) {
    df |>
      mutate(
        int = case_when(a == 1 ~ 1L, a == 2 ~ i, .default = 0L),
        dbl = case_when(a == 1 ~ 1, a == 2 ~ b, .default = five),
        int_dbl = case_when(a == 1 ~ 1L, a == 2 ~ 2.5),
        dbl_int = case_when(a == 1 ~ b, .default = i),
        lgl = case_when(a == 1 ~ l, a == 2 ~ FALSE),
        chr = case_when(a == 1 ~ s, a == 2 ~ "two", .default = word),
        date = case_when(a == 1 ~ dt, a == 2 ~ day),
        calls = case_when(a == 1 ~ i + 1, a == 2 ~ i * 2, .default = -i / 2L),
        nested = case_when(
          a == 1 ~ if_else(l, 1L, 2),
          .default = coalesce(i, 0L)
        )
      )
  })
})

test_that("case_when() with aggregates and window functions in mutate()", {
  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(a > mean(a, na.rm = TRUE) ~ "high", .default = "low"),
        r2 = case_when(lag(a) == 1 ~ "after one", .default = "no"),
        r3 = case_when(row_number() == 1L ~ 0L, .default = i),
        r4 = case_when(
          b > mean(b, na.rm = TRUE) ~ b,
          .default = median(b, na.rm = TRUE)
        )
      )
  })

  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(a > mean(a, na.rm = TRUE) ~ "high", .default = "low"),
        r2 = case_when(lag(a) == 1 ~ lag(a), .default = a),
        r3 = case_when(row_number() == 1L ~ 0L, .default = i),
        r4 = case_when(mean(a, na.rm = TRUE) > 2 ~ 1, a > 1 ~ 0),
        r5 = case_when(lead(s) == "y" ~ lead(s), .default = first(s)),
        .by = g
      )
  })
})

test_that("case_when() in summarise()", {
  expect_translated(function(df) {
    df |>
      summarise(
        r1 = sum(case_when(a > 1 ~ 4, .default = 6)),
        r2 = case_when(
          sum(b) > 2 ~ "big",
          is.na(sum(i)) ~ "na",
          .default = "small"
        ),
        r3 = case_when(n() > 2L ~ sd(b), .default = 0)
      )
  })

  expect_translated(function(df) {
    df |>
      summarise(
        r1 = sum(case_when(a > 1 ~ 4, .default = 6)),
        r2 = mean(case_when(a > 1 ~ b, i > 1 ~ 6)),
        r3 = case_when(
          sum(b) > 2 ~ "big",
          is.na(sum(i)) ~ "na",
          .default = "small"
        ),
        r4 = case_when(mean(a) > 2 ~ median(b), mean(b) > 0 ~ sd(b)),
        .by = g
      ) |>
      arrange(g)
  })
})

test_that("case_when() in filter()", {
  expect_translated(function(df) {
    df |>
      filter(case_when(a == 1 ~ TRUE, i > 2 ~ TRUE, .default = FALSE))
  })
  expect_translated(function(df) {
    df |>
      filter(case_when(a == 1 ~ TRUE, i > 2 ~ NA, .default = l))
  })
  expect_translated(function(df) {
    df |>
      filter(a > 1, case_when(a == 2 ~ "two", .default = "other") == "two")
  })
})

test_that("nested, qualified, and spliced case_when()", {
  cases <- rlang::exprs(a == 1 ~ 10, a == 2 ~ 20)

  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(
          a == 1 ~ "a",
          .default = case_when(i > 2 ~ "b", .default = "c")
        ),
        r2 = case_when(
          case_when(i > 2 ~ TRUE, a == 2 ~ NA) ~ "b",
          .default = "c"
        ),
        r3 = case_when(case_when(i > 2 ~ 1) > 0 ~ "b", .default = "c"),
        r4 = dplyr::case_when(a == 1 ~ 4, .default = 6),
        r5 = case_when(!!!cases),
        r6 = case_when(!!!cases, .default = 0),
        r7 = case_when(.data$a == 1 ~ .data$b, .default = .data$a)
      )
  })
})

test_that("case_when() on a column created in the same mutate()", {
  expect_translated(function(df) {
    df |>
      mutate(
        r = case_when(a >= 2 ~ 1, a < 2 ~ 2, .default = 0),
        a = case_when(r == 1 ~ "one", .default = "other")
      )
  })
})

test_that("case_when() on an empty data frame", {
  empty <- case_when_data()[0, ]

  expect_translated(data = empty, function(df) {
    df |>
      mutate(
        r1 = case_when(a == 1 ~ 4, a == 2 ~ 5, .default = 6),
        r2 = case_when(a == 1 ~ "a"),
        r3 = case_when(a == 1 ~ NA),
        r4 = case_when(a == 1 ~ i, .default = a),
        r5 = case_when(a == 1 ~ dt, .default = first(dt))
      )
  })
  expect_translated(data = empty, function(df) {
    df |>
      filter(case_when(a == 1 ~ TRUE, .default = FALSE))
  })
  expect_translated(data = empty, function(df) {
    df |>
      summarise(
        r1 = case_when(sum(b) > 2 ~ "big", .default = "small"),
        r2 = case_when(n() > 2L ~ 1L, .default = 0L)
      )
  })
})

test_that("case_when() with fewer than 100 cases", {
  cases <- rlang::parse_exprs(paste0("b == ", 1:98, " ~ ", 101:198, "L"))
  expect_translated(function(df) {
    df |>
      mutate(r = case_when(!!!cases))
  })

  cases <- rlang::parse_exprs(paste0("b == ", 1:99, " ~ ", 101:199, "L"))
  expect_not_translated(
    function(df) {
      df |>
        mutate(r = case_when(!!!cases))
    },
    "nested more than 100 levels deep"
  )
})

test_that("case_when() falls back for unsupported arguments", {
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ 4, .ptype = integer())),
    "case_when(.ptype = )` not supported"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ 4, .size = 6)),
    "case_when(.size = )` not supported"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ 4, .unmatched = "error")),
    "case_when(.unmatched = )` not supported"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ 4, .unmatched = "default")),
    "case_when(.unmatched = )` not supported"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ 4, x = a == 2 ~ 5)),
    "case_when(x = )` not supported"
  )
})

test_that("case_when() falls back if a case is not a two-sided formula", {
  expect_not_translated(
    function(df) mutate(df, r = case_when()),
    "needs at least one case"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(.default = 1)),
    "needs at least one case"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(~4)),
    "two-sided formulas"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ 4, 5)),
    "two-sided formulas"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ 4, NULL)),
    "two-sided formulas"
  )

  # A formula object is evaluated in its own environment, not in the data
  formulas <- list(b == 1 ~ 10, b == 2 ~ 20)
  expect_not_translated(
    function(df) mutate(df, r = case_when(!!!formulas)),
    "two-sided formulas"
  )
})

test_that("case_when() falls back if a condition is not known to be logical", {
  expect_not_translated(
    function(df) mutate(df, r = case_when(1 ~ 1, .default = 2)),
    "known to be logical"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a ~ 1, .default = 2)),
    "known to be logical"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(i ~ 1, .default = 2)),
    "known to be logical"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(s ~ 1, .default = 2)),
    "known to be logical"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a + 1 ~ 1, .default = 2)),
    "known to be logical"
  )
  # dplyr fails for a character operand, base R accepts numbers
  expect_not_translated(
    function(df) mutate(df, r = case_when(!s ~ 1, .default = 2)),
    "known to be logical"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(l & a ~ 1, .default = 2)),
    "known to be logical"
  )
})

test_that("case_when() falls back if the values have different types", {
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ "1", .default = 2)),
    "got character and numeric"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ "one", .default = 2)),
    "got character and numeric"
  )
  expect_not_translated(
    function(df) {
      mutate(df, r = case_when(a == 1 ~ dt, .default = "2020-01-01"))
    },
    "got Date and character"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ dt, .default = 1)),
    "got Date and numeric"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ l, .default = "x")),
    "got logical and character"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ TRUE, .default = 1L)),
    "got logical and integer"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ l, .default = b)),
    "got logical and numeric"
  )
  expect_not_translated(
    function(df) {
      mutate(df, r = case_when(a == 1 ~ "a", .default = if_else(l, 1, 2)))
    },
    "got character and numeric"
  )
})

test_that("case_when() falls back if the type of a value is not known", {
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ f, .default = f2)),
    "got unknown and unknown"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ f, .default = "u")),
    "got unknown and character"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ tm)),
    "got unknown"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(a == 1 ~ dt, .default = tm)),
    "got Date and unknown"
  )
  # Aggregates that differ between R and DuckDB for an empty or missing input
  expect_not_translated(
    function(df) {
      summarise(
        df,
        r = case_when(n() == 0L ~ max(a, na.rm = TRUE), .default = 1)
      )
    },
    "got unknown and numeric"
  )
  expect_not_translated(
    function(df) {
      summarise(df, r = case_when(n() == 0L ~ mean(a), .default = 1))
    },
    "got unknown and numeric"
  )
  expect_not_translated(
    function(df) {
      summarise(
        df,
        r = case_when(n() == 0L ~ sum(a, na.rm = TRUE), .default = 1)
      )
    },
    "got unknown and numeric"
  )
  # sum() and max() of integers are integer or double, depending on the data
  expect_not_translated(
    function(df) {
      mutate(df, r = case_when(a == 1 ~ sum(i, na.rm = TRUE), .default = 0L))
    },
    "got unknown and integer"
  )
  expect_not_translated(
    function(df) {
      mutate(df, r = case_when(a == 1 ~ max(i, na.rm = TRUE), .default = 0L))
    },
    "got unknown and integer"
  )
})

test_that("case_when() falls back if no condition depends on the data", {
  withr::local_options(lifecycle_verbosity = "quiet")

  expect_not_translated(
    function(df) mutate(df, r = case_when(TRUE ~ a)),
    "at least one condition depends on the data"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(TRUE ~ 1, .default = a)),
    "at least one condition depends on the data"
  )
  expect_not_translated(
    function(df) {
      mutate(df, r = case_when(mean(a, na.rm = TRUE) > 2 ~ a, .default = b))
    },
    "at least one condition depends on the data"
  )

  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(TRUE ~ 1),
        r2 = case_when(mean(a, na.rm = TRUE) > 2 ~ "high", .default = "low")
      )
  })
})

test_that("the reference of the case_when() tests is computed by dplyr", {
  # duckplyr compares NaN as DuckDB does, see vignette("limits")
  reference <- case_when_reference(
    function(df) mutate(df, r = a > 1, s = case_when(a > 1 ~ 1, .default = 0)),
    tibble::tibble(a = c(NaN, 2))
  )
  expect_identical(reference$r, c(NA, TRUE))
  expect_identical(reference$s, c(0, 1))
})

test_that("case_when() with a factor compared with a string", {
  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(f == "u" ~ 1, f != "v" ~ 2, .default = 0),
        r2 = case_when("v" == f ~ "v", (f) == "no level" ~ "none"),
        r3 = case_when(is.na(f) ~ 1L, f %in% c("u") ~ 2L, grepl("v", f) ~ 3L)
      )
  })

  level <- "u"
  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(f == level ~ 1, f != .env$level ~ 2, .default = 0),
        r2 = case_when(.data$f == "u" ~ 1, "v" != .data$f ~ 2, .default = 0)
      )
  })

  missing <- NA_character_
  expect_not_translated(
    function(df) mutate(df, r = case_when(f == missing ~ 1, .default = 0)),
    "a factor column can only be compared with a string"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(f == s ~ 1, .default = 0)),
    "a factor column can only be compared with a string"
  )
})

test_that("case_when() falls back for integer arithmetic that can overflow", {
  data <- case_when_data()
  data$i[[5]] <- .Machine$integer.max
  withr::local_options(warn = -1)

  expect_not_translated(
    data = data,
    function(df) mutate(df, r = case_when(a > 1 ~ i * 2L, .default = 0L)),
    "with `i * 2L`: integer arithmetic can overflow"
  )
  expect_not_translated(
    data = data,
    function(df) mutate(df, r = case_when(i + 1L > 0L ~ 1, .default = 0)),
    "with `i + 1L`: integer arithmetic can overflow"
  )
  expect_not_translated(
    data = data,
    function(df) mutate(df, r = case_when(is.na(i * 2L) ~ 1, .default = 0)),
    "with `i * 2L`: integer arithmetic can overflow"
  )
  expect_not_translated(
    data = data,
    function(df) {
      mutate(df, r = case_when(a > 1 ~ as.integer(i + 1L), .default = 0L))
    },
    "with `i + 1L`: integer arithmetic can overflow"
  )
  expect_not_translated(
    data = data,
    function(df) {
      mutate(
        df,
        r = case_when(a > 1 ~ if_else(i + 1L > 0L, 1, 2), .default = 0)
      )
    },
    "with `i + 1L`: integer arithmetic can overflow"
  )

  # The sum of integers is an integer in R
  expect_not_translated(
    data = data,
    function(df) {
      summarise(df, r = case_when(sum(i) + 1L > 2 ~ 1, .default = 0), .by = g)
    },
    "with `sum(i) + 1L`: integer arithmetic can overflow"
  )
  expect_not_translated(
    data = data,
    function(df) {
      mutate(
        df,
        r = case_when(is.na(sum(i, na.rm = TRUE) * 2L) ~ 1, a > 1 ~ 2),
        .by = g
      )
    },
    "integer arithmetic can overflow"
  )
  expect_not_translated(
    data = data,
    function(df) {
      summarise(df, r = case_when(sum(l) + 1L > 2 ~ 1, .default = 0))
    },
    "with `sum(l) + 1L`: integer arithmetic can overflow"
  )
  expect_not_translated(
    data = data,
    function(df) mutate(df, r = case_when(i + TRUE > 1 ~ 1, .default = 0)),
    "with `i + TRUE`: the operands are not known to be numbers"
  )

  expect_translated(data = data, function(df) {
    df |>
      mutate(r = case_when(i + 1 > 0 ~ i * 2, a > 1 ~ -i / 2L, .default = 0))
  })
})

test_that("case_when() falls back for comparisons that differ from dplyr", {
  day <- as.Date("2020-01-02")

  # dplyr fails for factors with different levels
  expect_not_translated(
    function(df) mutate(df, r = case_when(f == f2 ~ 1, .default = 2)),
    "a factor column can only be compared with a string"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when((f == f2) == TRUE ~ 1, .default = 0)),
    "a factor column can only be compared with a string"
  )
  # Strings are ordered by the locale in R
  expect_not_translated(
    function(df) mutate(df, r = case_when(s < "Y" ~ 1, .default = 0)),
    "strings are ordered differently"
  )
  expect_not_translated(
    function(df) {
      mutate(df, r = case_when(is.na(s) | s >= "y" ~ 1, .default = 0))
    },
    "strings are ordered differently"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(tm > tm ~ 1, .default = 0)),
    "not known to be comparable"
  )
  expect_not_translated(
    function(df) mutate(df, r = case_when(s == 1 ~ 1, .default = 0)),
    "not known to be comparable"
  )
  # as.integer() of a factor gives the codes in R
  expect_not_translated(
    function(df) {
      mutate(df, r = case_when(a > 1 ~ as.integer(f), .default = 0L))
    },
    "with `as.integer(f)`: only logical, numeric, and character input"
  )

  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(s == "x" ~ 1, s != "y" ~ 2, .default = 0),
        r2 = case_when(a > 1 ~ as.integer(b), l ~ as.integer(l), .default = 0L),
        r3 = case_when(dt > day ~ 1, .default = 0)
      )
  })
})

test_that("case_when() with aggregates and counts in comparisons", {
  data <- case_when_data()
  # A group that consists of missing values only
  data$a[data$g == 2L] <- NA
  data$i[data$g == 2L] <- NA
  data$l[data$g == 2L] <- NA

  for (input in list(case_when_data(), data, data[0, ])) {
    expect_translated(data = input, function(df) {
      df |>
        summarise(
          r1 = case_when(sum(l) > 1 ~ 1, sum(a > 1) > 2 ~ 2, .default = 0),
          r2 = case_when(
            max(l) == TRUE ~ 1,
            n_distinct(s) > 2 ~ 2,
            .default = 0
          ),
          r3 = case_when(nth(a, 2) > 1 ~ 1, sum(i) > 10L ~ 2, .default = 0),
          r4 = case_when(mean(i) > 2 ~ 1, min(i) < 2L ~ 2, max(b) >= 4 ~ 3),
          .by = g
        ) |>
        arrange(g)
    })
    expect_translated(data = input, function(df) {
      df |>
        summarise(
          r1 = case_when(sum(l) > 1 ~ 1, sum(a > 1) > 2 ~ 2, .default = 0),
          r2 = case_when(
            n_distinct(g) > 1 ~ 1,
            max(l) == TRUE ~ 2,
            .default = 0
          )
        )
    })
    expect_translated(data = input, function(df) {
      df |>
        mutate(
          r1 = case_when(lag(i, default = 0L) > 1 ~ 1, a > 1 ~ 2, .default = 0),
          r2 = case_when(sum(l, na.rm = TRUE) > 1 ~ 1, a > 1 ~ 2, .default = 0),
          r3 = case_when(round(i) > 1 ~ 1, lead(s, default = "x") == "x" ~ 2),
          .by = g
        )
    })
  }
})

test_that("case_when() with parts of a date-time in comparisons", {
  skip_if_not_installed("lubridate")

  expect_translated(function(df) {
    df |>
      mutate(
        r1 = case_when(lubridate::hour(tm) > 5 ~ 1, .default = 0),
        r2 = case_when(
          lubridate::second(tm) < 3 ~ 1,
          lubridate::minute(tm) == 0 ~ 2
        ),
        r3 = case_when(lubridate::wday(dt) == 1 ~ "Sunday", .default = "other")
      )
  })
})

test_that("case_when() falls back for any() and all()", {
  # They differ from R for empty input and for missing values
  expect_not_translated(
    function(df) summarise(df, r = case_when(is.na(all(l)) ~ 1, .default = 0)),
    "with `all(l)`: the result differs for empty input"
  )
  expect_not_translated(
    function(df) summarise(df, r = case_when(any(a > 3) ~ 1, .default = 0)),
    "with `any(a > 3)`: the result differs for empty input"
  )
})
