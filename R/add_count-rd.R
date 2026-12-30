#' @title Add a column with the number of observations in each group
#'
#' @description  This is a method for the [dplyr::add_count()] generic.
#' See "Fallbacks" section for differences in implementation.
#' `add_count()` is the equivalent of [count()] that keeps all rows and columns:
#' `df %>% add_count(a, b)` is roughly equivalent to `df %>% mutate(n = n(), .by = c(a, b))`.
#' The order of the rows is unchanged unless `sort = TRUE`.
#'
#' @inheritParams dplyr::add_count
#' @examples
#' library(duckplyr)
#' add_count(mtcars, am)
#' @seealso [dplyr::add_count()]
#' @rdname add_count.duckplyr_df
#' @name add_count.duckplyr_df
NULL
