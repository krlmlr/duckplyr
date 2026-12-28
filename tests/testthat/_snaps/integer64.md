# duckdb_tibble() refuses integer64 columns

    Code
      duckdb_tibble(x = structure(10, class = "integer64"))
    Condition
      Error in `duckdb_rel_from_df()`:
      ! Can't convert column `x` to relational.

---

    Code
      as_duckdb_tibble(data.frame(x = structure(10, class = "integer64")))
    Condition
      Error in `duckdb_rel_from_df()`:
      ! Can't convert column `x` to relational.

