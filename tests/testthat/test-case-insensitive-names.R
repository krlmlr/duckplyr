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
  withr::local_envvar(c(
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
