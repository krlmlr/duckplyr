# creating a duckplyr frame with names that differ only by case fails with a clear error

    Code
      duckdb_tibble(value = 1, VALUE = 2)
    Condition
      Error in `duckdb_tibble()`:
      ! Can't convert a data frame with column names that differ only by case to DuckDB.
      i Column names are case-insensitive in DuckDB.
    Code
      as_duckdb_tibble(tibble(value = 1, VALUE = 2, Value = 3))
    Condition
      Error in `as_duckdb_tibble()`:
      ! Can't convert a data frame with column names that differ only by case to DuckDB.
      i Column names are case-insensitive in DuckDB.
    Code
      as_duckdb_tibble(tibble(value = 1, VALUE = 2), prudence = "stingy")
    Condition
      Error in `as_duckdb_tibble()`:
      ! Can't convert a data frame with column names that differ only by case to DuckDB.
      i Column names are case-insensitive in DuckDB.

# verbs on a plain data frame with names that differ only by case still fall back

    Code
      out <- filter(df, value > 1)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `filter()`:
      ! Can't convert a data frame with column names that differ only by case to DuckDB.
      i Column names are case-insensitive in DuckDB.

