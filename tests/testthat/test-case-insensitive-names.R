test_that("joins fall back if the result has names that differ only by case", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "FALSE")

  x <- tibble(id = c(1L, 2L, NA, 2L), value = c("a", NA, "c", "d"))
  y <- tibble(id = c(2L, NA, 3L, 2L), VALUE = c(1.5, 2.5, NA, 4.5))

  joins <- list(
    left_join = left_join,
    right_join = right_join,
    inner_join = inner_join,
    full_join = full_join
  )

  for (name in names(joins)) {
    join <- joins[[name]]
    expected <- join(
      x,
      y,
      by = "id",
      na_matches = "na",
      relationship = "many-to-many"
    )

    # Default prudence: fallback, identical to dplyr
    out <- join(
      as_duckdb_tibble(x),
      as_duckdb_tibble(y),
      by = "id",
      na_matches = "na",
      relationship = "many-to-many"
    )
    expect_identical(collect(out), expected, info = name)

    # Stingy: error
    expect_error(
      join(
        as_duckdb_tibble(x, prudence = "stingy"),
        as_duckdb_tibble(y, prudence = "stingy"),
        by = "id",
        na_matches = "na",
        relationship = "many-to-many"
      ),
      "case-insensitive",
      info = name
    )
  }
})

test_that("the fallback result of a join with names that differ only by case can be used further", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "FALSE")

  x <- tibble(id = 1:3, value = letters[1:3])
  y <- tibble(id = 1:3, VALUE = LETTERS[1:3])
  expected <- left_join(x, y, by = "id")

  out <- left_join(as_duckdb_tibble(x), as_duckdb_tibble(y), by = "id")

  expect_identical(collect(filter(out, id > 1L)), filter(expected, id > 1L))
  expect_identical(collect(select(out, id, VALUE)), select(expected, id, VALUE))
  expect_identical(
    collect(mutate(out, z = paste0(value, VALUE))),
    mutate(expected, z = paste0(value, VALUE))
  )
  expect_output(print(out), "VALUE")
})

test_that("joins are translated if only a dropped key of `y` clashes by case", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(
    id = c(1L, 2L, NA, 2L, 4L),
    a = c(1.5, NA, 2.5, 3.5, 4.5),
    d = as.Date("2024-01-01") + 0:4
  )
  y <- tibble(
    ID = c(2L, NA, 3L, 2L, 1L),
    b = c("p", "q", NA, "s", "t"),
    l = c(TRUE, NA, FALSE, TRUE, FALSE)
  )

  joins <- list(
    left_join = left_join,
    right_join = right_join,
    inner_join = inner_join,
    full_join = full_join
  )

  for (name in names(joins)) {
    join <- joins[[name]]
    for (na_matches in c("na", "never")) {
      out <- join(
        as_duckdb_tibble(x, prudence = "stingy"),
        as_duckdb_tibble(y, prudence = "stingy"),
        by = c(id = "ID"),
        na_matches = na_matches,
        relationship = "many-to-many"
      )
      expected <- join(
        x,
        y,
        by = c(id = "ID"),
        na_matches = na_matches,
        relationship = "many-to-many"
      )
      expect_identical(collect(out), expected, info = paste(name, na_matches))
    }

    # Empty input
    out <- join(
      as_duckdb_tibble(x[0, ], prudence = "stingy"),
      as_duckdb_tibble(y, prudence = "stingy"),
      by = c(id = "ID")
    )
    expect_identical(
      collect(out),
      join(x[0, ], y, by = c(id = "ID")),
      info = name
    )

    out <- join(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y[0, ], prudence = "stingy"),
      by = c(id = "ID")
    )
    expect_identical(
      collect(out),
      join(x, y[0, ], by = c(id = "ID")),
      info = name
    )
  }
})

test_that("joins fall back if `keep = TRUE` retains keys that differ only by case", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "FALSE")

  x <- tibble(id = c(1L, 2L, NA), a = c(1.5, NA, 2.5))
  y <- tibble(ID = c(2L, NA, 3L), b = c("p", "q", NA))

  out <- left_join(
    as_duckdb_tibble(x),
    as_duckdb_tibble(y),
    by = c(id = "ID"),
    keep = TRUE
  )
  expect_identical(
    collect(out),
    left_join(x, y, by = c(id = "ID"), keep = TRUE)
  )

  expect_error(
    left_join(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y, prudence = "stingy"),
      by = c(id = "ID"),
      keep = TRUE
    ),
    "case-insensitive"
  )
})

test_that("semi and anti joins are translated if names differ only by case", {
  x <- tibble(id = c(1L, 2L, NA, 2L), value = c("a", NA, "c", "d"))
  y <- tibble(ID = c(2L, NA, 3L), VALUE = c(1.5, 2.5, NA))

  for (na_matches in c("na", "never")) {
    out <- semi_join(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y, prudence = "stingy"),
      by = c(id = "ID"),
      na_matches = na_matches
    )
    expect_identical(
      collect(out),
      semi_join(x, y, by = c(id = "ID"), na_matches = na_matches)
    )

    out <- anti_join(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y, prudence = "stingy"),
      by = c(id = "ID"),
      na_matches = na_matches
    )
    expect_identical(
      collect(out),
      anti_join(x, y, by = c(id = "ID"), na_matches = na_matches)
    )
  }
})

test_that("other verbs fall back if the result has names that differ only by case", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "FALSE")

  df <- tibble(value = c(1, NA, 3), other = c("a", "b", NA))

  expect_identical(
    collect(mutate(as_duckdb_tibble(df), VALUE = value + 1)),
    mutate(df, VALUE = value + 1)
  )
  expect_identical(
    collect(rename(as_duckdb_tibble(df), VALUE = other)),
    rename(df, VALUE = other)
  )
  expect_identical(
    collect(summarise(as_duckdb_tibble(df), n = n(), N = n() + 1L)),
    summarise(df, n = n(), N = n() + 1L)
  )

  expect_error(
    mutate(as_duckdb_tibble(df, prudence = "stingy"), VALUE = value + 1),
    "case-insensitive"
  )
  expect_error(
    rename(as_duckdb_tibble(df, prudence = "stingy"), VALUE = other),
    "case-insensitive"
  )
  expect_error(
    summarise(as_duckdb_tibble(df, prudence = "stingy"), n = n(), N = n() + 1L),
    "case-insensitive"
  )
})

test_that("creating a duckplyr frame with names that differ only by case fails with a clear error", {
  expect_snapshot(error = TRUE, {
    duckdb_tibble(value = 1, VALUE = 2)
    as_duckdb_tibble(tibble(value = 1, VALUE = 2, Value = 3))
    as_duckdb_tibble(tibble(value = 1, VALUE = 2), prudence = "stingy")
  })
})

test_that("verbs on a plain data frame with names that differ only by case still fall back", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "TRUE")

  df <- tibble(value = c(1, 2), VALUE = c(3, 4))
  class(df) <- c("duckplyr_df", class(df))

  expect_snapshot({
    out <- filter(df, value > 1)
  })
  expect_identical(
    as_tibble(out),
    tibble(value = 2, VALUE = 4)
  )
})

test_that("the fallback log does not contain the clashing column names", {
  # `R CMD check` can set `_R_CHECK_THINGS_IN_OTHER_DIRS_`, which turns off logging.
  # Logging is safe here, the log goes to a temporary directory.
  withr::local_envvar(c(
    "_R_CHECK_THINGS_IN_OTHER_DIRS_" = "",
    "DUCKPLYR_FALLBACK_INFO" = "FALSE",
    "DUCKPLYR_FALLBACK_COLLECT" = "1",
    "DUCKPLYR_FALLBACK_VERBOSE" = "TRUE",
    "DUCKPLYR_FALLBACK_LOG_DIR" = withr::local_tempdir()
  ))

  x <- duckdb_tibble(id = 1:3, secret = letters[1:3])
  y <- duckdb_tibble(id = 1:3, SECRET = LETTERS[1:3])

  messages <- character()
  withCallingHandlers(
    {
      out <- left_join(x, y, by = "id")
      out <- filter(out, id > 1L)
    },
    message = function(cnd) {
      messages <<- c(messages, conditionMessage(cnd))
      invokeRestart("muffleMessage")
    }
  )

  expect_length(messages, 2)
  expect_no_match(messages, "secret", ignore.case = TRUE)
})

test_that("joins with `keep = FALSE`, several keys, or a non-key of `x` clashing with a dropped key of `y` are translated", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(
    id = c(1L, 2L, NA, 2L, 4L),
    grp = c("u", "v", "v", NA, "u"),
    KEY = c(1.5, NA, 2.5, 3.5, 4.5)
  )
  y <- tibble(
    ID = c(2L, NA, 3L, 2L, 1L),
    GRP = c("v", "v", "u", NA, "u"),
    key = c(2L, NA, 3L, 2L, 4L),
    b = c(TRUE, NA, FALSE, TRUE, FALSE)
  )

  joins <- list(
    left_join = left_join,
    right_join = right_join,
    inner_join = inner_join,
    full_join = full_join
  )

  for (name in names(joins)) {
    join <- joins[[name]]

    # `keep = FALSE`
    out <- join(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(select(y, ID, b), prudence = "stingy"),
      by = c(id = "ID"),
      keep = FALSE,
      relationship = "many-to-many"
    )
    expect_identical(
      collect(out),
      join(
        x,
        select(y, ID, b),
        by = c(id = "ID"),
        keep = FALSE,
        relationship = "many-to-many"
      ),
      info = name
    )

    # Several keys
    out <- join(
      as_duckdb_tibble(select(x, id, grp), prudence = "stingy"),
      as_duckdb_tibble(select(y, ID, GRP, b), prudence = "stingy"),
      by = c(id = "ID", grp = "GRP"),
      relationship = "many-to-many"
    )
    expect_identical(
      collect(out),
      join(
        select(x, id, grp),
        select(y, ID, GRP, b),
        by = c(id = "ID", grp = "GRP"),
        relationship = "many-to-many"
      ),
      info = name
    )

    # The dropped key `key` of `y` clashes with the non-key `KEY` of `x`
    out <- join(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(select(y, key, b), prudence = "stingy"),
      by = c(id = "key"),
      relationship = "many-to-many"
    )
    expect_identical(
      collect(out),
      join(
        x,
        select(y, key, b),
        by = c(id = "key"),
        relationship = "many-to-many"
      ),
      info = name
    )
  }
})

test_that("inequality joins fall back if the keys differ only by case", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = "FALSE")

  x <- tibble(id = c(1L, 2L, NA), a = c(1.5, NA, 2.5))
  y <- tibble(ID = c(2L, NA, 3L), b = c("p", "q", NA))

  out <- left_join(
    as_duckdb_tibble(x),
    as_duckdb_tibble(y),
    by = join_by(id >= ID)
  )
  expect_identical(collect(out), left_join(x, y, by = join_by(id >= ID)))

  expect_error(
    left_join(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y, prudence = "stingy"),
      by = join_by(id >= ID)
    ),
    "case-insensitive"
  )
})

test_that("names that differ only by the case of non-ASCII letters are translated", {
  # Symbols with non-ASCII names need a UTF-8 locale
  skip_if_not(l10n_info()[["UTF-8"]])

  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  pairs <- list(
    c("\u00e9", "\u00c9"),
    c("\u00fc", "\u00dc"),
    c("\u044f", "\u042f"),
    c("\u03c3", "\u03a3"),
    c("i", "\u0130"),
    c("\u0131", "I")
  )

  for (pair in pairs) {
    lower <- pair[[1]]
    upper <- pair[[2]]

    df <- set_names(tibble(c(1, 5, NA), c(2, 0, 7)), c(lower, upper))
    duck <- as_duckdb_tibble(df, prudence = "stingy")

    expect_identical(collect(duck), df, info = lower)
    expect_identical(
      collect(arrange(filter(duck, !!sym(upper) < 5), !!sym(upper))),
      arrange(filter(df, !!sym(upper) < 5), !!sym(upper)),
      info = lower
    )
    expect_identical(
      collect(arrange(filter(duck, !!sym(lower) < 5), desc(!!sym(lower)))),
      arrange(filter(df, !!sym(lower) < 5), desc(!!sym(lower))),
      info = lower
    )
    expect_identical(
      collect(select(duck, !!sym(upper))),
      select(df, !!sym(upper)),
      info = lower
    )
    expect_identical(
      collect(select(duck, !!sym(lower))),
      select(df, !!sym(lower)),
      info = lower
    )
    expect_identical(
      collect(select(duck, !!sym(upper), !!sym(lower))),
      select(df, !!sym(upper), !!sym(lower)),
      info = lower
    )

    # Creating the other name next to an existing one
    one <- set_names(tibble(c(1, 5, NA)), lower)
    expect_identical(
      collect(mutate(
        as_duckdb_tibble(one, prudence = "stingy"),
        !!upper := !!sym(lower) + 1
      )),
      mutate(one, !!upper := !!sym(lower) + 1),
      info = lower
    )
    # Referring to both names after creating one next to the other
    expect_identical(
      collect(filter(
        mutate(
          mutate(
            as_duckdb_tibble(one, prudence = "stingy"),
            !!upper := !!sym(lower) + 1
          ),
          diff = !!sym(upper) - 2 * !!sym(lower)
        ),
        !!sym(upper) > 2
      )),
      filter(
        mutate(
          mutate(one, !!upper := !!sym(lower) + 1),
          diff = !!sym(upper) - 2 * !!sym(lower)
        ),
        !!sym(upper) > 2
      ),
      info = lower
    )
    expect_identical(
      collect(summarise(
        as_duckdb_tibble(one, prudence = "stingy"),
        !!lower := sum(!!sym(lower), na.rm = TRUE),
        !!upper := n()
      )),
      summarise(
        one,
        !!lower := sum(!!sym(lower), na.rm = TRUE),
        !!upper := n()
      ),
      info = lower
    )

    # Joins with a clashing non-key column
    x <- set_names(tibble(1:3, c("a", NA, "c")), c("id", lower))
    y <- set_names(tibble(c(2L, 3L, 4L), c(1.5, NA, 2.5)), c("id", upper))
    expect_identical(
      collect(full_join(
        as_duckdb_tibble(x, prudence = "stingy"),
        as_duckdb_tibble(y, prudence = "stingy"),
        by = "id"
      )),
      full_join(x, y, by = "id"),
      info = lower
    )

    # Equality and inequality joins with keys that differ by case, without `NA` keys
    xe <- set_names(
      tibble(c(1L, 2L, 2L, 5L), c("a", NA, "c", "d")),
      c(lower, "a")
    )
    ye <- set_names(tibble(c(2L, 3L, 4L), c(1.5, NA, 2.5)), c(upper, "b"))
    for (join in list(left_join, right_join, inner_join, full_join)) {
      expect_identical(
        collect(join(
          as_duckdb_tibble(xe, prudence = "stingy"),
          as_duckdb_tibble(ye, prudence = "stingy"),
          by = set_names(upper, lower)
        )),
        join(xe, ye, by = set_names(upper, lower)),
        info = lower
      )
      expect_identical(
        collect(join(
          as_duckdb_tibble(xe, prudence = "stingy"),
          as_duckdb_tibble(ye, prudence = "stingy"),
          by = join_by(!!sym(lower) >= !!sym(upper))
        )),
        join(xe, ye, by = join_by(!!sym(lower) >= !!sym(upper))),
        info = lower
      )
    }

    # Joins with keys that differ by case, both kept
    xk <- set_names(tibble(1:3, c("a", NA, "c")), c(lower, "a"))
    yk <- set_names(tibble(c(2L, 3L, 4L), c(1.5, NA, 2.5)), c(upper, "b"))
    expect_identical(
      collect(left_join(
        as_duckdb_tibble(xk, prudence = "stingy"),
        as_duckdb_tibble(yk, prudence = "stingy"),
        by = set_names(upper, lower),
        keep = TRUE
      )),
      left_join(xk, yk, by = set_names(upper, lower), keep = TRUE),
      info = lower
    )
  }
})

test_that("has_duplicate_names_duckdb() folds ASCII letters only", {
  expect_true(has_duplicate_names_duckdb(c("value", "VALUE")))
  expect_true(has_duplicate_names_duckdb(c("a_b", "x", "A_b")))
  expect_true(has_duplicate_names_duckdb(c("id", "ID")))
  expect_true(has_duplicate_names_duckdb(c("a", "a")))
  expect_false(has_duplicate_names_duckdb(c("\u00e9", "\u00c9")))
  expect_false(has_duplicate_names_duckdb(c("i", "\u0130")))
  expect_false(has_duplicate_names_duckdb(c("\u0131", "I")))
  expect_false(has_duplicate_names_duckdb(c("k", "\u212a")))
  expect_false(has_duplicate_names_duckdb(character()))
})

test_that("names with invalid UTF-8 keep working", {
  df <- data.frame(c(1, 5), c(2, 0))
  names(df) <- c("A\xff", "x")

  expect_false(has_duplicate_names_duckdb(names(df)))
  expect_true(has_duplicate_names_duckdb(c("A\xff", "x", "a\xff")))

  # The warnings come from a regular expression on the names, also without duckplyr
  suppressWarnings({
    duck <- as_duckdb_tibble(df, prudence = "stingy")
    out <- collect(filter(duck, x > 1))
  })
  expect_identical(nrow(out), 1L)
  expect_identical(out[[1]], 1)
  expect_identical(out[[2]], 2)
})

test_that("latin1 and UTF-8 spellings of a name are the same name", {
  # Built from bytes: `paste0()` and `iconv()` depend on the locale
  latin1 <- function(...) {
    out <- rawToChar(as.raw(c(...)))
    Encoding(out) <- "latin1"
    out
  }
  utf8 <- "\u00e9"
  latin1_lower <- latin1(0xe9)
  latin1_upper <- latin1(0xc9)
  expect_identical(Encoding(c(utf8, latin1_lower)), c("UTF-8", "latin1"))

  expect_true(has_duplicate_names_duckdb(c(latin1_lower, utf8)))
  expect_true(has_duplicate_names_duckdb(c(latin1(0x61, 0xe9), "x", "A\u00e9")))
  expect_false(has_duplicate_names_duckdb(c(latin1_lower, latin1_upper)))
  expect_false(has_duplicate_names_duckdb(c(latin1_lower, "\u00c9")))

  # Symbols with non-ASCII names need a UTF-8 locale
  skip_if_not(l10n_info()[["UTF-8"]])

  df <- data.frame(c(1, 5), c(2, 0))
  names(df) <- c(latin1_lower, latin1_upper)
  out <- collect(filter(
    as_duckdb_tibble(df, prudence = "stingy"),
    !!sym(latin1_upper) < 1
  ))
  expect_identical(names(out), c("\u00e9", "\u00c9"))
  expect_identical(out[[1]], 5)
  expect_identical(out[[2]], 0)
})

test_that("names marked as bytes behave as before", {
  ascii <- "abc"
  Encoding(ascii) <- "bytes"
  other <- "A\xff"
  Encoding(other) <- "bytes"

  expect_false(has_duplicate_names_duckdb(c(ascii, "x")))
  expect_true(has_duplicate_names_duckdb(c(ascii, "ABC")))
  expect_false(has_duplicate_names_duckdb(c(other, "x")))

  df <- data.frame(1, 2)
  names(df) <- c(ascii, "x")
  expect_identical(names(collect(as_duckdb_tibble(df))), c("abc", "x"))

  names(df) <- c(other, "x")
  expect_error(as_duckdb_tibble(df), "bytes")
})
