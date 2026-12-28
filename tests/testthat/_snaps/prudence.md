# fallback error for a stingy duckplyr frame

    Code
      df %>% mutate(b = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.

# fallback error for a thrifty duckplyr frame that is too large

    Code
      df %>% mutate(b = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame.
      x Materialization would result in more than 1000000 rows.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.

# fallback error for custom prudence limits

    Code
      df_rows %>% mutate(b = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame.
      x Materialization would result in more than 5 rows.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.
    Code
      df_cells %>% mutate(d = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame.
      x Materialization would result in more than 3 rows.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.

# fallback error for a thrifty duckplyr frame on a remote file

    Code
      df %>% mutate(b = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame.
      x Materialization would result in more than 1000 rows.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.

# fallback error if materialization fails for another reason

    Code
      df %>% mutate(b = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame.
      x GetQueryResult: Error evaluating duckdb query: Invalid Input Error: {boom}
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.

# fallback error for a lavish frame that cannot be materialized

    Code
      df %>% mutate(b = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a lavish duckplyr frame that could not be materialized.
      x GetQueryResult: Error evaluating duckdb query: Invalid Input Error: {boom}
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.

