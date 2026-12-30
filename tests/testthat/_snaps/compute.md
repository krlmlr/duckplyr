# compute()

    Code
      duckdb_rel_from_df(out)
    Message
      DuckDB Relation: 
      ---------------------
      --- Relation Tree ---
      ---------------------
      Scan Table [duckplyr_4hYuvhNS26]
      
      ---------------------
      -- Result Columns  --
      ---------------------
      - x (DOUBLE)
      

# compute() with a foreign connection fails before creating a table

    Code
      compute(df, name = "foreign_named")
    Condition
      Error in `compute()`:
      ! Can't use a duckplyr frame that belongs to a DuckDB connection other than duckplyr's default connection.
      i Was it created with `read_sql_duckdb(con = )`?
      i Use `collect()` to materialize it, or, for a database file, attach it to the default connection with `db_exec()`.

