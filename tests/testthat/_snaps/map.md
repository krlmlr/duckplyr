# arrange() by a list column falls back to dplyr

    Code
      out <- arrange(df, m)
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

# count() by a list column falls back to dplyr

    Code
      out <- count(df, m)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `count()`:
      ! Can't count by list column `m`.
      Cannot process duckplyr query with DuckDB, falling back to dplyr.
      i Try `summarise(.by = ...)` or `mutate(.by = ...)` instead of `group_by()` and `ungroup()`.

---

    Code
      count(read_parquet_duckdb(path, prudence = "stingy"), m)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `count()`:
      ! Can't count by list column `m`.
    Condition
      Error in `count()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `count()`:
      ! Can't count by list column `m`.

# is.na() on a list column falls back to dplyr

    Code
      out <- mutate(df, na = is.na(m))
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `mutate()`:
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

# a STRUCT column as a key falls back to dplyr

    Code
      out <- arrange(df, s)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `arrange()`:
      ! Can't sort by data frame column `s`.

---

    Code
      out <- count(df, s)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `count()`:
      ! Can't count by data frame column `s`.
      Cannot process duckplyr query with DuckDB, falling back to dplyr.
      i Try `summarise(.by = ...)` or `mutate(.by = ...)` instead of `group_by()` and `ungroup()`.

---

    Code
      out <- distinct(df, s)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `distinct()`:
      ! Can't find distinct rows by data frame column `s`.

---

    Code
      arrange(read_parquet_duckdb(path, prudence = "stingy"), s)
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error in `arrange()`:
      ! Can't sort by data frame column `s`.
    Condition
      Error in `arrange()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `arrange()`:
      ! Can't sort by data frame column `s`.

