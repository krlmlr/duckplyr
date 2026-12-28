#' @title Delete rows
#'
#' @description  This is a method for the [dplyr::rows_delete()] generic.
#' See "Fallbacks" section for differences in implementation.
#' `rows_delete()` removes the rows of `x` whose key occurs in `y`.
#'
#' The row order of the result is the same as in dplyr only if `DUCKPLYR_OUTPUT_ORDER` is set to `TRUE`,
#' as for all other verbs, see [config] and the section on output order stability in `vignette("limits")`.
#'
#' @inheritParams dplyr::rows_delete
#' @examples
#' df1 <- duckdb_tibble(a = 1:3, b = c("x", "y", "z"))
#' df2 <- duckdb_tibble(a = 3:4)
#' rows_delete(df1, df2, by = "a", unmatched = "ignore")
#' @seealso [dplyr::rows_delete()]
#' @rdname rows_delete.duckplyr_df
#' @name rows_delete.duckplyr_df
NULL
