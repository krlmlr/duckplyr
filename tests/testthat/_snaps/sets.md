# set operations still reject incompatible types

    Code
      union_all(duckdb_tibble(a = TRUE), duckdb_tibble(a = "x"))
    Condition
      Error in `union_all()`:
      ! `x` and `y` are not compatible.
      x Incompatible types for column `a`: logical vs character.
    Code
      union_all(duckdb_tibble(a = 1), duckdb_tibble(a = "x"))
    Condition
      Error in `union_all()`:
      ! `x` and `y` are not compatible.
      x Incompatible types for column `a`: double vs character.
    Code
      intersect(duckdb_tibble(a = 1, .prudence = "stingy"), duckdb_tibble(a = "x",
        .prudence = "stingy"))
    Condition
      Error in `intersect()`:
      ! `x` and `y` are not compatible.
      x Incompatible types for column `a`: double vs character.
    Code
      union_all(duckdb_tibble(a = TRUE, .prudence = "stingy"), duckdb_tibble(a = "x",
        .prudence = "stingy"))
    Condition
      Error in `union_all()`:
      ! `x` and `y` are not compatible.
      x Incompatible types for column `a`: logical vs character.

