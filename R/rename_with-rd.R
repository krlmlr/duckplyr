#' @title Rename columns using a function
#'
#' @description  This is a method for the [dplyr::rename_with()] generic.
#' See "Fallbacks" section for differences in implementation.
#' `rename_with()` renames columns using a function.
#' The new names are computed in R from the column names alone,
#' the data is not materialized.
#'
#' @inheritParams dplyr::rename_with
#' @examples
#' library(duckplyr)
#' rename_with(mtcars, toupper)
#' rename_with(mtcars, toupper, starts_with("d"))
#' @seealso [dplyr::rename_with()]
#' @rdname rename_with.duckplyr_df
#' @name rename_with.duckplyr_df
NULL
