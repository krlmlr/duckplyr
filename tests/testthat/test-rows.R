# rows_append() ---------------------------------------------------------------

test_that("rows_append() is translated for several types with missing values", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(
    i = c(1L, NA, 3L),
    d = c(1.5, NA, NaN),
    s = c("a", NA, "c"),
    l = c(TRUE, NA, FALSE),
    dt = as.Date(c("2024-01-01", NA, "2024-01-03")),
    ts = as.POSIXct(
      c("2024-01-01 12:00:00", NA, "2024-01-03 01:02:03"),
      tz = "UTC"
    ),
    f = factor(c("u", NA, "v"), levels = c("u", "v"))
  )
  y <- x[c(3, 3, 2, 1), ]

  out <- rows_append(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy")
  )
  expect_s3_class(out, "prudent_duckplyr_df")
  expect_identical(collect(out), rows_append(x, y))
})

test_that("rows_append() reorders the columns of y and accepts a plain data frame", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = c(1L, 2L, 2L), b = c("x", NA, "x"))
  y <- tibble(b = c("x", "z"), a = c(2L, NA))

  out <- rows_append(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy")
  )
  expect_identical(collect(out), rows_append(x, y))

  out <- rows_append(as_duckdb_tibble(x, prudence = "stingy"), y)
  expect_identical(collect(out), rows_append(x, y))
})

test_that("rows_append() is translated for empty x and empty y", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = c(1L, NA), b = c("x", "y"))
  x0 <- x[0, ]

  out <- rows_append(
    as_duckdb_tibble(x0, prudence = "stingy"),
    as_duckdb_tibble(x, prudence = "stingy")
  )
  expect_identical(collect(out), rows_append(x0, x))

  out <- rows_append(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(x0, prudence = "stingy")
  )
  expect_identical(collect(out), rows_append(x, x0))

  out <- rows_append(
    as_duckdb_tibble(x0, prudence = "stingy"),
    as_duckdb_tibble(x0, prudence = "stingy")
  )
  expect_identical(collect(out), rows_append(x0, x0))
})

test_that("rows_append() keeps the row order for a larger input", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  n <- 20000L
  x <- tibble(a = rev(seq_len(n)), b = rep(c("q", "p", NA, "r"), n / 4L))
  y <- tibble(
    a = (seq_len(n) * 7919L) %% 1000L,
    b = rep(c(NA, "b", "a", "a"), n / 4L)
  )

  out <- rows_append(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy")
  )
  expect_identical(collect(out), rows_append(x, y))
})

test_that("rows_append() falls back if y lacks columns of x", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:2, b = c("x", "y"))
  y <- tibble(a = 3L)

  expect_snapshot(error = TRUE, {
    rows_append(as_duckdb_tibble(x, prudence = "stingy"), y)
  })
  expect_identical(
    collect(rows_append(as_duckdb_tibble(x), y)),
    rows_append(x, y)
  )
})

test_that("rows_append() falls back if a column type differs", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:2, b = c("x", "y"))
  y <- tibble(a = c(3, 4), b = c("z", NA))

  expect_error(
    rows_append(as_duckdb_tibble(x, prudence = "stingy"), y),
    "x and y must have the same columns"
  )
  expect_identical(
    collect(rows_append(as_duckdb_tibble(x), y)),
    rows_append(x, y)
  )

  # Lossy cast
  y <- tibble(a = 3.5, b = "z")
  expect_error(
    rows_append(as_duckdb_tibble(x, prudence = "stingy"), y),
    "x and y must have the same columns"
  )
  expect_error(
    rows_append(as_duckdb_tibble(x), y),
    class = "vctrs_error_cast_lossy"
  )

  # Factor levels
  x <- tibble(f = factor("a", levels = c("a", "b")))
  y <- tibble(f = factor("b", levels = c("b", "a")))
  expect_error(
    rows_append(as_duckdb_tibble(x, prudence = "stingy"), y),
    "x and y must have the same columns"
  )
  expect_identical(
    collect(rows_append(as_duckdb_tibble(x), y)),
    rows_append(x, y)
  )
})

test_that("rows_append() raises dplyr's errors", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:2, b = c("x", "y"))
  y <- tibble(a = 3L, c = 1)

  expect_snapshot(error = TRUE, {
    rows_append(as_duckdb_tibble(x), y)
    rows_append(as_duckdb_tibble(x), x, in_place = TRUE)
    rows_append(as_duckdb_tibble(x), x, 1)
    rows_append(as_duckdb_tibble(x), list(a = 1L, b = "z"))
  })
})

test_that("rows_append() falls back for copy, in_place and dots", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:2, b = c("x", "y"))
  sx <- as_duckdb_tibble(x, prudence = "stingy")

  expect_error(
    rows_append(sx, x, copy = TRUE),
    "copy and in_place must be FALSE"
  )
  expect_error(
    rows_append(sx, x, in_place = TRUE),
    "copy and in_place must be FALSE"
  )
  expect_error(
    rows_append(sx, x, in_place = NA),
    "copy and in_place must be FALSE"
  )
  expect_error(rows_append(sx, x, 1), "Arguments in ... not supported")

  expect_identical(
    collect(rows_append(as_duckdb_tibble(x), x, copy = TRUE)),
    rows_append(x, x, copy = TRUE)
  )
})

test_that("rows_append() agrees with dplyr if y is grouped", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:2, b = c("x", "y"))
  y <- dplyr::group_by(tibble(a = 3:4, b = c("x", "x")), b)

  expect_identical(
    collect(rows_append(as_duckdb_tibble(x), y)),
    rows_append(x, y)
  )
})

# rows_insert() ---------------------------------------------------------------

test_that("rows_insert(conflict = 'ignore') matches missing keys and keeps duplicates", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = c(1, NA, NaN, 2, 2), v = 1:5)
  y <- tibble(k = c(NA, 3, 3, NaN, 2, 4, 4), v = 11:17)

  out <- rows_insert(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy"),
    by = "k",
    conflict = "ignore"
  )
  expect_s3_class(out, "prudent_duckplyr_df")
  expect_identical(
    collect(out),
    rows_insert(x, y, by = "k", conflict = "ignore")
  )

  # No missing key in x: the missing keys of y are inserted
  x <- tibble(k = c(1, 2), v = 1:2)
  out <- rows_insert(
    as_duckdb_tibble(x, prudence = "stingy"),
    y,
    by = "k",
    conflict = "ignore"
  )
  expect_identical(
    collect(out),
    rows_insert(x, y, by = "k", conflict = "ignore")
  )
})

test_that("rows_insert(conflict = 'ignore') is translated for keys of several types", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(
    i = c(1L, NA, 3L),
    d = c(1.5, NA, 2.5),
    s = c("a", NA, "c"),
    l = c(TRUE, NA, FALSE),
    dt = as.Date(c("2024-01-01", NA, "2024-01-03")),
    ts = as.POSIXct(
      c("2024-01-01 12:00:00", NA, "2024-01-03 01:02:03"),
      tz = "UTC"
    ),
    f = factor(c("u", NA, "v"), levels = c("u", "v", "w"))
  )
  y <- tibble(
    i = c(3L, 4L, NA, 4L),
    d = c(2.5, 3.5, NA, 3.5),
    s = c("c", "d", NA, "d"),
    l = c(FALSE, NA, NA, TRUE),
    dt = as.Date(c("2024-01-03", "2024-01-04", NA, "2024-01-04")),
    ts = as.POSIXct(
      c(
        "2024-01-03 01:02:03",
        "2024-01-04 00:00:00",
        NA,
        "2024-01-04 00:00:00"
      ),
      tz = "UTC"
    ),
    f = factor(c("v", "w", NA, "w"), levels = c("u", "v", "w"))
  )

  for (by in c("i", "d", "s", "dt")) {
    out <- rows_insert(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y, prudence = "stingy"),
      by = by,
      conflict = "ignore"
    )
    expect_identical(
      collect(out),
      rows_insert(x, y, by = by, conflict = "ignore"),
      info = by
    )
  }

  # The join code determines the type of logical, POSIXct and factor keys by materializing them,
  # these keys fall back
  for (by in c("l", "ts", "f")) {
    expect_error(
      rows_insert(
        as_duckdb_tibble(x, prudence = "stingy"),
        y,
        by = by,
        conflict = "ignore"
      ),
      "Materialization is disabled",
      info = by
    )
    out <- rows_insert(
      as_duckdb_tibble(x),
      as_duckdb_tibble(y),
      by = by,
      conflict = "ignore"
    )
    expect_identical(
      collect(out),
      rows_insert(x, y, by = by, conflict = "ignore"),
      info = by
    )
  }
})

test_that("rows_insert(conflict = 'ignore') is translated for several key columns and reordered columns", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = c(1L, 1L, NA, 2L), b = c("x", "y", NA, NA), v = c(1, 2, 3, 4))
  y <- tibble(
    v = c(10, 20, 30, 40, 50, 60),
    b = c("x", "z", NA, NA, "y", "z"),
    a = c(1L, 1L, NA, 1L, 2L, 1L)
  )

  out <- rows_insert(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy"),
    by = c("a", "b"),
    conflict = "ignore"
  )
  expect_identical(
    collect(out),
    rows_insert(x, y, by = c("a", "b"), conflict = "ignore")
  )

  out <- rows_insert(
    as_duckdb_tibble(x, prudence = "stingy"),
    y,
    by = c("b", "a"),
    conflict = "ignore"
  )
  expect_identical(
    collect(out),
    rows_insert(x, y, by = c("b", "a"), conflict = "ignore")
  )
})

test_that("rows_insert(conflict = 'ignore') uses the first column of y by default, with dplyr's message", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = c(1L, 2L), b = c("x", "y"))
  y <- tibble(b = c("y", "z"), a = c(1L, 3L))

  messages <- list()
  out <- withCallingHandlers(
    rows_insert(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y, prudence = "stingy"),
      conflict = "ignore"
    ),
    message = function(cnd) {
      messages <<- c(messages, list(cnd))
      invokeRestart("muffleMessage")
    }
  )
  expect_length(messages, 1)
  expect_s3_class(messages[[1]], "dplyr_message_matching_by")
  expect_identical(conditionMessage(messages[[1]]), "Matching, by = \"b\"")

  expected <- suppressMessages(rows_insert(x, y, conflict = "ignore"))
  expect_identical(collect(out), expected)
})

test_that("rows_insert(conflict = 'ignore') is translated for empty x and empty y", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = c(1L, NA, 1L), v = c("x", "y", "z"))
  x0 <- x[0, ]

  out <- rows_insert(
    as_duckdb_tibble(x0, prudence = "stingy"),
    as_duckdb_tibble(x, prudence = "stingy"),
    by = "k",
    conflict = "ignore"
  )
  expect_identical(
    collect(out),
    rows_insert(x0, x, by = "k", conflict = "ignore")
  )

  out <- rows_insert(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(x0, prudence = "stingy"),
    by = "k",
    conflict = "ignore"
  )
  expect_identical(
    collect(out),
    rows_insert(x, x0, by = "k", conflict = "ignore")
  )

  out <- rows_insert(
    as_duckdb_tibble(x0, prudence = "stingy"),
    as_duckdb_tibble(x0, prudence = "stingy"),
    by = "k",
    conflict = "ignore"
  )
  expect_identical(
    collect(out),
    rows_insert(x0, x0, by = "k", conflict = "ignore")
  )
})

test_that("rows_insert(conflict = 'ignore') keeps the row order for a larger input", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  n <- 20000L
  x <- tibble(k = (seq_len(n) * 7919L) %% 5000L, v = rev(seq_len(n)))
  y <- tibble(k = (seq_len(n) * 104729L) %% 10000L, v = seq_len(n))

  out <- rows_insert(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy"),
    by = "k",
    conflict = "ignore"
  )
  expected <- rows_insert(x, y, by = "k", conflict = "ignore")
  expect_gt(nrow(expected), n)
  expect_identical(collect(out), expected)
})

test_that("rows_insert() falls back for the default conflict = 'error'", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = 1:2, v = c("x", "y"))
  y <- tibble(k = 3:4, v = c("z", "z"))

  expect_error(
    rows_insert(as_duckdb_tibble(x, prudence = "stingy"), y, by = "k"),
    "conflict must be"
  )
  expect_error(
    rows_insert(
      as_duckdb_tibble(x, prudence = "stingy"),
      y,
      by = "k",
      conflict = "error"
    ),
    "conflict must be"
  )
  expect_identical(
    collect(rows_insert(as_duckdb_tibble(x), y, by = "k")),
    rows_insert(x, y, by = "k")
  )

  expect_snapshot(error = TRUE, {
    rows_insert(as_duckdb_tibble(x), x, by = "k")
    rows_insert(as_duckdb_tibble(x), x, by = "k", conflict = "foo")
  })
})

test_that("rows_insert(conflict = 'ignore') falls back if columns or types differ", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = 1:2, v = c("x", "y"))
  sx <- as_duckdb_tibble(x, prudence = "stingy")

  # y lacks a column of x
  y <- tibble(k = 2:3)
  expect_error(
    rows_insert(sx, y, by = "k", conflict = "ignore"),
    "x and y must have the same columns"
  )
  expect_identical(
    collect(rows_insert(as_duckdb_tibble(x), y, by = "k", conflict = "ignore")),
    rows_insert(x, y, by = "k", conflict = "ignore")
  )

  # Different type
  y <- tibble(k = c(2, 3), v = c("a", "b"))
  expect_error(
    rows_insert(sx, y, by = "k", conflict = "ignore"),
    "x and y must have the same columns"
  )
  expect_identical(
    collect(rows_insert(as_duckdb_tibble(x), y, by = "k", conflict = "ignore")),
    rows_insert(x, y, by = "k", conflict = "ignore")
  )

  # Lossy cast
  y <- tibble(k = c(2.5, 3), v = c("a", "b"))
  expect_error(
    rows_insert(sx, y, by = "k", conflict = "ignore"),
    "x and y must have the same columns"
  )
  expect_error(
    rows_insert(as_duckdb_tibble(x), y, by = "k", conflict = "ignore"),
    class = "vctrs_error_cast_lossy"
  )
})

test_that("rows_insert(conflict = 'ignore') falls back for copy, in_place, dots and a wrong by", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = 1:2, v = c("x", "y"))
  sx <- as_duckdb_tibble(x, prudence = "stingy")

  expect_error(
    rows_insert(sx, x, by = "k", conflict = "ignore", copy = TRUE),
    "copy and in_place must be FALSE"
  )
  expect_error(
    rows_insert(sx, x, by = "k", conflict = "ignore", in_place = TRUE),
    "copy and in_place must be FALSE"
  )
  expect_error(
    rows_insert(sx, x, by = "k", conflict = "ignore", 1),
    "Arguments in ... not supported"
  )
  expect_error(
    rows_insert(sx, x, by = "zz", conflict = "ignore"),
    "by must name columns"
  )
  expect_error(
    rows_insert(sx, x, by = c("k", "k"), conflict = "ignore"),
    "by must name columns"
  )

  expect_identical(
    collect(rows_insert(
      as_duckdb_tibble(x),
      x,
      by = c("k", "k"),
      conflict = "ignore"
    )),
    rows_insert(x, x, by = c("k", "k"), conflict = "ignore")
  )

  expect_snapshot(error = TRUE, {
    rows_insert(as_duckdb_tibble(x), x, by = "zz", conflict = "ignore")
    rows_insert(as_duckdb_tibble(x), x, by = c(a = "k"), conflict = "ignore")
    rows_insert(as_duckdb_tibble(x), x, by = 1, conflict = "ignore")
    rows_insert(as_duckdb_tibble(x), x, by = character(), conflict = "ignore")
    rows_insert(as_duckdb_tibble(x), x, conflict = "ignore", in_place = TRUE)
    rows_insert(
      as_duckdb_tibble(x),
      tibble(k = 1L, w = 1),
      by = "k",
      conflict = "ignore"
    )
  })
})

test_that("rows_insert(conflict = 'ignore') agrees with dplyr if y is grouped", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = 1:2, v = c("x", "y"))
  y <- dplyr::group_by(tibble(k = 2:4, v = c("x", "x", "z")), v)

  expect_identical(
    collect(rows_insert(as_duckdb_tibble(x), y, by = "k", conflict = "ignore")),
    rows_insert(x, y, by = "k", conflict = "ignore")
  )
})

# rows_delete() ---------------------------------------------------------------

test_that("rows_delete(unmatched = 'ignore') matches missing keys and duplicates", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = c(1, NA, NaN, 2, 2, 3, NA), v = 1:7)
  y <- tibble(k = c(NA, 2, 2, 9))

  out <- rows_delete(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy"),
    by = "k",
    unmatched = "ignore"
  )
  expect_s3_class(out, "prudent_duckplyr_df")
  expect_identical(
    collect(out),
    rows_delete(x, y, by = "k", unmatched = "ignore")
  )

  y <- tibble(k = c(NaN, 3))
  out <- rows_delete(
    as_duckdb_tibble(x, prudence = "stingy"),
    y,
    by = "k",
    unmatched = "ignore"
  )
  expect_identical(
    collect(out),
    rows_delete(x, y, by = "k", unmatched = "ignore")
  )
})

test_that("rows_delete(unmatched = 'ignore') is translated for keys of several types", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(
    i = c(1L, NA, 3L),
    d = c(1.5, NA, 2.5),
    s = c("a", NA, "c"),
    l = c(TRUE, NA, FALSE),
    dt = as.Date(c("2024-01-01", NA, "2024-01-03")),
    ts = as.POSIXct(
      c("2024-01-01 12:00:00", NA, "2024-01-03 01:02:03"),
      tz = "UTC"
    ),
    f = factor(c("u", NA, "v"), levels = c("u", "v", "w"))
  )
  y <- x[c(3, 3), ]
  y_na <- x[2, ]

  # The join code determines the type of logical, POSIXct and factor keys by materializing them,
  # these keys fall back
  for (by in c("l", "ts", "f")) {
    expect_error(
      rows_delete(
        as_duckdb_tibble(x, prudence = "stingy"),
        y[by],
        by = by,
        unmatched = "ignore"
      ),
      "Materialization is disabled",
      info = by
    )
    out <- rows_delete(
      as_duckdb_tibble(x),
      as_duckdb_tibble(y[by]),
      by = by,
      unmatched = "ignore"
    )
    expect_identical(
      collect(out),
      rows_delete(x, y[by], by = by, unmatched = "ignore"),
      info = by
    )

    out <- rows_delete(
      as_duckdb_tibble(x),
      y_na[by],
      by = by,
      unmatched = "ignore"
    )
    expect_identical(
      collect(out),
      rows_delete(x, y_na[by], by = by, unmatched = "ignore"),
      info = by
    )
  }

  for (by in c("i", "d", "s", "dt")) {
    out <- rows_delete(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y[by], prudence = "stingy"),
      by = by,
      unmatched = "ignore"
    )
    expect_identical(
      collect(out),
      rows_delete(x, y[by], by = by, unmatched = "ignore"),
      info = by
    )

    out <- rows_delete(
      as_duckdb_tibble(x, prudence = "stingy"),
      y_na[by],
      by = by,
      unmatched = "ignore"
    )
    expect_identical(
      collect(out),
      rows_delete(x, y_na[by], by = by, unmatched = "ignore"),
      info = by
    )
  }
})

test_that("rows_delete(unmatched = 'ignore') is translated for several key columns", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(
    a = c(1L, 1L, NA, 2L, NA),
    b = c("x", "y", NA, NA, "x"),
    v = c(1, 2, 3, 4, 5)
  )
  y <- tibble(b = c("x", NA, NA, "q"), a = c(1L, NA, 1L, 7L))

  out <- rows_delete(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy"),
    by = c("a", "b"),
    unmatched = "ignore"
  )
  expect_identical(
    collect(out),
    rows_delete(x, y, by = c("a", "b"), unmatched = "ignore")
  )
})

test_that("rows_delete(unmatched = 'ignore') ignores extra columns of y, with dplyr's messages", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = c(1L, 2L, 3L), b = c("x", "y", "z"))
  y <- tibble(
    a = c(3L, 1L, 5L),
    b = c("no", "match", "needed"),
    `other col` = c(1, 2, 3)
  )

  messages <- list()
  out <- withCallingHandlers(
    rows_delete(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y, prudence = "stingy"),
      unmatched = "ignore"
    ),
    message = function(cnd) {
      messages <<- c(messages, list(cnd))
      invokeRestart("muffleMessage")
    }
  )
  expect_length(messages, 2)
  expect_s3_class(messages[[1]], "dplyr_message_matching_by")
  expect_identical(conditionMessage(messages[[1]]), "Matching, by = \"a\"")
  expect_s3_class(messages[[2]], "dplyr_message_delete_extra_cols")

  expected_messages <- list()
  expected <- withCallingHandlers(
    rows_delete(x, y, unmatched = "ignore"),
    message = function(cnd) {
      expected_messages <<- c(expected_messages, list(cnd))
      invokeRestart("muffleMessage")
    }
  )
  expect_identical(
    map_chr(messages, conditionMessage),
    map_chr(expected_messages, conditionMessage)
  )
  expect_identical(map(messages, class), map(expected_messages, class))
  expect_identical(collect(out), expected)
})

test_that("rows_delete(unmatched = 'ignore') is translated for empty x and empty y", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = c(1L, NA, 1L), v = c("x", "y", "z"))
  x0 <- x[0, ]
  y <- tibble(k = c(1L, 5L))
  y0 <- y[0, ]

  out <- rows_delete(
    as_duckdb_tibble(x0, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy"),
    by = "k",
    unmatched = "ignore"
  )
  expect_identical(
    collect(out),
    rows_delete(x0, y, by = "k", unmatched = "ignore")
  )

  out <- rows_delete(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y0, prudence = "stingy"),
    by = "k",
    unmatched = "ignore"
  )
  expect_identical(
    collect(out),
    rows_delete(x, y0, by = "k", unmatched = "ignore")
  )

  out <- rows_delete(
    as_duckdb_tibble(x0, prudence = "stingy"),
    as_duckdb_tibble(y0, prudence = "stingy"),
    by = "k",
    unmatched = "ignore"
  )
  expect_identical(
    collect(out),
    rows_delete(x0, y0, by = "k", unmatched = "ignore")
  )
})

test_that("rows_delete(unmatched = 'ignore') keeps the row order for a larger input", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  n <- 20000L
  x <- tibble(k = (seq_len(n) * 7919L) %% 5000L, v = rev(seq_len(n)))
  y <- tibble(k = (seq_len(n) * 104729L) %% 10000L)[1:3000, ]

  out <- rows_delete(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy"),
    by = "k",
    unmatched = "ignore"
  )
  expected <- rows_delete(x, y, by = "k", unmatched = "ignore")
  expect_gt(nrow(expected), 0)
  expect_lt(nrow(expected), n)
  expect_identical(collect(out), expected)
})

test_that("rows_delete() falls back for the default unmatched = 'error'", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = 1:3, v = c("x", "y", "z"))
  y <- tibble(k = 2:3)

  expect_error(
    rows_delete(as_duckdb_tibble(x, prudence = "stingy"), y, by = "k"),
    "unmatched must be"
  )
  expect_error(
    rows_delete(
      as_duckdb_tibble(x, prudence = "stingy"),
      y,
      by = "k",
      unmatched = "error"
    ),
    "unmatched must be"
  )
  expect_identical(
    collect(rows_delete(as_duckdb_tibble(x), y, by = "k")),
    rows_delete(x, y, by = "k")
  )

  expect_snapshot(error = TRUE, {
    rows_delete(as_duckdb_tibble(x), tibble(k = 3:4), by = "k")
    rows_delete(as_duckdb_tibble(x), y, by = "k", unmatched = "foo")
  })
})

test_that("rows_delete(unmatched = 'ignore') falls back if the key types differ", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = 1:3, v = c("x", "y", "z"))
  sx <- as_duckdb_tibble(x, prudence = "stingy")

  y <- tibble(k = c(2, 3.5))
  expect_error(
    rows_delete(sx, y, by = "k", unmatched = "ignore"),
    "Key columns of x and y must have identical types"
  )
  expect_identical(
    collect(rows_delete(
      as_duckdb_tibble(x),
      y,
      by = "k",
      unmatched = "ignore"
    )),
    rows_delete(x, y, by = "k", unmatched = "ignore")
  )

  expect_snapshot(error = TRUE, {
    rows_delete(
      as_duckdb_tibble(x),
      tibble(k = "a"),
      by = "k",
      unmatched = "ignore"
    )
  })
})

test_that("rows_delete(unmatched = 'ignore') falls back for copy, in_place, dots and a wrong by", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = 1:2, v = c("x", "y"))
  sx <- as_duckdb_tibble(x, prudence = "stingy")
  y <- tibble(k = 2L)

  expect_error(
    rows_delete(sx, y, by = "k", unmatched = "ignore", copy = TRUE),
    "copy and in_place must be FALSE"
  )
  expect_error(
    rows_delete(sx, y, by = "k", unmatched = "ignore", in_place = TRUE),
    "copy and in_place must be FALSE"
  )
  expect_error(
    rows_delete(sx, y, by = "k", unmatched = "ignore", 1),
    "Arguments in ... not supported"
  )
  expect_error(
    rows_delete(sx, y, by = "v", unmatched = "ignore"),
    "by must name columns"
  )

  expect_snapshot(error = TRUE, {
    rows_delete(as_duckdb_tibble(x), y, by = "v", unmatched = "ignore")
    rows_delete(as_duckdb_tibble(x), y, by = c(a = "k"), unmatched = "ignore")
    rows_delete(
      as_duckdb_tibble(x),
      y,
      by = "k",
      unmatched = "ignore",
      in_place = TRUE
    )
    rows_delete(as_duckdb_tibble(x), tibble(), unmatched = "ignore")
  })
})

test_that("rows_delete(unmatched = 'ignore') agrees with dplyr if y is grouped", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = 1:3, v = c("x", "y", "z"))
  y <- dplyr::group_by(tibble(k = 2:4), k)

  expect_identical(
    collect(rows_delete(
      as_duckdb_tibble(x),
      y,
      by = "k",
      unmatched = "ignore"
    )),
    rows_delete(x, y, by = "k", unmatched = "ignore")
  )
})

# Not translated --------------------------------------------------------------

test_that("rows_update(), rows_patch() and rows_upsert() fall back", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(k = 1:3, v = c("x", NA, "z"))
  y <- tibble(k = 2:3, v = c("b", "c"))
  sx <- as_duckdb_tibble(x, prudence = "stingy")

  expect_error(rows_update(sx, y, by = "k"), "No relational implementation")
  expect_error(rows_patch(sx, y, by = "k"), "No relational implementation")
  expect_error(rows_upsert(sx, y, by = "k"), "No relational implementation")

  expect_identical(
    collect(rows_update(as_duckdb_tibble(x), y, by = "k")),
    rows_update(x, y, by = "k")
  )
  expect_identical(
    collect(rows_patch(as_duckdb_tibble(x), y, by = "k")),
    rows_patch(x, y, by = "k")
  )
  expect_identical(
    collect(rows_upsert(as_duckdb_tibble(x), y, by = "k")),
    rows_upsert(x, y, by = "k")
  )
})

# Row order ---------------------------------------------------------------------

test_that("rows_append() and rows_insert() sort by the row numbers of x and y", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  # DuckDB keeps the order of a union of two data frames in practice,
  # so that comparing results does not show if the order is restored: look at the plan
  x <- duckdb_tibble(
    k = c(3L, 1L, 2L),
    v = c("a", "b", "c"),
    .prudence = "stingy"
  )
  y <- duckdb_tibble(
    k = c(5L, 1L, 4L),
    v = c("d", "e", "f"),
    .prudence = "stingy"
  )
  order_union <- "Order \\[___row_number_x ASC, ___row_number_y ASC\\]\\s+Union"

  out <- rows_append(x, y)
  plan <- duckdb$rel_tostring(duckdb_rel_from_df(out))
  expect_match(plan, order_union)

  out <- rows_insert(x, y, by = "k", conflict = "ignore")
  plan <- duckdb$rel_tostring(duckdb_rel_from_df(out))
  expect_match(plan, order_union)
  # The rows of y that are kept are sorted before they are numbered for the union
  expect_match(plan, "Order \\[lhs.___row_number_x ASC\\]\\s+Join REGULAR ANTI")

  out <- rows_delete(x, y, by = "k", unmatched = "ignore")
  plan <- duckdb$rel_tostring(duckdb_rel_from_df(out))
  expect_match(plan, "Order \\[lhs.___row_number_x ASC\\]\\s+Join REGULAR ANTI")
})

test_that("rows_append() and rows_insert() keep the row order for large shuffled inputs", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")
  withr::local_seed(20240649)

  n <- 300000L
  x <- tibble(
    k = sample(n),
    g = sample(c(NA, 1:50), n, replace = TRUE),
    v = sample(n)
  )
  y <- tibble(
    v = sample(n),
    k = sample(2L * n, n),
    g = sample(c(NA, 30:80), n, replace = TRUE)
  )
  sx <- as_duckdb_tibble(x, prudence = "stingy")
  sy <- as_duckdb_tibble(y, prudence = "stingy")

  expect_identical(collect(rows_append(sx, sy)), rows_append(x, y))
  expect_identical(
    collect(rows_insert(sx, sy, by = "k", conflict = "ignore")),
    rows_insert(x, y, by = "k", conflict = "ignore")
  )
  expect_identical(
    collect(rows_insert(sx, sy, by = c("g", "k"), conflict = "ignore")),
    rows_insert(x, y, by = c("g", "k"), conflict = "ignore")
  )
})

# Messages and telemetry --------------------------------------------------------

test_that("rows_delete(unmatched = 'ignore') signals dplyr's condition for many long extra columns", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(a = 1:4, b = 2)
  y <- tibble::as_tibble(c(
    list(a = 3:6),
    set_names(as.list(1:30), paste0("a_long_column_name_", 1:30)),
    list(`we ird` = 2)
  ))

  catch <- function(expr) {
    cnds <- list()
    withCallingHandlers(expr, message = function(cnd) {
      cnds <<- c(cnds, list(cnd))
      invokeRestart("muffleMessage")
    })
    cnds
  }

  expected <- catch(rows_delete(x, y, by = "a", unmatched = "ignore"))
  actual <- catch(rows_delete(
    as_duckdb_tibble(x, prudence = "stingy"),
    as_duckdb_tibble(y, prudence = "stingy"),
    by = "a",
    unmatched = "ignore"
  ))

  expect_length(actual, 1)
  # dplyr asks for cli formatting, which wraps the message when it is displayed
  expect_true(expected[[1]]$use_cli_format)
  expect_identical(
    conditionMessage(actual[[1]]),
    conditionMessage(expected[[1]])
  )
  expect_identical(class(actual[[1]]), class(expected[[1]]))
  expect_identical(unclass(actual[[1]]), unclass(expected[[1]]))
  expect_identical(
    capture.output(message(actual[[1]]), type = "message"),
    capture.output(message(expected[[1]]), type = "message")
  )
})

test_that("telemetry for rows_insert() and rows_delete() records only validated arguments", {
  withr::local_envvar(DUCKPLYR_TELEMETRY_TEST = "TRUE")

  x <- duckdb_tibble(a = 1:3, b = 4:6)
  y <- tibble(a = 3:4, b = 7:8)
  record <- function(expr) {
    tryCatch(expr, error = conditionMessage)
  }

  expect_match(
    record(rows_insert(x, y, by = "a")),
    '"args":{"conflict":"error"}',
    fixed = TRUE
  )
  expect_match(
    record(rows_insert(x, y, by = "a", conflict = "error")),
    '"args":{"conflict":"error"}',
    fixed = TRUE
  )
  expect_match(
    record(rows_insert(x, y, by = "a", conflict = "ignore")),
    '"args":{"conflict":"ignore"}',
    fixed = TRUE
  )
  expect_match(
    record(rows_delete(x, y, by = "a")),
    '"args":{"unmatched":"error"}',
    fixed = TRUE
  )
  expect_match(
    record(rows_delete(x, y, by = "a", unmatched = "ignore")),
    '"args":{"unmatched":"ignore"}',
    fixed = TRUE
  )

  # Anything else is not recorded, and neither are the names in `by`
  for (value in list(
    "secret",
    c("ignore", "secret"),
    tibble(secret = 1),
    1,
    NULL,
    NA_character_
  )) {
    out <- record(rows_insert(x, y, by = "a", conflict = value))
    expect_match(out, '^rows_insert: .*"name":"rows_insert"')
    expect_no_match(out, "secret|args|\"a\"")

    out <- record(rows_delete(x, y, by = "a", unmatched = value))
    expect_match(out, '^rows_delete: .*"name":"rows_delete"')
    expect_no_match(out, "secret|args|\"a\"")
  }

  expect_identical(rows_arg_scrub(c("error", "ignore")), "error")
  expect_identical(rows_arg_scrub("ignore"), "ignore")
  expect_null(rows_arg_scrub(c("ignore", "error")))
  expect_null(rows_arg_scrub(factor("ignore")))
})

test_that("rows_delete(unmatched = 'ignore') falls back if a column name of y has a brace", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  # dplyr interpolates the names of the extra columns into its message with glue
  x <- tibble(a = 1:4, b = 2)
  y <- tibble(a = 3:6, `{by}` = 1, `{nrow(x)}` = 2)

  expect_error(
    rows_delete(
      as_duckdb_tibble(x, prudence = "stingy"),
      y,
      by = "a",
      unmatched = "ignore"
    ),
    "Extra column names of y must not contain braces"
  )

  expected <- tryCatch(
    rows_delete(x, y, by = "a", unmatched = "ignore"),
    message = identity
  )
  actual <- tryCatch(
    rows_delete(as_duckdb_tibble(x), y, by = "a", unmatched = "ignore"),
    message = identity
  )
  expect_s3_class(expected, "dplyr_message_delete_extra_cols")
  expect_identical(conditionMessage(actual), conditionMessage(expected))
  expect_identical(class(actual), class(expected))

  y <- tibble(a = 3:6, `{no_such_object}` = 1)
  expect_error(
    rows_delete(x, y, by = "a", unmatched = "ignore"),
    "no_such_object"
  )
  expect_error(
    rows_delete(as_duckdb_tibble(x), y, by = "a", unmatched = "ignore"),
    "no_such_object"
  )
})

test_that("rows_delete(unmatched = 'ignore') is translated if only a key column name has a brace", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  x <- tibble(`{k}` = 1:4, b = c("a", "b", "c", "d"))
  y <- tibble(`{k}` = 3:6, z = 1)
  catch <- function(expr) {
    cnds <- list()
    out <- withCallingHandlers(expr, message = function(cnd) {
      cnds <<- c(cnds, list(cnd))
      invokeRestart("muffleMessage")
    })
    list(
      out = out,
      messages = map_chr(cnds, conditionMessage),
      classes = map(cnds, class)
    )
  }

  for (by in list("{k}", NULL)) {
    expected <- catch(rows_delete(x, y, by = by, unmatched = "ignore"))
    actual <- catch(collect(rows_delete(
      as_duckdb_tibble(x, prudence = "stingy"),
      as_duckdb_tibble(y, prudence = "stingy"),
      by = by,
      unmatched = "ignore"
    )))
    expect_identical(actual, expected)
  }

  # No extra column at all
  out <- rows_delete(
    as_duckdb_tibble(x, prudence = "stingy"),
    y["{k}"],
    by = "{k}",
    unmatched = "ignore"
  )
  expect_identical(
    collect(out),
    rows_delete(x, y["{k}"], by = "{k}", unmatched = "ignore")
  )

  # The same name as an extra column falls back
  y <- tibble(b = "a", `{k}` = 3L)
  expect_error(
    rows_delete(
      as_duckdb_tibble(x, prudence = "stingy"),
      y,
      by = "b",
      unmatched = "ignore"
    ),
    "Extra column names of y must not contain braces"
  )
})

test_that("rows_insert() and rows_delete() agree with dplyr for classed, named and attributed arguments", {
  # Fallback logging is on if `DUCKPLYR_FALLBACK_COLLECT` is unset
  withr::local_envvar(
    DUCKPLYR_OUTPUT_ORDER = "TRUE",
    DUCKPLYR_FALLBACK_COLLECT = NA,
    DUCKPLYR_FALLBACK_LOG_DIR = withr::local_tempdir()
  )

  x <- tibble(a = 1:3, b = 4:6)
  y <- tibble(a = 3:4, b = 7:8)
  run <- function(expr) {
    tryCatch(suppressMessages(collect(expr)), error = function(cnd) class(cnd))
  }

  values <- list(
    classed = structure("ignore", class = "foo"),
    named = c(n = "ignore"),
    attributed = structure("ignore", note = "secret"),
    factor = factor("ignore"),
    classed_error = structure("error", class = "foo")
  )

  for (name in names(values)) {
    value <- values[[name]]
    expect_identical(
      run(rows_insert(as_duckdb_tibble(x), y, by = "a", conflict = value)),
      run(rows_insert(x, y, by = "a", conflict = value)),
      info = name
    )
    expect_identical(
      run(rows_delete(as_duckdb_tibble(x), y, by = "a", unmatched = value)),
      run(rows_delete(x, y, by = "a", unmatched = value)),
      info = name
    )
  }

  expect_identical(rows_arg_scrub(structure("ignore", class = "foo")), "ignore")
  expect_identical(rows_arg_scrub(c(n = "error")), "error")
  expect_identical(
    rows_arg_scrub(structure("ignore", note = "secret")),
    "ignore"
  )
})

test_that("rows_*() raise dplyr's conditions for odd values of by, conflict and unmatched", {
  withr::local_envvar(
    DUCKPLYR_OUTPUT_ORDER = "TRUE",
    DUCKPLYR_FALLBACK_COLLECT = "0"
  )

  x <- tibble(a = 1:3, b = 1:3)
  y <- tibble(a = 2L, b = 1L)
  y_extra <- tibble(a = 2L, z = 1L)
  s4 <- methods::getGenerics()

  odd <- list(
    symbol = quote(a),
    call = quote(a + b),
    formula = ~a,
    quosure = rlang::quo(a),
    fun = function(x) x,
    primitive = sum,
    env = globalenv(),
    s4 = s4,
    null = NULL,
    list = list("a"),
    empty_list = list(),
    empty_chr = character(),
    na_chr = NA_character_,
    na = NA,
    lgl = TRUE,
    num = 1,
    int0 = integer(),
    factor = factor("a"),
    named = c(k = "a"),
    dup = c("a", "a"),
    missing_col = "zz",
    classed = structure("a", class = "foo"),
    df = tibble(a = "a"),
    join_by = dplyr::join_by(a)
  )

  cnd <- function(expr) {
    out <- rlang::catch_cnd(expr)
    list(class = class(out), message = if (!is.null(out)) conditionMessage(out))
  }

  for (name in names(odd)) {
    value <- odd[[name]]

    expect_identical(
      cnd(rows_insert(as_duckdb_tibble(x), y, by = value, conflict = "ignore")),
      cnd(rows_insert(x, y, by = value, conflict = "ignore")),
      info = paste("rows_insert(by = )", name)
    )
    expect_identical(
      cnd(rows_delete(
        as_duckdb_tibble(x),
        y,
        by = value,
        unmatched = "ignore"
      )),
      cnd(rows_delete(x, y, by = value, unmatched = "ignore")),
      info = paste("rows_delete(by = )", name)
    )
    expect_identical(
      cnd(rows_delete(
        as_duckdb_tibble(x),
        y_extra,
        by = value,
        unmatched = "ignore"
      )),
      cnd(rows_delete(x, y_extra, by = value, unmatched = "ignore")),
      info = paste("rows_delete(by = ), extra column", name)
    )
    expect_identical(
      cnd(rows_insert(as_duckdb_tibble(x), y, by = "a", conflict = value)),
      cnd(rows_insert(x, y, by = "a", conflict = value)),
      info = paste("rows_insert(conflict = )", name)
    )
    expect_identical(
      cnd(rows_delete(as_duckdb_tibble(x), y, by = "a", unmatched = value)),
      cnd(rows_delete(x, y, by = "a", unmatched = value)),
      info = paste("rows_delete(unmatched = )", name)
    )
    for (arg in c("copy", "in_place")) {
      args <- set_names(list(value), arg)
      expect_identical(
        cnd(inject(rows_append(as_duckdb_tibble(x), y, !!!args))),
        cnd(inject(rows_append(x, y, !!!args))),
        info = paste("rows_append()", arg, name)
      )
      expect_identical(
        cnd(inject(rows_insert(
          as_duckdb_tibble(x),
          y,
          by = "a",
          conflict = "ignore",
          !!!args
        ))),
        cnd(inject(rows_insert(x, y, by = "a", conflict = "ignore", !!!args))),
        info = paste("rows_insert()", arg, name)
      )
      expect_identical(
        cnd(inject(rows_delete(
          as_duckdb_tibble(x),
          y,
          by = "a",
          unmatched = "ignore",
          !!!args
        ))),
        cnd(inject(rows_delete(x, y, by = "a", unmatched = "ignore", !!!args))),
        info = paste("rows_delete()", arg, name)
      )
    }
  }
})

test_that("rows_*() raise dplyr's conditions for odd values of y", {
  withr::local_envvar(
    DUCKPLYR_OUTPUT_ORDER = "TRUE",
    DUCKPLYR_FALLBACK_COLLECT = "0"
  )

  x <- tibble(a = 1:3, b = 1:3)
  s4 <- methods::getGenerics()

  odd <- list(
    symbol = quote(a),
    formula = ~a,
    quosure = rlang::quo(a),
    fun = function(x) x,
    env = globalenv(),
    s4 = s4,
    null = NULL,
    list = list(a = 2L, b = 1L),
    empty_list = list(),
    chr = "a",
    na = NA,
    int0 = integer(),
    no_cols = tibble(),
    no_names = structure(list(2L, 1L), class = "data.frame", row.names = 1L),
    dup_names = tibble(a = 2L, a = 1L, .name_repair = "minimal"),
    na_names = structure(
      list(2L, 1L),
      names = c("a", NA),
      class = "data.frame",
      row.names = 1L
    ),
    empty_names = structure(
      list(2L, 1L),
      names = c("a", ""),
      class = "data.frame",
      row.names = 1L
    ),
    matrix = matrix(1:2, ncol = 2, dimnames = list(NULL, c("a", "b"))),
    df_col = tibble(a = 2L, b = tibble(c = 1L)),
    list_col = tibble(a = 2L, b = list(1L)),
    grouped = dplyr::group_by(tibble(a = 2L, b = 1L), a),
    rowwise = dplyr::rowwise(tibble(a = 2L, b = 1L))
  )

  # The message of some errors names the class of x: compare with dplyr on the same duckplyr frame
  cnd <- function(expr) {
    out <- rlang::catch_cnd(expr)
    list(class = class(out), message = if (!is.null(out)) conditionMessage(out))
  }
  forced <- function(expr) {
    withr::local_envvar(DUCKPLYR_FALLBACK_FORCE = "TRUE")
    cnd(expr)
  }

  for (name in names(odd)) {
    y <- odd[[name]]

    expect_identical(
      cnd(rows_append(as_duckdb_tibble(x), y)),
      forced(rows_append(as_duckdb_tibble(x), y)),
      info = paste("rows_append()", name)
    )
    for (by in list("a", NULL)) {
      expect_identical(
        cnd(rows_insert(as_duckdb_tibble(x), y, by = by, conflict = "ignore")),
        forced(rows_insert(
          as_duckdb_tibble(x),
          y,
          by = by,
          conflict = "ignore"
        )),
        info = paste("rows_insert()", name)
      )
      expect_identical(
        cnd(rows_delete(as_duckdb_tibble(x), y, by = by, unmatched = "ignore")),
        forced(rows_delete(
          as_duckdb_tibble(x),
          y,
          by = by,
          unmatched = "ignore"
        )),
        info = paste("rows_delete()", name)
      )
    }
  }
})

test_that("rows_*() force their arguments like dplyr", {
  withr::local_envvar(
    DUCKPLYR_OUTPUT_ORDER = "TRUE",
    DUCKPLYR_FALLBACK_LOG_DIR = withr::local_tempdir()
  )

  x <- tibble(a = 1:3, b = 1:3)
  y <- tibble(a = 2L, b = 1L)
  y_dbl <- tibble(a = 2, b = 1L)
  y_chr <- tibble(a = "x")

  # An argument that fails when it is evaluated must fail where dplyr evaluates it, or not at all,
  # and must not be evaluated twice ("restarting interrupted promise evaluation")
  cases <- exprs(
    rows_append(X, stop("boo"), in_place = TRUE),
    rows_append(X, stop("boo"), 1),
    rows_append(X, stop("boo")),
    rows_append(X, y, copy = stop("boo")),
    rows_append(X, y, in_place = stop("boo")),
    rows_append(X, y, 1, in_place = stop("boo")),
    rows_insert(X, y, by = stop("boo"), conflict = "ignore"),
    rows_insert(X, y, by = stop("boo"), in_place = TRUE),
    rows_insert(X, y, by = "a", conflict = stop("boo")),
    rows_insert(X, y, by = "zz", conflict = stop("boo")),
    rows_insert(X, y_dbl, by = "a", conflict = stop("boo")),
    rows_insert(X, y, by = "a", conflict = stop("boo"), copy = stop("copy")),
    rows_insert(X, y, by = "a", conflict = "ignore", copy = stop("boo")),
    rows_insert(X, stop("boo"), by = "a", conflict = "ignore"),
    rows_delete(X, y, by = stop("boo"), unmatched = "ignore"),
    rows_delete(X, y, by = "a", unmatched = stop("boo")),
    rows_delete(X, y_dbl, by = "a", unmatched = stop("boo")),
    rows_delete(X, y, by = "zz", unmatched = stop("boo")),
    rows_delete(X, y_chr, by = "a", unmatched = stop("boo")),
    rows_delete(X, stop("boo"), by = "a", unmatched = "ignore"),
    rows_delete(X, y, by = "a", unmatched = "ignore", copy = stop("boo")),
    rows_delete(X, y, by = "a", unmatched = "ignore", in_place = stop("boo"))
  )

  cnd <- function(expr, X) {
    out <- rlang::catch_cnd(eval(expr))
    list(class = class(out), message = if (!is.null(out)) conditionMessage(out))
  }

  # With and without fallback logging, which looks at the arguments too
  for (collect in c("0", "1")) {
    withr::local_envvar(DUCKPLYR_FALLBACK_COLLECT = collect)
    for (case in cases) {
      expect_identical(
        cnd(case, as_duckdb_tibble(x)),
        cnd(case, x),
        info = paste(collect, expr_deparse(case))
      )
    }
  }
})
