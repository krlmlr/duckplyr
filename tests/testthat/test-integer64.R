# These tests pin the behavior for `integer64` input and BIGINT output as it is today.
# They do not claim that it is the desired behavior, see tidyverse/duckplyr#609
# and the questions in https://github.com/krlmlr/duckplyr/pull/177.
#
# The class is set by hand so that the tests do not need the bit64 package.
# `structure(10, class = "integer64")` holds the bit pattern of the double 10,
# which is not the integer64 value 10.
# That is enough here: the tests only need the class to reach the check,
# and they compare the column with itself, never with a number.

test_that("duckdb_tibble() refuses integer64 columns", {
  # The wording is the duckdb package's and may change,
  # so only the stable part of the message is matched.
  expect_error(
    duckdb_tibble(x = structure(10, class = "integer64")),
    "to relational"
  )
  expect_error(
    as_duckdb_tibble(data.frame(x = structure(10, class = "integer64"))),
    "to relational"
  )
})

test_that("verbs on a data frame with an integer64 column fall back to dplyr", {
  withr::local_envvar(
    DUCKPLYR_FALLBACK_INFO = "TRUE",
    DUCKPLYR_FALLBACK_COLLECT = "0"
  )

  df <- tibble(x = structure(c(10, 20), class = "integer64"), y = 1:2)

  expect_message(
    out <- duckplyr_select(df, x),
    "to relational"
  )
  expect_identical(out$x, df$x)
})

test_that("BIGINT from Parquet is double, and agrees with dplyr below 2^53", {
  # The first translated call after `load_all()` fails in `rel_translate_lang()`,
  # see https://github.com/krlmlr/duckplyr/pull/43.
  # Remove this call once that is fixed.
  try(duckdb_tibble(a = 1) %>% mutate(b = a + 1), silent = TRUE)

  path <- withr::local_tempfile(fileext = ".parquet")
  read_sql_duckdb(
    "SELECT * FROM (VALUES (10::BIGINT, 1), (7::BIGINT, 1), (NULL, 2)) t(x, g)"
  ) %>%
    compute_parquet(path)

  duck <- read_parquet_duckdb(path, prudence = "stingy")
  df <- tibble(x = c(7, 10, NA), g = c(1L, 1L, 2L))

  expect_identical(duck %>% arrange(x) %>% collect(), df)
  expect_identical(
    duck %>% mutate(y = x + 1L, z = x > 8L) %>% arrange(x) %>% collect(),
    df %>% mutate(y = x + 1L, z = x > 8L) %>% arrange(x)
  )
  expect_identical(
    duck %>% summarise(s = sum(x), .by = g) %>% arrange(g) %>% collect(),
    df %>% summarise(s = sum(x), .by = g) %>% arrange(g)
  )
})

test_that("known defect: BIGINT above 2^53 is rounded when it is converted to R", {
  # This pins a silently lossy result, not a desired one, see
  # https://github.com/krlmlr/duckplyr/pull/177#issuecomment-8163698879.
  # When this test fails because the loss is gone or reported, adapt it.
  path <- withr::local_tempfile(fileext = ".parquet")
  read_sql_duckdb(
    "SELECT * FROM (VALUES (9007199254740992::BIGINT), (9007199254740993::BIGINT)) t(x)"
  ) %>%
    compute_parquet(path)

  duck <- read_parquet_duckdb(path, prudence = "stingy")
  df <- collect(duck)

  # Lossy: both values arrive as 2^53.
  expect_identical(df$x, c(2^53, 2^53))

  # DuckDB still tells them apart, so the result depends on where it is computed.
  expect_identical(duck %>% distinct(x) %>% collect() %>% nrow(), 2L)
  expect_identical(df %>% distinct(x) %>% nrow(), 1L)

  # The same holds for the number of rows of a join on that column.
  expect_identical(
    duck %>% left_join(duck, by = "x") %>% collect() %>% nrow(),
    2L
  )
  expect_identical(
    df %>% left_join(df, by = "x", relationship = "many-to-many") %>% nrow(),
    4L
  )
})
