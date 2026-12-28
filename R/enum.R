# Columns of type ENUM in DuckDB are factors in R.
# They come from a table or a query read with `read_tbl_duckdb()` or `read_sql_duckdb()`,
# and from R data frames with factor columns, which duckdb converts to ENUM.
# ENUM and factor differ in comparisons other than equality, in `min()` and `max()`,
# in casts, and in how two different sets of levels combine.
# The guards in this file make everything fall back to dplyr
# that is not known to give the same result in DuckDB.
# The class is an attribute of the lazy column and is read without materializing the data.

is_factor_ref <- function(expr, data) {
  if (!is_symbol(expr)) {
    return(FALSE)
  }
  name <- as.character(expr)
  name %in% names(data) && is.factor(data[[name]])
}

# A constant character vector that does not depend on the data
is_chr_const <- function(expr, data, env, scalar) {
  if (is_string(expr)) {
    return(TRUE)
  }
  val <- tryCatch(
    eval_tidy(expr, data = new_failing_mask(names(data)), env = env),
    error = function(e) NULL
  )
  is.character(val) && !is.object(val) && (!scalar || length(val) == 1)
}

# Called before translating an expression.
# A factor column is fine as the whole expression, in `is.na()`,
# and compared for (in)equality with a constant string or with `%in%` a constant character vector.
check_translate_factor <- function(expr, data, env, call = caller_env()) {
  if (!some(data, is.factor)) {
    return(invisible())
  }

  walk_expr <- function(expr) {
    if (is_factor_ref(expr, data)) {
      cli::cli_abort(
        c(
          "Can't translate this use of column {.var {as.character(expr)}} of class {.cls factor}.",
          i = "Factor columns can be compared with a string using {.code ==}, {.code !=} or {.code %in%}, tested with {.fun is.na}, sorted and grouped by."
        ),
        call = call
      )
    }
    if (!is_call(expr)) {
      return()
    }

    args <- as.list(expr[-1])
    name <- call_name(expr)

    if (!is.null(name) && is.null(names(args))) {
      if (name %in% c("==", "!=") && length(args) == 2) {
        if (
          is_factor_ref(args[[1]], data) &&
            is_chr_const(args[[2]], data, env, scalar = TRUE)
        ) {
          return()
        }
        if (
          is_factor_ref(args[[2]], data) &&
            is_chr_const(args[[1]], data, env, scalar = TRUE)
        ) {
          return()
        }
      }
      if (name == "%in%" && length(args) == 2) {
        if (
          is_factor_ref(args[[1]], data) &&
            is_chr_const(args[[2]], data, env, scalar = FALSE)
        ) {
          return()
        }
      }
      if (name == "is.na" && length(args) == 1) {
        if (is_factor_ref(args[[1]], data)) {
          return()
        }
      }
    }

    for (arg in args) {
      if (!is_missing(arg)) {
        walk_expr(arg)
      }
    }
  }

  if (!is_factor_ref(expr, data)) {
    walk_expr(expr)
  }

  invisible()
}

# A factor constant becomes a string in DuckDB
check_translate_factor_constant <- function(x, call = caller_env()) {
  if (is.factor(x)) {
    cli::cli_abort(
      "Can't translate a constant of class {.cls factor}.",
      call = call
    )
  }
  invisible()
}

# Join keys: DuckDB compares the labels, the result takes the type of one side.
# dplyr combines the levels of both sides or converts to character.
# Only factors with the same levels on both sides give the same result.
check_join_factor <- function(x, y, x_by, y_by, call = caller_env()) {
  for (i in seq_along(x_by)) {
    x_i <- x[[x_by[[i]]]]
    y_i <- y[[y_by[[i]]]]
    x_fct <- is.factor(x_i)
    y_fct <- is.factor(y_i)
    if (!x_fct && !y_fct) {
      next
    }
    if (x_fct && y_fct && identical(levels(x_i), levels(y_i))) {
      next
    }
    name <- if (x_fct) x_by[[i]] else y_by[[i]]
    cli::cli_abort(
      "Can't join on column {.var {name}} of class {.cls factor} with a column that does not have the same levels.",
      call = call
    )
  }
  invisible()
}

# Set operations: the same levels in the same order on both sides are fine,
# everything else gives a different type or different levels than dplyr.
check_rel_set_factor <- function(rel_a, rel_b, call = caller_env()) {
  a <- duckdb$rel_to_altrep(rel_a)
  b <- duckdb$rel_to_altrep(rel_b)

  for (i in seq_len(min(length(a), length(b)))) {
    a_fct <- is.factor(a[[i]])
    b_fct <- is.factor(b[[i]])
    if (!a_fct && !b_fct) {
      next
    }
    if (a_fct && b_fct && identical(levels(a[[i]]), levels(b[[i]]))) {
      next
    }
    cli::cli_abort(
      "Can't combine column {.var {names(a)[[i]]}} of class {.cls factor} with a column that does not have the same levels.",
      call = call
    )
  }
  invisible()
}

# duckdb turns a missing level into the level `"NA"` when creating a relation from a data frame
check_df_factor_levels <- function(df, call = caller_env()) {
  for (i in seq_along(df)) {
    if (is.factor(df[[i]]) && anyNA(levels(df[[i]]))) {
      cli::cli_abort(
        c(
          "Can't convert column {.var {names(df)[[i]]}} to relational.",
          i = "Factors with a missing value among the levels are not supported."
        ),
        call = call
      )
    }
  }
  invisible()
}
