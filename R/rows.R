# Helpers for the DuckDB translation of the `rows_*()` verbs.
# All of them are safe to call on arbitrary input:
# they are used in fallback conditions, which are evaluated before dplyr validates the arguments.

# The value dplyr uses for `by`, without the message for the default and without validation.
rows_by_default <- function(by, y) {
  if (is.null(by) && is.data.frame(y) && length(y) > 0) {
    by <- names(y)[[1]]
  }
  by
}

# TRUE if dplyr accepts `by` for `x` and `y` and the key columns are unambiguous.
rows_by_valid <- function(by, x, y) {
  by <- rows_by_default(by, y)

  is.data.frame(y) &&
    is.character(by) &&
    length(by) > 0 &&
    !anyNA(by) &&
    all(names2(by) == "") &&
    !anyDuplicated(by) &&
    all(by %in% names(x)) &&
    all(by %in% names(y))
}

# TRUE if the columns `cols` have identical types, including all attributes, in `x` and `y`.
# Only then is dplyr's cast of `y` to the types of `x` a no-op that cannot fail.
# Looks only at `typeof()` and `attributes()`, which never materialize a lazy column,
# and is stricter than comparing `vctrs::vec_ptype()`.
rows_ptype_identical <- function(x, y, cols) {
  tryCatch(
    {
      x_types <- map(as.list(x)[cols], rows_col_type)
      y_types <- map(as.list(y)[cols], rows_col_type)
      !any(map_lgl(x_types, is.null)) && identical(x_types, y_types)
    },
    error = function(e) FALSE
  )
}

# NULL for columns that are not atomic vectors: lists and data frames have no fixed element type.
rows_col_type <- function(col) {
  if (!is.atomic(col) || is.null(col)) {
    return(NULL)
  }
  list(typeof(col), attributes(col))
}

# TRUE if `x` and `y` have the same unique column names, in any order, and identical column types.
rows_compatible <- function(x, y) {
  x_names <- names(x)
  y_names <- names(y)

  is.data.frame(y) &&
    !anyDuplicated(x_names) &&
    !anyDuplicated(y_names) &&
    setequal(x_names, y_names) &&
    rows_ptype_identical(x, y, x_names)
}

# Signals the message dplyr emits for the default of `by`.
# Called last in the translation, so that a fallback after a failed translation does not repeat it.
rows_inform_by <- function(by, y) {
  rows_check_by(by, y)
  invisible()
}

# Signals the message dplyr emits for the columns of `y` that `rows_delete()` ignores.
rows_inform_extra <- function(by, y) {
  # dplyr signals its conditions with cli formatting, which wraps long messages
  local_use_cli()

  extra <- setdiff(names(y), by)
  if (!is_empty(extra)) {
    message <- glue(
      "Ignoring extra `y` columns: ",
      commas(tick_if_needed(extra))
    )
    inform(
      message,
      class = c("dplyr_message_delete_extra_cols", "dplyr_message")
    )
  }
  invisible()
}

# The value of `conflict` or `unmatched` for the telemetry record:
# the value dplyr validates it to, or NULL for anything else, which must not be recorded.
rows_arg_scrub <- function(arg, values = c("error", "ignore")) {
  if (identical(arg, values)) {
    return(values[[1]])
  }
  if (is_string(arg)) {
    # A constant of our own, so that no class or attribute of the user's object is recorded
    loc <- match(as.character(unclass(arg)), values)
    if (!is.na(loc)) {
      return(values[[loc]])
    }
  }
  NULL
}

# TRUE if dplyr's message for the columns of `y` that `rows_delete()` ignores is not plain text:
# dplyr builds it with glue from the names of these columns.
rows_extra_has_brace <- function(by, y) {
  extra <- setdiff(names(y), rows_by_default(by, y))
  any(grepl("[{}]", extra))
}
