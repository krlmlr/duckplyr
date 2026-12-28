#' @title Append rows
#'
#' @description  This is a method for the [dplyr::rows_append()] generic.
#' See "Fallbacks" section for differences in implementation.
#' `rows_append()` adds the rows of `y` to the end of `x`, without looking at keys.
#'
#' @inheritParams dplyr::rows_append
#' @examples
#' df1 <- duckdb_tibble(a = 1:3, b = c("x", "y", "z"))
#' df2 <- duckdb_tibble(a = 3:4, b = c("u", "v"))
#' rows_append(df1, df2)
#' @seealso [dplyr::rows_append()]
#' @rdname rows_append.duckplyr_df
#' @name rows_append.duckplyr_df
NULL
