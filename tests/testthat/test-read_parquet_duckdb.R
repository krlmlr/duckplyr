test_that("Roundtrip to Parquet works", {
  df <- tibble(a = 1:3, b = letters[4:6])

  path_parquet <- withr::local_tempfile(fileext = ".parquet")

  compute_parquet(df, path_parquet)
  out <- read_parquet_duckdb(path_parquet)

  expect_equal(collect(out), df)
})

test_that("Writing to Parquet works without materialization", {
  n_calls <- 0
  withr::local_options(duckdb.materialize_callback = function(...) {
    n_calls <<- n_calls + 1
  })

  df <- tibble(a = 1:3, b = letters[4:6])
  path_parquet <- withr::local_tempfile(fileext = ".parquet")

  out <- df %>%
    as_duckplyr_df_impl() %>%
    select(b, a) %>%
    compute_parquet(path_parquet)

  expect_equal(n_calls, 0)

  # Side effect
  nrow(out)
  expect_equal(n_calls, 1)

  expect_equal(collect(out), df[2:1])
  expect_equal(n_calls, 1)
})

test_that("Reading from Parquet and collecting", {
  n_calls <- 0
  withr::local_options(duckdb.materialize_callback = function(...) {
    n_calls <<- n_calls + 1
  })

  df <- tibble(a = 1:3, b = letters[4:6])
  path_parquet <- withr::local_tempfile(fileext = ".parquet")

  df %>%
    as_duckplyr_df_impl() %>%
    select(b, a) %>%
    compute_parquet(path_parquet)

  expect_equal(n_calls, 0)

  out <- read_parquet_duckdb(path_parquet)
  expect_equal(n_calls, 0)

  # Side effect
  nrow(out)
  expect_equal(n_calls, 1)

  collected <- collect(out)
  expect_equal(collected, df[2:1])
})

# tidyverse/duckplyr#849
test_that("ENUM columns written by DuckDB are read as strings, filters agree with dplyr", {
  path_parquet <- withr::local_tempfile(fileext = ".parquet")

  # Sorted, several row groups: exercises the pushdown of filters into the Parquet scan
  read_sql_duckdb(
    "SELECT
      (['house', 'president', 'senate'])[1 + (i // 4000)]::ENUM('senate', 'president', 'house') AS contest,
      i::INTEGER AS x
    FROM range(12000) t(i)",
    prudence = "stingy"
  ) %>%
    compute_parquet(path_parquet, options = list(row_group_size = 2048))

  data <- read_parquet_duckdb(path_parquet, prudence = "stingy")
  expect_type(collect(data)$contest, "character")

  expect_same_as_dplyr(data, function(.x) count(.x, contest))
  expect_same_as_dplyr(data, function(.x) filter(.x, contest == "president"))
  expect_same_as_dplyr(data, function(.x) filter(.x, contest != "president"))
  expect_same_as_dplyr(data, function(.x) filter(.x, contest < "president"))
  expect_same_as_dplyr(data, function(.x) {
    filter(.x, contest %in% c("president", "senate"))
  })
  expect_same_as_dplyr(data, function(.x) filter(.x, contest == "mayor"))
  expect_identical(
    nrow(collect(filter(data, contest == "president"))),
    4000L
  )

  # As in the report: `nrow()` on a frame with the default prudence
  thrifty <- read_parquet_duckdb(path_parquet)
  expect_identical(nrow(filter(thrifty, contest == "president")), 4000L)
})

# tidyverse/duckplyr#849
test_that("factors written by arrow are read as strings, filters agree with dplyr", {
  skip_if_not_installed("arrow")

  path_parquet <- withr::local_tempfile(fileext = ".parquet")

  df <- tibble(
    contest = factor(
      rep(c("house", "president", NA, "senate"), each = 3000),
      levels = c("senate", "president", "house", "unused")
    ),
    ord = factor(
      rep(c("lo", "mid", "hi"), 4000),
      levels = c("lo", "mid", "hi"),
      ordered = TRUE
    ),
    x = seq_len(12000)
  )
  # Dictionary encoded, several row groups
  arrow::write_parquet(df, path_parquet, chunk_size = 2048)

  data <- read_parquet_duckdb(path_parquet, prudence = "stingy")
  expect_type(collect(data)$contest, "character")
  expect_type(collect(data)$ord, "character")

  expect_same_as_dplyr(data, function(.x) count(.x, contest))
  expect_same_as_dplyr(data, function(.x) count(.x, ord))
  expect_same_as_dplyr(data, function(.x) filter(.x, contest == "president"))
  expect_same_as_dplyr(data, function(.x) filter(.x, contest != "president"))
  expect_same_as_dplyr(data, function(.x) filter(.x, is.na(contest)))
  expect_same_as_dplyr(data, function(.x) {
    filter(.x, contest %in% c("president", "senate"))
  })
  expect_same_as_dplyr(data, function(.x) filter(.x, ord < "lo"))
  expect_same_as_dplyr(data, function(.x) filter(.x, ord == "mid", x > 6000))
  expect_identical(
    nrow(collect(filter(data, contest == "president"))),
    3000L
  )
})
