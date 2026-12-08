# joins still reject incompatible key types

    Code
      left_join(duckdb_tibble(a = 1), duckdb_tibble(a = "x"), by = "a")
    Condition
      Error in `left_join()`:
      ! Can't join `x$a` with `y$a` due to incompatible types.
      i `x$a` is a <double>.
      i `y$a` is a <character>.
    Code
      left_join(duckdb_tibble(a = TRUE), duckdb_tibble(a = "x"), by = "a")
    Condition
      Error in `left_join()`:
      ! Can't join `x$a` with `y$a` due to incompatible types.
      i `x$a` is a <logical>.
      i `y$a` is a <character>.
    Code
      semi_join(duckdb_tibble(a = 1), duckdb_tibble(a = "x"), by = "a")
    Condition
      Error in `semi_join()`:
      ! Can't join `x$a` with `y$a` due to incompatible types.
      i `x$a` is a <double>.
      i `y$a` is a <character>.

# joins explain unreadable all-NA logical keys

    Code
      left_join(duckdb_tibble(a = NA, .prudence = "stingy"), duckdb_tibble(a = "x",
        .prudence = "stingy"), by = "a")
    Condition
      Error in `left_join()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error:
      ! Can't check if join keys are compatible.
      i The logical column `x$a` could not be read to check if it only contains missing values, because materialization is restricted for this duckplyr frame.

# joins name the side and column of unreadable logical keys

    Code
      left_join(duckdb_tibble(k = "x", .prudence = "stingy"), duckdb_tibble(z = NA,
        .prudence = "stingy"), by = c(k = "z"))
    Condition
      Error in `left_join()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error:
      ! Can't check if join keys are compatible.
      i The logical column `y$z` could not be read to check if it only contains missing values, because materialization is restricted for this duckplyr frame.

