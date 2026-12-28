#' @title Insert rows
#'
#' @description  This is a method for the [dplyr::rows_insert()] generic.
#' See "Fallbacks" section for differences in implementation.
#' `rows_insert()` adds the rows of `y` whose key does not occur in `x` to the end of `x`.
#'
#' The row order of the result is the same as in dplyr only if `DUCKPLYR_OUTPUT_ORDER` is set to `TRUE`,
#' as for all other verbs, see [config] and the section on output order stability in `vignette("limits")`.
#'
#' @inheritParams dplyr::rows_insert
#' @examples
#' df1 <- duckdb_tibble(a = 1:3, b = c("x", "y", "z"))
#' df2 <- duckdb_tibble(a = 3:4, b = c("u", "v"))
#' rows_insert(df1, df2, by = "a", conflict = "ignore")
#' @seealso [dplyr::rows_insert()]
#' @rdname rows_insert.duckplyr_df
#' @name rows_insert.duckplyr_df
NULL
