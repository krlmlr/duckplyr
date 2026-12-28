# arrange() by a MAP or list column falls back to dplyr

    Code
      out <- arrange(df, m)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `arrange()`:
      ! Can't sort by list column `m`.

---

    Code
      out <- arrange(df, desc(m), id)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `arrange()`:
      ! Can't sort by list column `m`.

---

    Code
      arrange(read_parquet_duckdb(path, prudence = "stingy"), m)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `arrange()`:
      ! Can't sort by list column `m`.
    Condition
      Error in `arrange()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `arrange()`:
      ! Can't sort by list column `m`.

---

    Code
      out <- arrange(df_list, l)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `arrange()`:
      ! Can't sort by list column `l`.

# is.na() on a MAP or list column falls back to dplyr

    Code
      out <- mutate(df, na = is.na(m))
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `mutate()`:
      ! Can't translate `is.na()` for list column `m`.

---

    Code
      out <- filter(df, !is.na(m))
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `filter()`:
      ! Can't translate `is.na()` for list column `m`.

---

    Code
      mutate(read_parquet_duckdb(path, prudence = "stingy"), na = is.na(m))
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `mutate()`:
      ! Can't translate `is.na()` for list column `m`.
    Condition
      Error in `mutate()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `mutate()`:
      ! Can't translate `is.na()` for list column `m`.

---

    Code
      out <- mutate(df_list, na = is.na(l))
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `mutate()`:
      ! Can't translate `is.na()` for list column `l`.

