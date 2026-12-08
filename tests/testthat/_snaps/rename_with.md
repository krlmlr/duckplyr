# rename_with() errors are snapshotted

    Code
      rename_with(duck, ~ rep_along(.x, "X"))
    Condition
      Error in `rename_with()`:
      ! Names must be unique.
      x These names are duplicated:
        * "X" at locations 1 and 2.
    Code
      rename_with(duck, ~1L, a)
    Condition
      Error in `rename_with()`:
      ! `.fn` must return a character vector, not an integer.
    Code
      rename_with(duck, ~ c("x", "y", "z"))
    Condition
      Error in `rename_with()`:
      ! `.fn` must return a vector of length 2, not 3.
    Code
      rename_with(duck, toupper, c(y = a))
    Condition
      Error in `rename_with()`:
      ! Can't rename variables in this context.

