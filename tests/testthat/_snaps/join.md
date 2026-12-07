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

