test_that("compute()", {
  set.seed(20241230)

  df <- duckdb_tibble(x = c(1, 2))
  out <- compute(df)
  expect_snapshot(transform = scrub_plan, {
    duckdb_rel_from_df(out)
  })

  expect_identical(out, as_duckdb_tibble(df))
  expect_false(is_prudent_duckplyr_df(out))
})

test_that("prudence with failure", {
  set.seed(20250124)

  df <- duckdb_tibble(x = 1:10, .prudence = c(rows = 5))
  out <- compute(df)

  expect_identical(collect(out), collect(df))
  expect_identical(get_prudence_duckplyr_df(out), c(rows = 5))

  expect_error(nrow(out))
})

test_that("prudence with success", {
  set.seed(20250126)

  df <- duckdb_tibble(x = 1:10, .prudence = c(rows = 20))
  out <- compute(df)

  expect_identical(collect(out), collect(df))
  expect_identical(get_prudence_duckplyr_df(out), c(rows = 20))

  expect_error(nrow(out), NA)
})

test_that("compute() with a foreign connection fails before creating a table", {
  con <- withr::local_db_connection(DBI::dbConnect(duckdb::duckdb()))
  DBI::dbWriteTable(con, "mt", data.frame(a = 1:3))

  df <- read_sql_duckdb("FROM mt", con = con)

  expect_snapshot(error = TRUE, {
    compute(df, name = "foreign_named")
  })
  expect_error(compute(df), "default connection")
  # Derived relations keep their connection
  expect_error(
    compute(filter(df, a > 1L), name = "foreign_named"),
    "default connection"
  )

  expect_identical(DBI::dbListTables(con), "mt")
})

test_that("compute() with a foreign connection never reads an unrelated table", {
  con <- withr::local_db_connection(DBI::dbConnect(duckdb::duckdb()))
  DBI::dbWriteTable(con, "mt", data.frame(a = 1:3))

  name <- unique_table_name("foreign_")
  db_exec(paste0("CREATE TABLE ", name, " AS SELECT 42 AS wrong"))
  withr::defer(db_exec(paste0("DROP TABLE ", name)))

  df <- read_sql_duckdb("FROM mt", con = con)

  expect_error(compute(df, name = name), "default connection")
  expect_identical(DBI::dbListTables(con), "mt")
})

test_that("compute() with a second connection to the default database fails", {
  con <- withr::local_db_connection(
    DBI::dbConnect(get_default_duckdb_connection()@driver)
  )

  df <- read_sql_duckdb("SELECT 1 AS a", con = con)

  expect_error(compute(df), "default connection")
  expect_identical(
    DBI::dbGetQuery(
      con,
      "SELECT count(*) AS n FROM duckdb_tables() WHERE temporary"
    )$n,
    0
  )
})

test_that("compute() with a name works on the default connection", {
  name <- unique_table_name("named_")
  withr::defer(db_exec(paste0("DROP TABLE IF EXISTS ", name)))

  df <- read_sql_duckdb("SELECT 1 AS a")
  out <- compute(df, name = name)

  expect_identical(collect(out), tibble(a = 1L))
  expect_identical(
    collect(read_sql_duckdb(paste0("FROM ", name))),
    tibble(a = 1L)
  )
})

test_that("compute() accepts frames that belong to the default connection", {
  path <- tempfile(fileext = ".parquet")
  withr::defer(unlink(path))
  compute_parquet(duckdb_tibble(a = 1:3), path)

  # File reader
  out <- compute(read_parquet_duckdb(path))
  expect_identical(collect(out), tibble(a = 1:3))

  # Materialized frame
  df <- duckdb_tibble(a = 1:3)
  expect_identical(nrow(df), 3L)
  out <- compute(df)
  expect_identical(collect(out), tibble(a = 1:3))

  # Foreign frame after collect()
  con <- withr::local_db_connection(DBI::dbConnect(duckdb::duckdb()))
  DBI::dbWriteTable(con, "mt", data.frame(a = 1:3))
  df <- collect(read_sql_duckdb("FROM mt", con = con))
  out <- compute(df)
  expect_identical(collect(out), tibble(a = 1:3))
  expect_identical(DBI::dbListTables(con), "mt")
})
