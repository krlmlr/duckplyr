#' @title Subset rows using their positions
#'
#' @description  This is a method for the [dplyr::slice_tail()] generic.
#' `slice_tail()` selects the last rows.
#'
#' @details
#' The last rows are taken from the order in which DuckDB delivers the input.
#' This is the order of dplyr for a data frame or a file,
#' and after verbs that keep the row order, such as [filter()], [mutate()], [select()], or [arrange()] without ties.
#' Other verbs, such as joins, [summarise()] or [arrange()] with ties,
#' only keep the row order of dplyr if the `DUCKPLYR_OUTPUT_ORDER` environment variable is set to `TRUE`.
#' After these verbs, the result of `slice_tail()` may differ from dplyr and between runs if the variable is unset.
#' See [config] and `vignette("limits")` for details.
#'
#' @inheritParams dplyr::slice_tail
#' @examples
#' library(duckplyr)
#' df <- data.frame(x = 1:3)
#' df <- slice_tail(df, n = 2)
#' df
#' @seealso [dplyr::slice_tail()]
#' @rdname slice_tail.duckplyr_df
#' @name slice_tail.duckplyr_df
NULL
