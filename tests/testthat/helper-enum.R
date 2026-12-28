# A frame as it results from reading a DuckDB table with ENUM columns:
# `ord` and `f2` are factors with different levels, `ord` has missing values.
enum_duckdb_tibble <- function(prudence) {
  read_sql_duckdb(
    "SELECT
      (['mid', 'lo', 'hi', NULL])[1 + (i % 4)]::ENUM('lo', 'mid', 'hi') AS ord,
      (['b', 'a', 'c'])[1 + (i % 3)]::ENUM('c', 'b', 'a') AS f2,
      (['lo', 'mid', 'x'])[1 + (i % 3)] AS s,
      i::INTEGER AS x
    FROM range(24) t(i)",
    prudence = prudence
  )
}

# The verb gives the same result on the duckplyr frame and with dplyr on the collected data.
# With a stingy frame, this also shows that there is no fallback.
expect_same_as_dplyr <- function(data, fn) {
  expected <- fn(as_tibble(collect(data)))
  actual <- as_tibble(collect(fn(data)))
  testthat::expect_identical(actual, expected)
}
