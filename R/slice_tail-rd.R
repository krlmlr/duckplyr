#' @title Subset rows using their positions
#'
#' @description  This is a method for the [dplyr::slice_tail()] generic.
#' `slice_tail()` selects the last rows.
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
