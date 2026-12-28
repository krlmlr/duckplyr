# as_tbl() with a foreign connection fails before creating a view

    Code
      as_tbl(df)
    Condition
      Error in `as_tbl()`:
      ! Can't use a duckplyr frame that belongs to a DuckDB connection other than duckplyr's default connection.
      i Was it created with `read_sql_duckdb(con = )`?
      i Use `collect()` to materialize it, or, for a database file, attach it to the default connection with `db_exec()`.

