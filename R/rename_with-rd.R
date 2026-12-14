#' @title Rename columns using a function
#'
#' @description  This is a method for the [dplyr::rename_with()] generic.
#' See "Fallbacks" section for differences in implementation.
#' `rename_with()` renames columns using a function.
#' The new names are computed in R from the column names.
#' The data is not materialized,
#' unless `.cols` uses a `where()` predicate that reads column values.
#'
#' @inheritParams dplyr::rename_with
#' @examples
#' library(duckplyr)
#' df <- duckdb_tibble(Alpha = 1:3, Beta = c("a", "b", "c"))
#' rename_with(df, tolower)
#' rename_with(df, toupper, starts_with("B"))
#' rename_with(df, ~ paste0(.x, "_new"), where(is.numeric))
#' @seealso [dplyr::rename_with()]
#' @rdname rename_with.duckplyr_df
#' @name rename_with.duckplyr_df
NULL
