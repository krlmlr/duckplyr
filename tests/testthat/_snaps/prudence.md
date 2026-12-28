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
      ! This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame that is too large to materialize (limit: 1,000,000 cells).
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.

# fallback error names custom prudence limits

    Code
      df_rows %>% mutate(b = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame that is too large to materialize (limit: 5 rows).
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.
    Code
      df_both %>% mutate(b = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame that is too large to materialize (limits: 10 cells, 50 rows).
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.
    Code
      df_one %>% mutate(b = nchar(a))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame that is too large to materialize (limit: 1 row).
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate function `nchar()`.

