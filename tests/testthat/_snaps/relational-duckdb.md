# duckdb_rel_from_df()

    Code
      data.frame(a = vctrs::new_vctr(1:3)) %>% duckdb_rel_from_df()
    Condition
      Error:
      ! Can't convert this column to relational:
      x `a` <vctrs_vctr>, of an unsupported class

# duckdb_rel_from_df() error call

    Code
      as_duckdb_tibble(data.frame(a = ordered(letters)))
    Condition
      Error in `as_duckdb_tibble()`:
      ! Can't convert this column to relational:
      x `a` <ordered/factor>, an ordered factor
      i `factor(x, ordered = FALSE)` keeps the levels and their order.

# duckdb_rel_from_df() names all refused columns and why

    Code
      as_duckdb_tibble(df)
    Condition
      Error in `as_duckdb_tibble()`:
      ! Can't convert these columns to relational:
      x `b` <ordered/factor>, an ordered factor
      x `c`, a named vector
      x `d{e}` <vctrs_vctr>, of an unsupported class
      x `f` <POSIXct/POSIXt>, not in the time zone "UTC"
      x `g` <POSIXlt/POSIXt>, of an unsupported class
      ... and 1 more
      i `factor(x, ordered = FALSE)` keeps the levels and their order.

# duckdb_rel_from_df() abbreviates a long list of refused columns

    Code
      as_duckdb_tibble(df)
    Condition
      Error in `as_duckdb_tibble()`:
      ! Can't convert these columns to relational:
      x `a` <ordered/factor>, an ordered factor
      x `b` <ordered/factor>, an ordered factor
      x `c` <ordered/factor>, an ordered factor
      x `d` <ordered/factor>, an ordered factor
      x `e` <ordered/factor>, an ordered factor
      ... and 2 more
      i `factor(x, ordered = FALSE)` keeps the levels and their order.

# duckdb_rel_from_df() passes on errors that are not about a column

    Code
      as_duckdb_tibble(data.frame())
    Condition
      Error in `duckdb_rel_from_df()`:
      ! rel_from_df: Can't convert empty data frame to relational.

# duckdb_rel_from_df() gives a reason that fits the class

    Code
      tzone <- get_default_duckdb_connection()@convert_opts$timezone_out
      map_chr(cols, rel_from_df_refusal, tzone = tzone)
    Output
                             ordered                          named 
                 "an ordered factor"               "a named vector" 
                          named_date                     named_list 
                    "a named vector"               "a named vector" 
                             posixlt                           rcrd 
           "of an unsupported class"      "of an unsupported class" 
                              matrix                        posixct 
              "a matrix or an array" "not in the time zone \"UTC\"" 
                             classed 
           "of an unsupported class" 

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
      

