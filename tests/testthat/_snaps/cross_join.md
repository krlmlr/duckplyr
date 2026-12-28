# cross_join() falls back for inputs without columns

    Code
      cross_join(duckdb_tibble(!!!x, .prudence = "stingy"), y)
    Condition
      Error in `cross_join()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * No columns in `x` or `y`
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.

# cross_join() raises the errors of dplyr

    Code
      cross_join(duckdb_tibble(!!!x), y, suffix = "_z")
    Condition
      Error in `cross_join()`:
      ! `suffix` must be a character vector of length 2, not the string "_z" of length 1.
    Code
      cross_join(duckdb_tibble(!!!x), y, by = "a")
    Condition
      Error in `cross_join()`:
      ! `...` must be empty.
      x Problematic argument:
      * by = "a"
    Code
      cross_join(duckdb_tibble(!!!x), tibble(b = 1, b = 2, .name_repair = "minimal"))
    Condition
      Error in `cross_join()`:
      ! Input columns in `y` must be unique.
      x Problem with `b`.
    Code
      cross_join(duckdb_tibble(!!!x), 1:3)
    Condition
      Error in `auto_copy()`:
      ! `x` and `y` must share the same src.
      i `x` is a <duckplyr_df/tbl_df/tbl/data.frame> object.
      i `y` is an integer vector.
      i Set `copy = TRUE` if `y` can be copied to the same source as `x` (may be slow).

