#' Read CSV files using DuckDB
#'
#' @description
#' `read_csv_duckdb()` reads a CSV file using DuckDB's `read_csv_auto()` table function.
#'
#' @inheritParams read_file_duckdb
#' @param options Arguments to the DuckDB `read_csv_auto` table function,
#'   as a named list.
#'   Each element must be a scalar from DuckDB's point of view.
#'   Pass a DuckDB list as an R vector wrapped in `list()`,
#'   and a DuckDB struct as a data frame with one row.
#'
#'   To set column types with the `types` option,
#'   use `list(c("DOUBLE", "VARCHAR"))` to set them by position,
#'   and `data.frame(b = "VARCHAR")` to set them by name.
#'   By name, the columns can be given in any order,
#'   and columns that are not mentioned are detected automatically.
#'   Names are ignored in every other shape that DuckDB accepts,
#'   such as `list(c(b = "VARCHAR"))` or `list(b = "VARCHAR")`:
#'   the types are then matched by position, without a warning.
#'
#' @seealso [read_parquet_duckdb()], [read_json_duckdb()]
#'
#' @export
#' @examples
#' # Create simple CSV file
#' path <- tempfile("duckplyr_test_", fileext = ".csv")
#' write.csv(data.frame(a = 1:3, b = letters[4:6]), path, row.names = FALSE)
#'
#' # Reading is immediate
#' df <- read_csv_duckdb(path)
#'
#' # Names are always available
#' names(df)
#'
#' # Materialization upon access is turned off by default
#' try(print(df$a))
#'
#' # Materialize explicitly
#' collect(df)$a
#'
#' # Automatic materialization with prudence = "lavish"
#' df <- read_csv_duckdb(path, prudence = "lavish")
#' df$a
#'
#' # Specify column types positionally
#' read_csv_duckdb(
#'   path,
#'   options = list(delim = ",", types = list(c("DOUBLE", "VARCHAR")))
#' )
#'
#' # Specify column types by name, in any order, with a one-row data frame
#' read_csv_duckdb(
#'   path,
#'   options = list(types = data.frame(b = "VARCHAR", a = "DOUBLE"))
#' )
#'
#' # The types of the other columns are still detected automatically
#' read_csv_duckdb(path, options = list(types = data.frame(a = "VARCHAR")))
read_csv_duckdb <- function(
  path,
  ...,
  prudence = c("thrifty", "lavish", "stingy"),
  options = list()
) {
  check_dots_empty()

  read_file_duckdb(
    path,
    "read_csv_auto",
    prudence = prudence,
    options = options
  )
}
