#' @title Force conversion to a data frame
#'
#' @description  This is a method for the [dplyr::collect()] generic.
#' `collect()` converts the input to a tibble, materializing any lazy operations.
#'
#' @details
#' `collect()` runs the DuckDB query for a duckplyr frame of any prudence
#' and returns a plain tibble that holds the complete result.
#' The result is fixed at this point:
#' changing the input data later, for example deleting a Parquet or CSV file that was read,
#' does not affect it.
#' The exception is a duckplyr frame that reads a DuckDB table without further computation,
#' such as the result of `compute()`:
#' here, `collect()` only counts the rows,
#' and each column is read from the table when it is first accessed.
#'
#' The result is first held by DuckDB, outside of R's memory.
#' All columns of the tibble, whatever their type, are ALTREP vectors that are backed by this result.
#' A column is converted to an ordinary R vector, as a whole, the first time one of its values is accessed.
#' The conversion is fast for numeric, logical, date, date-time and factor columns,
#' and takes noticeable time for large character and list columns.
#' Therefore, the first operation on the collected data can be much slower than later ones.
#' Printing the tibble, `str()` and `head()` convert all columns,
#' whereas `nrow()`, `names()` and extracting a column without looking at its values convert none.
#'
#' To convert all columns right away, access one value of each column, for example with
#' `for (col in df) col[1]`.
#'
#' @inheritParams dplyr::collect
#' @examples
#' library(duckplyr)
#' df <- duckdb_tibble(x = c(1, 2), .lazy = TRUE)
#' df
#' try(print(df$x))
#' df <- collect(df)
#' df
#' @seealso [dplyr::collect()]
#' @rdname collect.duckplyr_df
#' @name collect.duckplyr_df
NULL
