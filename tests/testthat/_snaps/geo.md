# sf objects are rejected with an error

    Code
      as_duckdb_tibble(pts)
    Condition
      Error in `duckdb_rel_from_df()`:
      ! Can't convert column `geometry` to relational.
    Code
      as_duckdb_tibble(pts, prudence = "stingy")
    Condition
      Error in `duckdb_rel_from_df()`:
      ! Can't convert column `geometry` to relational.
    Code
      duckdb_tibble(pts)
    Condition
      Error in `duckdb_rel_from_df()`:
      ! Can't convert column `geometry` to relational.
    Code
      duckdb_tibble(id = 1:3, geometry = pts$geometry)
    Condition
      Error in `duckdb_rel_from_df()`:
      ! Can't convert column `geometry` to relational.
    Code
      as_duckdb_tibble(tibble::as_tibble(pts))
    Condition
      Error in `duckdb_rel_from_df()`:
      ! Can't convert column `geometry` to relational.

