#' Read files using DuckDB
#'
#' @description
#' `read_file_duckdb()` uses arbitrary readers to read data.
#' See <https://duckdb.org/docs/data/overview> for a documentation of the available functions and their options.
#' To read multiple files with the same schema,
#' pass a wildcard or a character vector to the `path` argument.
#'
#' Some readers are provided by DuckDB extensions,
#' for example `read_xlsx` for Excel files by the excel extension.
#' With DuckDB's default settings,
#' `read_xlsx` installs and loads its extension by itself on first use.
#' Installing an extension downloads it, which needs internet access.
#' Without a `~/.duckdb` directory,
#' extensions are kept in a temporary directory
#' and downloaded again in each session,
#' see [duckdb::duckdb_storage] for details.
#' `read_xlsx` accepts a single path or a wildcard,
#' but not a character vector of paths.
#'
#' @inheritParams rlang::args_dots_empty
#'
#' @param path Path to files, glob patterns `*` and `?` are supported.
#' @param table_function The name of a table-valued DuckDB function
#'   such as `"read_parquet"`, `"read_csv"`, `"read_csv_auto"` or `"read_json"`.
#' @param prudence Memory protection,
#'   controls if DuckDB may convert intermediate results in DuckDB-managed memory to data frames in R memory.
#'
#'   - `"thrifty"`: up to a maximum size of 1 million cells,
#'   - `"lavish"`: regardless of size,
#'   - `"stingy"`: never.
#'
#' The default is `"thrifty"` for the ingestion functions,
#' and may be different for other functions.
#' See `vignette("prudence")` for more information.
#'
#' @param options Arguments to the DuckDB function indicated by `table_function`.
#'
#' @inheritSection duckdb_tibble Fine-tuning prudence
#'
#' @return A duckplyr frame, see [as_duckdb_tibble()] for details.
#'
#' @seealso [read_csv_duckdb()], [read_parquet_duckdb()], [read_json_duckdb()]
#'
#' @rdname read_file_duckdb
#' @export
#' @examplesIf identical(Sys.getenv("IN_PKGDOWN"), "true")
#'
#' # Create a simple Excel file.
#' # Writing needs the excel extension to be loaded explicitly,
#' # installing it needs internet access.
#' db_exec("INSTALL excel")
#' db_exec("LOAD excel")
#'
#' path <- tempfile("duckplyr_test_", fileext = ".xlsx")
#' sql <- paste0(
#'   "COPY (SELECT 1 AS a, 'x' AS b UNION ALL SELECT 2, 'y') ",
#'   "TO '", gsub("'", "''", path), "' WITH (FORMAT xlsx, HEADER true)"
#' )
#' db_exec(sql)
#'
#' # Options are passed on to the read_xlsx() table function
#' read_file_duckdb(path, "read_xlsx", options = list(sheet = "Sheet1"))
read_file_duckdb <- function(
  path,
  table_function,
  ...,
  prudence = c("thrifty", "lavish", "stingy"),
  options = list()
) {
  check_dots_empty()

  if (!rlang::is_character(path)) {
    cli::cli_abort("{.arg path} must be a character vector.")
  }

  remote <- any(grepl("^[a-zA-Z]+://", path))

  if (length(path) != 1) {
    path <- list(path)
  }

  duckfun(
    table_function,
    c(list(path), options),
    prudence = prudence,
    remote = remote
  )
}

duckfun <- function(table_function, args, ..., prudence, remote = FALSE) {
  if (!is.list(args)) {
    cli::cli_abort("{.arg args} must be a list.")
  }
  if (length(args) == 0) {
    cli::cli_abort("{.arg args} must not be empty.")
  }

  # FIXME: For some reason, it's important to create an alias here
  con <- get_default_duckdb_connection()

  # FIXME: Provide better duckdb API
  path <- args[[1]]
  options <- args[-1]

  rel <- duckdb$rel_from_table_function(
    con,
    table_function,
    list(path),
    options
  )

  meta_rel_register_file(rel, table_function, path, options)

  rel_to_df(rel, prudence = prudence, remote = remote)
}
