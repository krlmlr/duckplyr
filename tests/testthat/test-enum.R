test_that("ENUM columns are factors", {
  data <- enum_duckdb_tibble("stingy")

  expect_identical(levels(data$ord), c("lo", "mid", "hi"))
  expect_identical(levels(data$f2), c("c", "b", "a"))
  expect_identical(
    collect(data)$f2,
    factor(rep(c("b", "a", "c"), 8), levels = c("c", "b", "a"))
  )
})

test_that("filter() on ENUM columns agrees with dplyr without fallback", {
  data <- enum_duckdb_tibble("stingy")

  expect_same_as_dplyr(data, function(.x) filter(.x, ord == "mid"))
  expect_same_as_dplyr(data, function(.x) filter(.x, "mid" == ord))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord != "mid"))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord == "not a level"))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord != "not a level"))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord == NA_character_))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord == NA))
  expect_same_as_dplyr(data, function(.x) filter(.x, is.na(ord == NA)))
  expect_same_as_dplyr(data, function(.x) filter(.x, (ord) == "mid"))
  expect_same_as_dplyr(data, function(.x) filter(.x, ((ord)) != ("mid")))
  expect_same_as_dplyr(data, function(.x) filter(.x, .data$ord == "mid"))
  expect_same_as_dplyr(data, function(.x) {
    filter(.x, .data$ord %in% c("lo", NA))
  })
  expect_same_as_dplyr(data, function(.x) filter(.x, is.na(.data$ord)))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord %in% c("mid", "hi")))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord %in% c("mid", "zz")))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord %in% c("mid", NA)))
  expect_same_as_dplyr(data, function(.x) filter(.x, !(ord %in% "mid")))
  expect_same_as_dplyr(data, function(.x) filter(.x, is.na(ord)))
  expect_same_as_dplyr(data, function(.x) filter(.x, !is.na(ord), f2 == "a"))

  value <- "mid"
  values <- c("lo", "hi")
  expect_same_as_dplyr(data, function(.x) filter(.x, ord == value))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord %in% values))
})

test_that("other verbs on ENUM columns agree with dplyr without fallback", {
  data <- enum_duckdb_tibble("stingy")

  expect_same_as_dplyr(data, function(.x) count(.x, ord))
  expect_same_as_dplyr(data, function(.x) count(.x, f2, ord))
  expect_same_as_dplyr(data, function(.x) arrange(.x, ord, x))
  expect_same_as_dplyr(data, function(.x) arrange(.x, desc(f2), x))
  expect_same_as_dplyr(data, function(.x) arrange(distinct(.x, ord), ord))
  expect_same_as_dplyr(data, function(.x) {
    arrange(summarise(.x, n = n(), m = max(x), .by = f2), f2)
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(mutate(.x, n = n(), .by = f2), x)
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(mutate(.x, eq = f2 == "b", na = is.na(ord), copy = f2), x)
  })
  expect_same_as_dplyr(data, function(.x) select(.x, x, g = f2))
  expect_same_as_dplyr(data, function(.x) head(.x, 3))
  expect_same_as_dplyr(data, function(.x) arrange(filter(.x, x > 20), x))
  expect_same_as_dplyr(data, function(.x) {
    union_all(select(.x, f2), select(.x, f2))
  })
})

test_that("expressions on ENUM columns that differ from factors fall back", {
  data <- enum_duckdb_tibble("lavish")

  # Comparisons other than equality are missing with a warning for factors
  suppressWarnings({
    expect_same_as_dplyr(data, function(.x) filter(.x, ord < "mid"))
    expect_same_as_dplyr(data, function(.x) filter(.x, ord >= "lo"))
    expect_same_as_dplyr(data, function(.x) filter(.x, f2 < ord))
    expect_same_as_dplyr(data, function(.x) filter(.x, ord < s))
    expect_same_as_dplyr(data, function(.x) mutate(.x, lt = f2 < "b"))
  })
  expect_same_as_dplyr(data, function(.x) filter(.x, ord == s))
  expect_same_as_dplyr(data, function(.x) filter(.x, between(ord, "lo", "mid")))

  # Casts and functions
  expect_same_as_dplyr(data, function(.x) mutate(.x, i = as.integer(f2)))
  expect_same_as_dplyr(data, function(.x) mutate(.x, i = coalesce(ord, f2)))
  expect_same_as_dplyr(data, function(.x) mutate(.x, i = coalesce(ord, "lo")))
  expect_same_as_dplyr(data, function(.x) {
    mutate(.x, i = if_else(x > 2, f2, NA))
  })
  expect_same_as_dplyr(data, function(.x) mutate(.x, i = lag(f2)))
  expect_same_as_dplyr(data, function(.x) mutate(.x, i = .data[["f2"]] == "b"))
  expect_same_as_dplyr(data, function(.x) filter(.x, f2 %in% toupper("b")))
  expect_same_as_dplyr(data, function(.x) summarise(.x, m = first(f2)))
  expect_same_as_dplyr(data, function(.x) summarise(.x, m = n_distinct(ord)))

  # Errors in dplyr
  expect_error(filter(data, ord == f2), "level sets of factors are different")
  expect_error(summarise(data, m = min(f2)), "not meaningful for factors")
  expect_error(summarise(data, m = max(f2)), "not meaningful for factors")
})

test_that("expressions on ENUM columns that differ from factors fail for stingy frames", {
  data <- enum_duckdb_tibble("stingy")

  expect_error(filter(data, ord < "mid"), "of class <factor>")
  expect_error(filter(data, ord == f2), "of class <factor>")
  expect_error(filter(data, ord == s), "of class <factor>")
  expect_error(mutate(data, i = as.integer(f2)), "of class <factor>")
  expect_error(summarise(data, m = min(f2)), "of class <factor>")
  expect_error(
    summarise(data, m = sum(x), .by = s, n = n_distinct(f2)),
    "of class <factor>"
  )
})

test_that("joins on ENUM columns fall back", {
  data <- enum_duckdb_tibble("lavish")
  lookup_chr <- duckdb_tibble(ord = c("lo", "hi"), v = 1:2)
  lookup_enum <- read_sql_duckdb(
    "SELECT * FROM (VALUES ('lo'::ENUM('hi', 'lo'), 1), ('hi', 2)) t(ord, v)",
    prudence = "lavish"
  )

  expect_same_as_dplyr(data, function(.x) {
    arrange(inner_join(.x, lookup_chr, by = "ord"), x)
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(left_join(.x, lookup_enum, by = "ord"), x)
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(full_join(.x, lookup_enum, by = "ord"), x)
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(semi_join(.x, lookup_chr, by = join_by(f2 == ord)), x)
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(anti_join(.x, lookup_enum, by = "ord"), x)
  })

  # Same levels on both sides
  same <- select(filter(data, x %in% c(1, 3, 5, 30)), ord, f2, y = x)
  expect_same_as_dplyr(data, function(.x) {
    arrange(inner_join(.x, same, by = c("ord", "f2")), x, y)
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(
      left_join(.x, same, by = "ord", relationship = "many-to-many"),
      x,
      y
    )
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(full_join(.x, same, by = "f2", relationship = "many-to-many"), x, y)
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(anti_join(.x, same, by = "ord", na_matches = "never"), x)
  })
  expect_same_as_dplyr(data, function(.x) {
    arrange(semi_join(.x, same, by = join_by(ord, x == y)), x)
  })

  # Without fallback, such a join fails today when the prototype of the key is computed.
  # krlmlr/duckplyr#83 computes the prototype without the data, the join then runs in DuckDB:
  # replace by expect_same_as_dplyr() when this starts to fail.
  stingy_x <- enum_duckdb_tibble("stingy")
  stingy_y <- select(filter(stingy_x, x %in% c(1, 3, 5, 30)), ord, f2, y = x)
  expect_error(
    inner_join(stingy_x, stingy_y, by = c("ord", "f2")),
    "Materialization is disabled"
  )

  # Other columns can be factors
  expect_same_as_dplyr(data, function(.x) {
    arrange(
      inner_join(.x, duckdb_tibble(s = c("lo", "x"), v = 1:2), by = "s"),
      x
    )
  })

  stingy <- enum_duckdb_tibble("stingy")
  expect_error(
    inner_join(stingy, lookup_chr, by = "ord"),
    "Can't join on column `ord` of class <factor>"
  )
  expect_same_as_dplyr(stingy, function(.x) {
    arrange(
      inner_join(.x, duckdb_tibble(s = c("lo", "x"), v = 1:2), by = "s"),
      x
    )
  })
})

test_that("set operations on ENUM columns with different levels or types fall back", {
  # tests/testthat/setup.R sets DUCKPLYR_OUTPUT_ORDER, which composes
  # intersect(), setdiff() and symdiff() of joins: both variants are guarded
  for (output_order in c("TRUE", "FALSE")) {
    withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = output_order)

    data <- enum_duckdb_tibble("lavish")
    set_ops <- list(union_all, union, intersect, setdiff, symdiff)

    for (set_op in set_ops) {
      # Different levels
      expect_same_as_dplyr(data, function(.x) {
        arrange(set_op(select(.x, ord), select(.x, ord = f2)), ord)
      })
      # Factor and character, both ways
      expect_same_as_dplyr(data, function(.x) {
        arrange(set_op(select(.x, ord), select(.x, ord = s)), ord)
      })
      expect_same_as_dplyr(data, function(.x) {
        arrange(set_op(select(.x, ord = s), select(.x, ord)), ord)
      })
      # Same levels
      expect_same_as_dplyr(data, function(.x) {
        arrange(set_op(select(.x, ord), select(filter(.x, x < 2), ord)), ord)
      })
    }

    stingy <- enum_duckdb_tibble("stingy")
    for (set_op in set_ops) {
      expect_error(
        set_op(select(stingy, ord), select(stingy, ord = f2)),
        "of class <factor>"
      )
      expect_error(
        set_op(select(stingy, ord = s), select(stingy, ord)),
        "of class <factor>"
      )
    }
  }
})

test_that("set operations on ENUM columns with the same levels do not fall back", {
  # With DUCKPLYR_OUTPUT_ORDER, intersect(), setdiff() and symdiff() are composed of joins,
  # which need krlmlr/duckplyr#83 to run on stingy frames
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "FALSE")

  stingy <- enum_duckdb_tibble("stingy")
  for (set_op in list(union_all, union, intersect, setdiff, symdiff)) {
    expect_same_as_dplyr(stingy, function(.x) {
      arrange(set_op(select(.x, ord), select(filter(.x, x < 2), ord)), ord)
    })
  }
})

test_that("factor columns in R data frames are guarded like ENUM columns", {
  df <- tibble(
    f = factor(c("b", "a", "c", "b"), levels = c("c", "b", "a", "unused")),
    x = 1:4
  )

  stingy <- as_duckdb_tibble(df, prudence = "stingy")
  expect_same_as_dplyr(stingy, function(.x) filter(.x, f == "b"))
  expect_same_as_dplyr(stingy, function(.x) filter(.x, f %in% c("a", "c")))
  expect_same_as_dplyr(stingy, function(.x) filter(.x, x > 1))
  expect_same_as_dplyr(stingy, function(.x) count(.x, f))
  expect_same_as_dplyr(stingy, function(.x) arrange(.x, f, x))
  expect_error(filter(stingy, f < "b"), "of class <factor>")
  expect_error(mutate(stingy, i = as.integer(f)), "of class <factor>")

  # Nested quosures, no deprecation warning from walking them
  expect_no_warning(
    expect_same_as_dplyr(
      as_duckdb_tibble(df, prudence = "lavish"),
      function(.x) count(.x, f, wt = x)
    )
  )

  lavish <- as_duckdb_tibble(df, prudence = "lavish")
  suppressWarnings(
    expect_same_as_dplyr(lavish, function(.x) filter(.x, f < "b"))
  )
  expect_same_as_dplyr(lavish, function(.x) mutate(.x, i = as.integer(f)))
  expect_same_as_dplyr(lavish, function(.x) mutate(.x, i = paste(f, x)))
})

test_that("factor constants fall back", {
  value <- factor("a")

  lavish <- duckdb_tibble(s = c("a", "b"), x = 1:2)
  expect_same_as_dplyr(lavish, function(.x) mutate(.x, f = value))
  expect_same_as_dplyr(lavish, function(.x) mutate(.x, f = !!value))
  expect_same_as_dplyr(lavish, function(.x) mutate(.x, f = .env$value))
  expect_same_as_dplyr(lavish, function(.x) filter(.x, s == value))

  stingy <- duckdb_tibble(s = c("a", "b"), x = 1:2, .prudence = "stingy")
  expect_error(mutate(stingy, f = value), "constant of class <factor>")
  expect_error(filter(stingy, s == value), "constant of class <factor>")
})

test_that("factors with a missing level are not converted to relational", {
  df <- tibble(f = addNA(factor(c("b", "a", NA))), x = 1:3)

  expect_error(
    as_duckdb_tibble(df),
    "Factors with a missing value among the levels"
  )

  # Fallback
  out <- filter(as_duckplyr_df_impl(df), x > 1)
  expect_identical(as_tibble(out), filter(df, x > 1))
  expect_identical(levels(out$f), c("a", "b", NA))
})
