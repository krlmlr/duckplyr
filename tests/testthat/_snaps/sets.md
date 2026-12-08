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

# set operations explain unreadable all-NA logical columns

    Code
      union_all(duckdb_tibble(a = NA, .prudence = "stingy"), duckdb_tibble(a = "x",
        .prudence = "stingy"))
    Condition
      Error in `union_all()`:
      ! `x` and `y` are not compatible.
      x Incompatible types for column `a`: logical vs character.
      i The logical column `a` in `x` could not be read to check if it only contains missing values, because materialization is restricted for this duckplyr frame.

# set operations explain all-NA logical columns over the thrifty limit

    Code
      union_all(x, duckdb_tibble(a = "x"))
    Condition
      Error in `union_all()`:
      ! `x` and `y` are not compatible.
      x Incompatible types for column `a`: logical vs character.
      i The logical column `a` in `x` could not be read to check if it only contains missing values, because materialization is restricted for this duckplyr frame.
    Code
      union_all(duckdb_tibble(a = "x"), x)
    Condition
      Error in `union_all()`:
      ! `x` and `y` are not compatible.
      x Incompatible types for column `a`: character vs logical.
      i The logical column `a` in `y` could not be read to check if it only contains missing values, because materialization is restricted for this duckplyr frame.

