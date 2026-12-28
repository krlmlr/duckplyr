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
#' does not affect it, with the exception described below.
#'
#' The result is first held by DuckDB, outside of R's memory.
#' This memory is not reported by `gc()` and is released once all columns are converted.
#' The values of a column, whatever its type, are converted to R, for the whole column,
#' the first time one of them is accessed.
#' The conversion is fast for numeric, logical, date, date-time and factor columns,
#' and takes noticeable time for large character and list columns.
#' Therefore, the first operation on the collected data can be much slower than later ones.
#' Printing the tibble, `str()` and `head()` convert all columns,
#' whereas `nrow()`, `names()` and extracting a column without looking at its values convert none.
#'
#' To convert all columns right away, access one value of each column, for example with
#' `for (col in df) col[1]`.
#'
#' Currently, for the result of `compute()`,
#' also after verbs that only select, rename or reorder columns,
#' such as `select()`, `rename()` or `relocate()`,
#' `collect()` does not read the columns.
#' Changing or dropping the table before a column is first accessed
#' changes the collected data or causes an error.
#' Access one value of each column, as shown above, before changing the table.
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
