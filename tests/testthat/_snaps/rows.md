# rows_append() falls back if y lacks columns of x

    Code
      rows_append(as_duckdb_tibble(x, prudence = "stingy"), y)
    Condition
      Error in `rows_append()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * x and y must have the same columns with identical types
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.

# rows_append() raises dplyr's errors

    Code
      rows_append(as_duckdb_tibble(x), y)
    Condition
      Error in `rows_append()`:
      ! All columns in `y` must exist in `x`.
      i The following columns only exist in `y`: `c`.
    Code
      rows_append(as_duckdb_tibble(x), x, in_place = TRUE)
    Condition
      Error in `rows_append()`:
      ! Data frames only support `in_place = FALSE`.
    Code
      rows_append(as_duckdb_tibble(x), x, 1)
    Condition
      Error in `rows_append()`:
      ! `...` must be empty.
      x Problematic argument:
      * ..1 = 1
      i Did you forget to name an argument?
    Code
      rows_append(as_duckdb_tibble(x), list(a = 1L, b = "z"))
    Condition
      Error in `auto_copy()`:
      ! `x` and `y` must share the same src.
      i `x` is a <duckplyr_df/tbl_df/tbl/data.frame> object.
      i `y` is a list.
      i Set `copy = TRUE` if `y` can be copied to the same source as `x` (may be slow).

# rows_insert() falls back for the default conflict = 'error'

    Code
      rows_insert(as_duckdb_tibble(x), x, by = "k")
    Condition
      Error in `rows_insert()`:
      ! `y` can't contain keys that already exist in `x`.
      i The following rows in `y` have keys that already exist in `x`: `c(1, 2)`.
      i Use `conflict = "ignore"` if you want to ignore these `y` rows.
    Code
      rows_insert(as_duckdb_tibble(x), x, by = "k", conflict = "foo")
    Condition
      Error in `rows_insert()`:
      ! `conflict` must be one of "error" or "ignore", not "foo".

# rows_insert(conflict = 'ignore') falls back for copy, in_place, dots and a wrong by

    Code
      rows_insert(as_duckdb_tibble(x), x, by = "zz", conflict = "ignore")
    Condition
      Error in `rows_insert()`:
      ! All columns specified through `by` must exist in `x` and `y`.
      i The following columns are missing from `x`: `zz`.
    Code
      rows_insert(as_duckdb_tibble(x), x, by = c(a = "k"), conflict = "ignore")
    Condition
      Error in `rows_insert()`:
      ! `by` must be unnamed.
    Code
      rows_insert(as_duckdb_tibble(x), x, by = 1, conflict = "ignore")
    Condition
      Error in `rows_insert()`:
      ! `by` must be a character vector.
    Code
      rows_insert(as_duckdb_tibble(x), x, by = character(), conflict = "ignore")
    Condition
      Error in `rows_insert()`:
      ! `by` must specify at least 1 column.
    Code
      rows_insert(as_duckdb_tibble(x), x, conflict = "ignore", in_place = TRUE)
    Condition
      Error in `rows_insert()`:
      ! Data frames only support `in_place = FALSE`.
    Code
      rows_insert(as_duckdb_tibble(x), tibble(k = 1L, w = 1), by = "k", conflict = "ignore")
    Condition
      Error in `rows_insert()`:
      ! All columns in `y` must exist in `x`.
      i The following columns only exist in `y`: `w`.

# rows_delete() falls back for the default unmatched = 'error'

    Code
      rows_delete(as_duckdb_tibble(x), tibble(k = 3:4), by = "k")
    Condition
      Error in `rows_delete()`:
      ! `y` must contain keys that already exist in `x`.
      i The following rows in `y` have keys that don't exist in `x`: `c(2)`.
      i Use `unmatched = "ignore"` if you want to ignore these `y` rows.
    Code
      rows_delete(as_duckdb_tibble(x), y, by = "k", unmatched = "foo")
    Condition
      Error in `rows_delete()`:
      ! `unmatched` must be one of "error" or "ignore", not "foo".

# rows_delete(unmatched = 'ignore') falls back if the key types differ

    Code
      rows_delete(as_duckdb_tibble(x), tibble(k = "a"), by = "k", unmatched = "ignore")
    Condition
      Error in `rows_delete()`:
      ! Can't combine `x$k` <integer> and `y$k` <character>.

# rows_delete(unmatched = 'ignore') falls back for copy, in_place, dots and a wrong by

    Code
      rows_delete(as_duckdb_tibble(x), y, by = "v", unmatched = "ignore")
    Condition
      Error in `rows_delete()`:
      ! All columns specified through `by` must exist in `x` and `y`.
      i The following columns are missing from `y`: `v`.
    Code
      rows_delete(as_duckdb_tibble(x), y, by = c(a = "k"), unmatched = "ignore")
    Condition
      Error in `rows_delete()`:
      ! `by` must be unnamed.
    Code
      rows_delete(as_duckdb_tibble(x), y, by = "k", unmatched = "ignore", in_place = TRUE)
    Condition
      Error in `rows_delete()`:
      ! Data frames only support `in_place = FALSE`.
    Code
      rows_delete(as_duckdb_tibble(x), tibble(), unmatched = "ignore")
    Condition
      Error in `rows_delete()`:
      ! `y` must have at least one column.

