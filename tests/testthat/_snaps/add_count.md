# add_count() picks the name like dplyr and informs once

    Code
      out <- add_count(duck, g)
    Message
      Storing counts in `nn`, as `n` already present in input
      i Use `name = "new_name"` to pick a new name.

---

    Code
      out <- add_count(duck, g)
    Message
      Storing counts in `nnn`, as `n` already present in input
      i Use `name = "new_name"` to pick a new name.

# add_count() falls back for `wt`

    Code
      add_count(stingy, g, wt = int)
    Condition
      Error in `add_count()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * `add_count()` not implemented for `wt`
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.

# add_count() falls back for expressions, renaming and unknown columns in `...`

    Code
      add_count(stingy, g + 1L)
    Condition
      Error in `add_count()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * `add_count()` requires existing columns in `...`
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.

# add_count() falls back for a `name` that is a column in `...` or not a string

    Code
      add_count(stingy, g, name = "g")
    Condition
      Error in `add_count()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * `add_count()` can't store the counts in a column from `...`
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
    Code
      add_count(stingy, g, name = 1)
    Condition
      Error in `add_count()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * `add_count()` requires a non-empty string as `name`
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
    Code
      add_count(stingy, g, name = "")
    Condition
      Error in `add_count()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * `add_count()` requires a non-empty string as `name`
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.

---

    Code
      add_count(duck, g, name = 1)
    Condition
      Error in `add_tally()`:
      ! `name` must be a single string, not the number 1.
    Code
      add_count(duck, g, name = "")
    Condition
      Error in `quos()`:
      ! attempt to use zero-length variable name
    Code
      add_count(duck, g, name = NA_character_)
    Condition
      Error in `add_tally()`:
      ! `name` must be a single string, not a character `NA`.
    Code
      add_count(duck, g, name = c("a", "b"))
    Condition
      Error in `add_tally()`:
      ! `name` must be a single string, not a character vector.

# add_count() falls back for a `sort` that is not a flag and for `.drop`

    Code
      add_count(stingy, g, sort = NA)
    Condition
      Error in `add_count()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * `add_count()` requires `sort` to be TRUE or FALSE
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.
    Code
      add_count(stingy, g, .drop = TRUE)
    Condition
      Error in `add_count()`:
      ! This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.
      * `add_count()` does not support `.drop`
      i Use `compute(prudence = "lavish")` to materialize to temporary storage and continue with duckplyr.
      i See `vignette("prudence")` for other options.

---

    Code
      add_count(duck, g, sort = NA)
    Condition
      Error in `if (sort) ...`:
      ! missing value where TRUE/FALSE needed
    Code
      add_count(duck, g, .drop = TRUE)
    Condition
      Error:
      ! The `.drop` argument of `add_count()` was deprecated in dplyr 1.0.0 and is now defunct.

