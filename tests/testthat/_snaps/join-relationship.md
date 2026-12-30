# a violated relationship is detected without a fallback

    Code
      inner_join(x, y, by = "k", relationship = "one-to-one")
    Condition
      Error in `inner_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 3 of `x` matches multiple rows in `y`.
    Code
      inner_join(x, y, by = "k", relationship = "many-to-one")
    Condition
      Error in `inner_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 3 of `x` matches multiple rows in `y`.
    Code
      inner_join(y, x, by = "k", relationship = "one-to-many")
    Condition
      Error in `inner_join()`:
      ! Each row in `y` must match at most 1 row in `x`.
      i Row 3 of `y` matches multiple rows in `x`.

# a violated relationship is the dplyr error for stingy frames

    Code
      left_join(x, y, by = "k", relationship = "one-to-one")
    Condition
      Error in `left_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 4 of `x` matches multiple rows in `y`.
    Code
      left_join(x, y, by = "k", relationship = "one-to-many")
    Condition
      Error in `left_join()`:
      ! Each row in `y` must match at most 1 row in `x`.
      i Row 4 of `y` matches multiple rows in `x`.
    Code
      left_join(x, y, by = "k", relationship = "one-to-none")
    Condition
      Error in `left_join()`:
      ! `relationship` must be one of "one-to-one", "one-to-many", "many-to-one", or "many-to-many", not "one-to-none".
      i Did you mean "one-to-one"?

# relationship is validated

    Code
      left_join(x, x, by = "k", relationship = "one-to-none")
    Condition
      Error in `left_join()`:
      ! `relationship` must be one of "one-to-one", "one-to-many", "many-to-one", or "many-to-many", not "one-to-none".
      i Did you mean "one-to-one"?

# relationship in a non-equality join falls back to dplyr

    Code
      inner_join(x, y, by = join_by(k >= k), relationship = "many-to-one")
    Condition
      Error in `rel_try()`:
      ! Fallback not available with `DUCKPLYR_FORCE`.
      i `relationship` not supported for non-equality joins

# relationship in a non-equality join and stingy frames

    Code
      inner_join(x, y, by = join_by(k >= k), relationship = "one-to-many")
    Condition
      Error in `inner_join()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * `relationship` not supported for non-equality joins
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.

# a violation names the same row as dplyr where dplyr takes over

    Code
      left_join(as_duckdb_tibble(x1), as_duckdb_tibble(y1), by = "k", relationship = "one-to-many")
    Condition
      Error in `left_join()`:
      ! Each row in `y` must match at most 1 row in `x`.
      i Row 4 of `y` matches multiple rows in `x`.
    Code
      left_join(as_duckdb_tibble(x2), as_duckdb_tibble(y2), by = "k", relationship = "one-to-one")
    Condition
      Error in `left_join()`:
      ! Each row in `y` must match at most 1 row in `x`.
      i Row 5 of `y` matches multiple rows in `x`.

# a violation without a fallback has the class and the call of dplyr

    Code
      left_join(x, y, by = "k", relationship = "one-to-one")
    Condition
      Error in `left_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 5 of `x` matches multiple rows in `y`.
    Code
      wrapper(relationship = "one-to-one")
    Condition
      Error in `left_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 5 of `x` matches multiple rows in `y`.
    Code
      wrapper(relationship = "one-to-many")
    Condition
      Error in `left_join()`:
      ! Each row in `y` must match at most 1 row in `x`.
      i Row 5 of `y` matches multiple rows in `x`.
    Code
      wrapper(relationship = "one-to-none")
    Condition
      Error in `left_join()`:
      ! `relationship` must be one of "one-to-one", "one-to-many", "many-to-one", or "many-to-many", not "one-to-none".
      i Did you mean "one-to-one"?
    Code
      right_join(x, y, by = "k", relationship = "many-to-one")
    Condition
      Error in `right_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 5 of `x` matches multiple rows in `y`.
    Code
      inner_join(x, y, by = "k", relationship = "many-to-one")
    Condition
      Error in `inner_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 5 of `x` matches multiple rows in `y`.
    Code
      full_join(x, y, by = "k", relationship = "many-to-one")
    Condition
      Error in `full_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 5 of `x` matches multiple rows in `y`.

---

    Code
      left_join(x, z, by = join_by(k == j), relationship = "many-to-one")
    Condition
      Error in `left_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 5 of `x` matches multiple rows in `y`.

---

    Code
      wrapper(relationship = "one-to-one")
    Condition
      Error in `left_join()`:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 1 of `x` matches multiple rows in `y`.
    Code
      wrapper(relationship = "one-to-none")
    Condition
      Error in `left_join()`:
      ! `relationship` must be one of "one-to-one", "one-to-many", "many-to-one", or "many-to-many", not "one-to-none".
      i Did you mean "one-to-one"?

# an invalid relationship is reported before the join is looked at

    Code
      inner_join(x, x, by = join_by(k >= k), relationship = "one-to-none")
    Condition
      Error in `inner_join()`:
      ! `relationship` must be one of "one-to-one", "one-to-many", "many-to-one", or "many-to-many", not "one-to-none".
      i Did you mean "one-to-one"?
    Code
      inner_join(x, x, by = join_by(k >= k), relationship = 1)
    Condition
      Error in `inner_join()`:
      ! `relationship` must be a string or character vector.

