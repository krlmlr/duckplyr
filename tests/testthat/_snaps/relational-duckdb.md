# duckdb_rel_from_df()

    Code
      data.frame(a = vctrs::new_vctr(1:3)) %>% duckdb_rel_from_df()
    Condition
      Error in `duckdb_rel_from_df()`:
      ! Can't convert column `a` to relational.

# duckdb_rel_from_df() error call

    Code
      as_duckdb_tibble(data.frame(a = ordered(letters)))
    Condition
      Error in `duckdb_rel_from_df()`:
      ! Can't convert column `a` to relational.

# rel_aggregate()

    Code
      grouped %>% rel_to_df(prudence = "lavish") %>% arrange(species)
    Output
      # A duckplyr data frame: 2 variables
        species   mean_bill_length_mm
        <chr>                   <dbl>
      1 Adelie                   38.8
      2 Chinstrap                48.8
      3 Gentoo                   47.5
    Code
      ungrouped %>% rel_to_df(prudence = "lavish")
    Output
      # A duckplyr data frame: 1 variable
        mean_bill_length_mm
                      <dbl>
      1                43.9

# duckdb_rel_from_df() uses materialized results

    Code
      duckdb_rel_from_df(df)
    Message
      DuckDB Relation: 
      ---------------------
      --- Relation Tree ---
      ---------------------
      Projection [a as a]
        Order [___row_number ASC]
          Filter [(a = 1.0)]
            Projection [a as a, row_number() OVER () as ___row_number]
              r_dataframe_scan(0xdeadbeef)
      
      ---------------------
      -- Result Columns  --
      ---------------------
      - a (DOUBLE)
      

---

    Code
      nrow(df)
    Output
      [1] 1

---

    Code
      duckdb_rel_from_df(df)
    Message
      DuckDB Relation: 
      ---------------------
      --- Relation Tree ---
      ---------------------
      r_dataframe_scan(0xdeadbeef)
      
      ---------------------
      -- Result Columns  --
      ---------------------
      - a (DOUBLE)
      

# relexpr_operator()

    Code
      relexpr_operator("LIKE", list(relexpr_reference("a"), relexpr_constant(1)))
    Condition
      Error in `relexpr_operator()`:
      ! `op` must be "IN" or "NOT IN", not "LIKE".
    Code
      relexpr_operator("IN", list(relexpr_reference("a")))
    Condition
      Error in `relexpr_operator()`:
      ! `exprs` must contain the left-hand side and at least one value, not 1 expression.

# relexpr_operator() and recording

    Code
      code
    Output
      duckdb$expr_operator("IN", list(duckdb$expr_reference("a"), duckdb$expr_constant(1), 
          duckdb$expr_constant(3)))
    Code
      to_duckdb_expr_meta(relexpr_set_alias(expr, "b"))
    Output
      {
          tmp_expr <- duckdb$expr_operator("IN", list(duckdb$expr_reference("a"), 
              duckdb$expr_constant(1), duckdb$expr_constant(3)))
          duckdb$expr_set_alias(tmp_expr, "b")
          tmp_expr
      }

