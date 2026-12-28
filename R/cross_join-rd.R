#' @title Cross join
#'
#' @description  This is a method for the [dplyr::cross_join()] generic.
#' See "Fallbacks" section for differences in implementation.
#' `cross_join()` matches each row in `x` to every row in `y`.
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
