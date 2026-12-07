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

