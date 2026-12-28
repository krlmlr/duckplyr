# Helpers for the DuckDB translation of the `rows_*()` verbs.
#
# `rel_try()` evaluates all fallback conditions eagerly and outside of its error handler,
# before dplyr validates the arguments.
# The verbs therefore determine the reason for a fallback with `rows_fallback_reason()` first.
# The helpers below never throw for any value of `by` or `y`.

# The name of the first condition that is not FALSE, or "" if there is none.
# The conditions are evaluated in turn and only up to that one,
# so that an argument is forced only if dplyr forces it too, and in the same order:
# an argument that fails when it is evaluated raises its error exactly where dplyr raises it.
# The conditions must be given in the order in which dplyr looks at the arguments.
rows_fallback_reason <- function(...) {
  for (i in seq_len(...length())) {
    if (!isFALSE(...elt(i))) {
      return(...names()[[i]])
    }
  }
  ""
}

# For an argument that dplyr may never evaluate (`copy` for two data frames):
# TRUE unless `cond` is FALSE, also if evaluating it fails.
rows_try_true <- function(cond) {
  tryCatch(!isFALSE(cond), error = function(e) TRUE)
}

# The value dplyr uses for `by`, without the message for the default and without validation.
rows_by_default <- function(by, y) {
  if (is.null(by) && is.data.frame(y) && length(names(y)) > 0) {
    by <- names(y)[[1]]
  }
  by
}

# TRUE if dplyr accepts `by` for `x` and `y` and the key columns are unambiguous.
rows_by_valid <- function(by, x, y) {
  force(by)
  tryCatch(
    {
      by <- rows_by_default(by, y)

      is.data.frame(y) &&
        is.character(by) &&
        length(by) > 0 &&
        !anyNA(by) &&
        all(names2(by) == "") &&
        !anyDuplicated(by) &&
        all(by %in% names(x)) &&
        all(by %in% names(y))
    },
    error = function(e) FALSE
  )
}

# TRUE if the columns `cols` have identical types, including all attributes, in `x` and `y`.
# Only then is dplyr's cast of `y` to the types of `x` a no-op that cannot fail.
# Looks only at `typeof()` and `attributes()`, which never materialize a lazy column,
# and is stricter than comparing `vctrs::vec_ptype()`.
rows_ptype_identical <- function(x, y, cols) {
  force(cols)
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
  tryCatch(
    {
      x_names <- names(x)
      y_names <- names(y)

      is.data.frame(y) &&
        !rows_names_duplicated(x, y) &&
        setequal(x_names, y_names) &&
        rows_ptype_identical(x, y, x_names)
    },
    error = function(e) FALSE
  )
}

# TRUE if a column name occurs twice in `x` or in `y`, or if that cannot be determined.
rows_names_duplicated <- function(x, y) {
  tryCatch(
    anyDuplicated(names(x)) > 0 || anyDuplicated(names(y)) > 0,
    error = function(e) TRUE
  )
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
  tryCatch(
    {
      by <- rows_by_default(by, y)
      if (!is.character(by) || !is.data.frame(y)) {
        # Not valid for dplyr, another condition falls back
        return(FALSE)
      }
      extra <- setdiff(names(y), by)
      any(grepl("[{}]", extra))
    },
    error = function(e) TRUE
  )
}
