# rel_try() with reason

    Code
      rel_try(NULL, `Not affected: {.code FALSE}` = FALSE, `Affected: {.code TRUE}` = TRUE,
        { })
    Message
      Cannot process duckplyr query with DuckDB, falling back to dplyr.
      i Affected: `TRUE`
    Output
      [1] "Affected: {.code TRUE}"

# rel_try() with error

    Code
      out <- rel_try(NULL, {
        abort("Not possible")
      })
    Message
      Error processing duckplyr query with DuckDB, falling back to dplyr.
      Caused by error:
      ! Not possible
    Code
      class(out)
    Output
      [1] "rlang_error" "error"       "condition"  

