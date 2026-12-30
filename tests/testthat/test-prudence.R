test_that("stingy duckplyr frames will collect", {
  tbl <- duckdb_tibble(a = 1, .prudence = "stingy")
  expect_identical(
    collect(tbl),
    tibble(a = 1)
  )
})

test_that("lavish duckplyr frames are converted to data frames", {
  tbl <- duckdb_tibble(a = 1)
  expect_identical(
    as.data.frame(tbl),
    data.frame(a = 1)
  )
})

test_that("stingy duckplyr frames are converted to data frames", {
  tbl <- duckdb_tibble(a = 1, .prudence = "stingy")
  expect_identical(
    as.data.frame(tbl),
    data.frame(a = 1)
  )
})

test_that("lavish duckplyr frames are converted to tibbles", {
  tbl <- duckdb_tibble(a = 1)
  expect_identical(
    as_tibble(tbl),
    tibble(a = 1)
  )
})

test_that("stingy duckplyr frames are converted to tibbles", {
  tbl <- duckdb_tibble(a = 1, .prudence = "stingy")
  expect_identical(
    as_tibble(tbl),
    tibble(a = 1)
  )
})

test_that("prudence after operation with failure", {
  df <- duckdb_tibble(x = 1:10, .prudence = c(rows = 5))
  out <- df %>%
    count(x)

  expect_identical(get_prudence_duckplyr_df(out), c(rows = 5))
  expect_error(nrow(out))
})

test_that("prudence after operation with success", {
  df <- duckdb_tibble(x = 1:10, .prudence = c(rows = 5))
  out <- df %>%
    count()

  expect_identical(get_prudence_duckplyr_df(out), c(rows = 5))
  expect_error(nrow(out), NA)
})

test_that("prudence after summarise() with success", {
  df <- duckdb_tibble(x = 1:10, .prudence = c(rows = 5))
  out <- df %>%
    summarise(n())

  expect_identical(get_prudence_duckplyr_df(out), c(rows = 5))
  expect_error(nrow(out), NA)
})

test_that("mutate(n()) works with stingy duckplyr frames", {
  df <- duckdb_tibble(a = 1:3, b = c(1, 1, 2), .prudence = "stingy")

  out <- df %>% mutate(n = n(), .by = b)
  expect_s3_class(out, "duckplyr_df")
  expect_identical(collect(out)$n, c(2L, 2L, 1L))

  out2 <- df %>% mutate(n = n())
  expect_s3_class(out2, "duckplyr_df")
  expect_identical(collect(out2)$n, c(3L, 3L, 3L))
})

test_that("fallback error for a stingy duckplyr frame", {
  df <- duckdb_tibble(a = 1:3, .prudence = "stingy")

  expect_snapshot(error = TRUE, {
    df %>% mutate(b = nchar(a))
  })
})

test_that("fallback error for a thrifty duckplyr frame that is too large", {
  # The message must not depend on number formatting options
  local_options(OutDec = ",", warn = 2)

  # Thrifty is the default for read_sql_duckdb()
  df <- read_sql_duckdb("SELECT range AS a FROM range(1000001)")
  expect_identical(get_prudence_duckplyr_df(df), "thrifty")

  expect_snapshot(error = TRUE, {
    df %>% mutate(b = nchar(a))
  })

  # Small enough: falls back to dplyr
  small <- read_sql_duckdb("SELECT range AS a FROM range(3)")
  expect_identical(
    small %>% mutate(b = nchar(a)) %>% collect(),
    tibble(a = c(0, 1, 2), b = 1L)
  )
})

test_that("fallback error for custom prudence limits", {
  df_rows <- duckdb_tibble(a = 1:10, .prudence = c(rows = 5))
  df_cells <- duckdb_tibble(a = 1:10, b = 1, c = 2, .prudence = c(cells = 10))

  expect_snapshot(error = TRUE, {
    df_rows %>% mutate(b = nchar(a))
    df_cells %>% mutate(d = nchar(a))
  })
})

test_that("fallback error for a thrifty duckplyr frame on a remote file", {
  # A URL counts as remote, file:// needs no network
  path <- withr::local_tempfile(fileext = ".csv")
  write.csv(data.frame(a = 1:2000), path, row.names = FALSE)
  df <- read_csv_duckdb(paste0("file://", path))

  expect_snapshot(error = TRUE, {
    df %>% mutate(b = nchar(a))
  })
})

test_that("fallback error if materialization fails for another reason", {
  df <- read_sql_duckdb(
    "SELECT CASE WHEN range = 5 THEN error('{boom}') ELSE range END AS a
     FROM range(10)"
  )

  expect_snapshot(error = TRUE, {
    df %>% mutate(b = nchar(a))
  })
})

test_that("fallback error for a lavish frame that cannot be materialized", {
  df <- read_sql_duckdb(
    "SELECT CASE WHEN range = 5 THEN error('{boom}') ELSE range END AS a
     FROM range(10)",
    prudence = "lavish"
  )
  expect_identical(get_prudence_duckplyr_df(df), "lavish")

  expect_snapshot(error = TRUE, {
    df %>% mutate(b = nchar(a))
  })
})
