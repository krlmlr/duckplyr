# anyNA() of an expression falls back and agrees with dplyr

    Code
      summarise(duckdb_tibble(!!!df, .prudence = "stingy"), x = anyNA(a / a))
    Condition
      Error in `summarise()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `summarise()`:
      ! `anyNA()` can only be translated for a column, not for an expression

# anyNA() of a list column falls back and agrees with dplyr

    Code
      rel_translate(expr(anyNA(l)), df)
    Condition
      Error:
      ! `anyNA()` can't be translated for column `l`, its type is not supported

# anyNA(recursive = ) is not translated

    Code
      summarise(duck, x = anyNA(a, recursive = TRUE))
    Condition
      Error in `summarise()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `summarise()`:
      ! `anyNA(recursive = )` not supported

# anyNA() of a list column is refused on a stingy frame

    Code
      summarise(duck, x = anyNA(l))
    Condition
      Error in `summarise()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
      Caused by error in `summarise()`:
      ! `anyNA()` can't be translated for column `l`, its type is not supported

