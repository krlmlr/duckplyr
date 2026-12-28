# Hand-written sketch, not generated: see the pull request for the open design questions.

#' Drop rows containing missing values
#'
#' @description
#' This is a method for the [tidyr::drop_na()] generic.
#' It is registered when tidyr is loaded, tidyr itself is only suggested.
#' See "Fallbacks" section for differences in implementation.
#' `drop_na()` drops rows where any column specified by `...` contains a missing value.
#'
#' @param data A duckplyr frame.
#' @param ... <[`tidy-select`][tidyr::tidyr_tidy_select]> Columns to inspect for missing values.
#'   If empty, all columns are used.
#' @examplesIf rlang::is_installed("tidyr")
#' df <- duckdb_tibble(x = c(1, 2, NA), y = c("a", NA, "b"))
#' tidyr::drop_na(df)
#' tidyr::drop_na(df, x)
#' @seealso [tidyr::drop_na()]
#' @name drop_na.duckplyr_df
#' @exportS3Method tidyr::drop_na
drop_na.duckplyr_df <- function(data, ...) {
  force(data)

  dots <- enquos(...)

  # Same selection as in tidyr, it only needs the column names and types.
  if (is_empty(dots)) {
    vars <- set_names(seq_along(data), names(data))
  } else {
    vars <- tidyselect::eval_select(
      expr(c(!!!dots)),
      data,
      allow_rename = FALSE
    )
  }

  # Only the types are inspected, never the values.
  # The columns are not collected in a list: copying a lazy list column materializes it.
  supported <- map_lgl(unname(vars), function(i) {
    drop_na_supported(.subset2(data, i))
  })
  is_dbl <- map_lgl(unname(vars), function(i) is.double(.subset2(data, i)))

  # Grouped and rowwise inputs never reach this method:
  # `group_by()` and `rowwise()` strip the duckplyr_df class.

  duckplyr_error <- rel_try(
    list(name = "drop_na", x = data, args = try_list(dots = dots)),
    #' @section Fallbacks:
    #' There is no DuckDB translation in `drop_na.duckplyr_df()`
    #' - if a column to inspect is not a bare logical, integer, double or character vector, or a factor.
    #'
    #' These features fall back to [tidyr::drop_na()], see `vignette("fallback")` for details.
    "{.code drop_na()} only implemented for bare logical, integer, double and character vectors, and factors." = !all(
      supported
    ),
    {
      if (length(vars) == 0) {
        # Nothing to inspect: tidyr keeps all rows.
        return(data)
      }

      conds <- map2(names(data)[vars], is_dbl, drop_na_cond)

      rel <- duckdb_rel_from_df(data)
      rel <- oo_prep(rel)
      rel <- rel_filter(rel, conds)
      out_rel <- oo_restore(rel)

      out <- duckplyr_reconstruct(out_rel, data)
      return(out)
    }
  )

  # tidyr forward
  check_prudence(data, duckplyr_error)

  NextMethod()
}

# Only inspects the type of `col`, never its values.
drop_na_supported <- function(col) {
  if (is.object(col)) {
    # Dates and date-times can hold NaN in R, DuckDB does not see these as missing.
    return(is.factor(col))
  }

  is.logical(col) || is.integer(col) || is.double(col) || is.character(col)
}

# A condition that is TRUE if and only if `vctrs::vec_detect_complete()` is TRUE.
drop_na_cond <- function(name, is_dbl) {
  ref <- relexpr_reference(name)
  missing <- relexpr_function("is.na", list(ref))

  if (is_dbl) {
    # NaN is missing in R but not NULL in DuckDB.
    # `x IS NULL OR isnan(x)` is never NULL: for a NULL `x` it is `TRUE OR NULL`.
    missing <- relexpr_function(
      "|",
      list(missing, relexpr_function("isnan", list(ref)))
    )
  }

  relexpr_function("!", list(missing))
}
