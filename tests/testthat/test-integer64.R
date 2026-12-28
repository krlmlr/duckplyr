# These tests pin the behavior for `integer64` input and BIGINT output as it is today.
# They do not claim that it is the desired behavior, see tidyverse/duckplyr#609.
# The class is set by hand so that the tests do not need the bit64 package.

test_that("duckdb_tibble() refuses integer64 columns", {
  expect_snapshot(error = TRUE, {
    duckdb_tibble(x = structure(10, class = "integer64"))
  })
  expect_snapshot(error = TRUE, {
    as_duckdb_tibble(data.frame(x = structure(10, class = "integer64")))
  })
})

test_that("verbs on a data frame with an integer64 column fall back to dplyr", {
  withr::local_envvar(
    DUCKPLYR_FALLBACK_INFO = "TRUE",
    DUCKPLYR_FALLBACK_COLLECT = "0"
  )

  df <- tibble(x = structure(c(10, 20), class = "integer64"), y = 1:2)

  expect_message(
    out <- duckplyr_select(df, x),
    "Can't convert column `x` to relational"
  )
  expect_identical(out$x, df$x)
})

test_that("BIGINT from Parquet is double, and agrees with dplyr below 2^53", {
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0(
    "COPY (SELECT * FROM (VALUES (10::BIGINT, 1), (7::BIGINT, 1), (NULL, 2)) t(x, g)) ",
    "TO '",
    path,
    "' (FORMAT PARQUET)"
  ))

  duck <- read_parquet_duckdb(path, prudence = "stingy")
  df <- tibble(x = c(10, 7, NA), g = c(1L, 1L, 2L))

  expect_identical(collect(duck), df)
  expect_identical(
    duck %>% mutate(y = x + 1L, z = x > 8L) %>% collect(),
    df %>% mutate(y = x + 1L, z = x > 8L)
  )
  expect_identical(
    duck %>% summarise(s = sum(x), .by = g) %>% arrange(g) %>% collect(),
    df %>% summarise(s = sum(x), .by = g) %>% arrange(g)
  )
})

test_that("BIGINT above 2^53 is rounded when it is converted to R", {
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0(
    "COPY (SELECT * FROM (VALUES (9007199254740992::BIGINT), (9007199254740993::BIGINT)) t(x)) ",
    "TO '",
    path,
    "' (FORMAT PARQUET)"
  ))

  duck <- read_parquet_duckdb(path, prudence = "stingy")

  # Lossy: both values arrive as 2^53.
  expect_identical(collect(duck)$x, c(2^53, 2^53))

  # DuckDB still tells them apart, so the result depends on where it is computed.
  expect_identical(duck %>% distinct(x) %>% collect() %>% nrow(), 2L)
  expect_identical(duck %>% collect() %>% distinct(x) %>% nrow(), 1L)
})
