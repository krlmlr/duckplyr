# a violated relationship is detected without a fallback

    Code
      inner_join(x, y, by = "k", relationship = "one-to-one")
    Condition
      Error:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 3 of `x` matches multiple rows in `y`.
    Code
      inner_join(x, y, by = "k", relationship = "many-to-one")
    Condition
      Error:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 3 of `x` matches multiple rows in `y`.
    Code
      inner_join(y, x, by = "k", relationship = "one-to-many")
    Condition
      Error:
      ! Each row in `y` must match at most 1 row in `x`.
      i Row 3 of `y` matches multiple rows in `x`.

# a violated relationship is the dplyr error for stingy frames

    Code
      left_join(x, y, by = "k", relationship = "one-to-one")
    Condition
      Error:
      ! Each row in `x` must match at most 1 row in `y`.
      i Row 4 of `x` matches multiple rows in `y`.
    Code
      left_join(x, y, by = "k", relationship = "one-to-many")
    Condition
      Error:
      ! Each row in `y` must match at most 1 row in `x`.
      i Row 4 of `y` matches multiple rows in `x`.
    Code
      left_join(x, y, by = "k", relationship = "one-to-none")
    Condition
      Error:
      ! `relationship` must be one of "one-to-one", "one-to-many", "many-to-one", or "many-to-many", not "one-to-none".
      i Did you mean "one-to-one"?

# relationship is validated

    Code
      left_join(x, x, by = "k", relationship = "one-to-none")
    Condition
      Error:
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

