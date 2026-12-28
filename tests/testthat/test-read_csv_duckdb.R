test_that("Roundtrip to CSV works", {
  df <- tibble(a = 1:3, b = letters[4:6])

  path_csv <- withr::local_tempfile(fileext = ".csv")

  write.csv(df, path_csv, row.names = FALSE)
  out <- read_csv_duckdb(path_csv)

  expect_equal(collect(out), df)
})

test_that("Roundtrip to multiple CSV works", {
  df1 <- tibble(a = 1:3, b = letters[4:6])
  path_csv1 <- withr::local_tempfile(fileext = ".csv")
  write.csv(df1, path_csv1, row.names = FALSE)

  df2 <- tibble(a = 4:6, b = letters[7:9])
  path_csv2 <- withr::local_tempfile(fileext = ".csv")
  write.csv(df2, path_csv2, row.names = FALSE)

  out <- read_csv_duckdb(c(path_csv1, path_csv2))

  expect_equal(collect(out), bind_rows(df1, df2))
})

test_that("Column types can be specified positionally", {
  df <- tibble(a = 1:3, b = letters[4:6])

  path_csv <- withr::local_tempfile(fileext = ".csv")
  write.csv(df, path_csv, row.names = FALSE)

  out <- read_csv_duckdb(
    path_csv,
    options = list(types = list(c("VARCHAR", "VARCHAR")))
  )

  result <- collect(out)
  expect_equal(result$a, c("1", "2", "3"))
  expect_equal(result$b, c("d", "e", "f"))
})

test_that("Column types can be specified by name", {
  df <- tibble(a = 1:3, b = letters[4:6], c = c(1.5, 2, 3))

  path_csv <- withr::local_tempfile(fileext = ".csv")
  write.csv(df, path_csv, row.names = FALSE)

  # Not in the order of the file, to tell matching by name from by position
  out <- read_csv_duckdb(
    path_csv,
    options = list(
      types = data.frame(c = "VARCHAR", b = "VARCHAR", a = "DOUBLE")
    )
  )

  result <- collect(out)
  expect_identical(result$a, c(1, 2, 3))
  expect_identical(result$b, c("d", "e", "f"))
  expect_identical(result$c, c("1.5", "2", "3"))
})

test_that("Column types can be specified by name for a subset of columns", {
  df <- tibble(a = 1:3, b = letters[4:6], c = c(1.5, 2, 3))

  path_csv <- withr::local_tempfile(fileext = ".csv")
  write.csv(df, path_csv, row.names = FALSE)

  out <- read_csv_duckdb(
    path_csv,
    options = list(types = data.frame(c = "VARCHAR"))
  )

  result <- collect(out)
  # Auto-detected, as without `types`
  expect_identical(result$a, c(1, 2, 3))
  expect_identical(result$b, c("d", "e", "f"))
  expect_identical(result$c, c("1.5", "2", "3"))
})

test_that("Column types by name fail for a column that is not in the file", {
  df <- tibble(a = 1:3, b = letters[4:6])

  path_csv <- withr::local_tempfile(fileext = ".csv")
  write.csv(df, path_csv, row.names = FALSE)

  expect_error(
    read_csv_duckdb(
      path_csv,
      options = list(types = data.frame(zzz = "VARCHAR"))
    ),
    "zzz.*do not exist"
  )
})
