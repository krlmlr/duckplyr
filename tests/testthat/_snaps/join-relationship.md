# a violated relationship is detected without a fallback

    Code
      inner_join(x, y, by = "k", relationship = "one-to-one")
    Condition
      Error:
      ! Each row in `x` must match at most 1 row in `y`.
    Code
      inner_join(x, y, by = "k", relationship = "many-to-one")
    Condition
      Error:
      ! Each row in `x` must match at most 1 row in `y`.
    Code
      inner_join(y, x, by = "k", relationship = "one-to-many")
    Condition
      Error:
      ! Each row in `y` must match at most 1 row in `x`.

# relationship is validated

    Code
      left_join(x, x, by = "k", relationship = "one-to-none")
    Condition
      Error in `left_join()`:
      ! `relationship` must be one of "one-to-one", "one-to-many", "many-to-one", or "many-to-many", not "one-to-none".
      i Did you mean "one-to-one"?

# relationship in a non-equi join falls back to dplyr

    Code
      inner_join(x, y, by = join_by(k >= k), relationship = "many-to-one")
    Condition
      Error:
      ! `relationship` not supported for non-equi joins

