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
      

# duckdb_rel_from_df() says why a datetime is refused

    Code
      as_duckdb_tibble(data.frame(a = structure(1738971445, class = c("POSIXct",
        "POSIXt"))))
    Condition
      Error in `as_duckdb_tibble()`:
      ! Can't convert column `a` to relational.
      x Datetimes must be in the time zone "UTC". This column has no `tzone` attribute, it is in the local time zone.
      i Use `attr(x, "tzone") <- "UTC"` or `lubridate::with_tz(x, "UTC")` to change the time zone of a datetime.
      i This keeps the points in time, but changes how they are printed, and what functions such as `format()` or `lubridate::hour()` return.
    Code
      as_duckdb_tibble(data.frame(a = structure(1738971445, class = c("POSIXct",
        "POSIXt"), tzone = "")))
    Condition
      Error in `as_duckdb_tibble()`:
      ! Can't convert column `a` to relational.
      x Datetimes must be in the time zone "UTC". The `tzone` attribute of this column is not exactly "UTC".
      i Use `attr(x, "tzone") <- "UTC"` or `lubridate::with_tz(x, "UTC")` to change the time zone of a datetime.
      i This keeps the points in time, but changes how they are printed, and what functions such as `format()` or `lubridate::hour()` return.
    Code
      duckdb_tibble(a = 1, b = as.POSIXct("2025-02-07 23:37:25", tz = "Europe/Zurich"))
    Condition
      Error in `duckdb_tibble()`:
      ! Can't convert column `b` to relational.
      x Datetimes must be in the time zone "UTC". The `tzone` attribute of this column is not exactly "UTC".
      i Use `attr(x, "tzone") <- "UTC"` or `lubridate::with_tz(x, "UTC")` to change the time zone of a datetime.
      i This keeps the points in time, but changes how they are printed, and what functions such as `format()` or `lubridate::hour()` return.

---

    Code
      duckdb_tibble(a = as.POSIXct("2025-02-07 23:37:25", tz = "GMT"))
    Condition
      Error in `duckdb_tibble()`:
      ! Can't convert column `a` to relational.
      x Datetimes must be in the time zone "UTC". The `tzone` attribute of this column is not exactly "UTC".
      i Use `attr(x, "tzone") <- "UTC"` or `lubridate::with_tz(x, "UTC")` to change the time zone of a datetime.
      i This keeps the points in time, but changes how they are printed, and what functions such as `format()` or `lubridate::hour()` return.

# datetimes in UTC give the dplyr result in another local time zone

    Code
      duck %>% mutate(time = strftime(a, "%H:%M"))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! `strftime()` only supported for date columns, or if the local time zone is UTC

# datetimes read from Parquet give the dplyr result in another local time zone

    Code
      duck %>% mutate(time = strftime(a, "%H:%M"))
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! `strftime()` only supported for date columns, or if the local time zone is UTC

