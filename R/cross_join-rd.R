#' @title Cross join
#'
#' @description  This is a method for the [dplyr::cross_join()] generic.
#' See "Fallbacks" section for differences in implementation.
#' `cross_join()` matches each row in `x` to every row in `y`.
#'
#' The DuckDB translation returns the rows in the order of [dplyr::cross_join()]
#' only if the `DUCKPLYR_OUTPUT_ORDER` environment variable is set to `TRUE`,
#' see [config] and `vignette("limits")` for details.
#' Without it, the order of the rows is not defined:
#' currently, the rows of `x` are repeated for each row of `y`, where dplyr repeats each row of `x`.
#'
#' @inheritParams dplyr::cross_join
#' @examples
#' df1 <- duckdb_tibble(x = 1:2)
#' df2 <- duckdb_tibble(y = c("a", "b", "c"))
#' cross_join(df1, df2)
#' @seealso [dplyr::cross_join()]
#' @rdname cross_join.duckplyr_df
#' @name cross_join.duckplyr_df
NULL
