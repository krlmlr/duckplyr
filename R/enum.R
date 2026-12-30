# Columns of type ENUM in DuckDB are factors in R.
# They come from a table or a query read with `read_tbl_duckdb()` or `read_sql_duckdb()`,
# and from R data frames with factor columns, which duckdb converts to ENUM.
# ENUM and factor differ in comparisons other than equality, in `min()` and `max()`,
# in casts, and in how two different sets of levels combine.
# The guards in this file make everything fall back to dplyr
# that is not known to give the same result in DuckDB.
# The class is an attribute of the lazy column and is read without materializing the data.

# The name of the column an expression refers to: `f`, `(f)` or `.data$f`
ref_name <- function(expr) {
  while (is_call(expr, "(", n = 1)) {
    expr <- expr[[2]]
  }
  if (
    is_call(expr, "$", n = 2) &&
      identical(expr[[2]], quote(.data)) &&
      is_symbol(expr[[3]])
  ) {
    expr <- expr[[3]]
  }
  if (is_symbol(expr)) as.character(expr)
}

# Only the columns that the expression names are looked at,
# the cost does not depend on the width of the data.
is_factor_ref <- function(expr, data) {
  name <- ref_name(expr)
  !is.null(name) && name %in% names(data) && is.factor(.subset2(data, name))
}

# A string or a missing value, as written in the code
is_chr_literal <- function(expr) {
  if (is.object(expr) || length(expr) != 1) {
    return(FALSE)
  }
  is.character(expr) || (is.logical(expr) && is.na(expr))
}

# A constant character vector that does not depend on the data.
# Nothing is evaluated here that the translation evaluates again:
# only literals, `c()` of literals, and variables from the environment are accepted.
is_chr_const <- function(expr, data, env, scalar) {
  while (is_call(expr, "(", n = 1)) {
    expr <- expr[[2]]
  }
  if (is_chr_literal(expr)) {
    return(TRUE)
  }
  if (!scalar && is_call(expr, "c") && is.null(names(expr))) {
    return(every(as.list(expr[-1]), is_chr_literal))
  }
  if (!is_symbol(expr) || as.character(expr) %in% names(data)) {
    return(FALSE)
  }
  val <- env_get(env, as.character(expr), default = NULL, inherit = TRUE)
  is.character(val) && !is.object(val) && (!scalar || length(val) == 1)
}

# Called before translating an expression.
# A factor column is fine as the whole expression, in `is.na()`,
# and compared for (in)equality with a constant string or with `%in%` a constant character vector.
check_translate_factor <- function(expr, data, env, call = caller_env()) {
  walk_expr <- function(expr, env) {
    # Quosures can be nested, e.g., from `count(wt = )`
    if (is_quosure(expr)) {
      return(walk_expr(quo_get_expr(expr), quo_get_env(expr)))
    }
    if (is_factor_ref(expr, data)) {
      cli::cli_abort(
        c(
          "Can't translate this use of column {.var {ref_name(expr)}} of class {.cls factor}.",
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
        walk_expr(arg, env)
      }
    }
  }

  if (!is_factor_ref(expr, data)) {
    walk_expr(expr, env)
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
    x_i <- .subset2(x, x_by[[i]])
    y_i <- .subset2(y, y_by[[i]])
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
# Called before the relations are created,
# so that it also covers the variants that are composed of joins.
check_set_factor <- function(x, y, call = caller_env()) {
  for (name in names(x)) {
    x_i <- .subset2(x, name)
    y_i <- .subset2(y, name)
    x_fct <- is.factor(x_i)
    y_fct <- is.factor(y_i)
    if (!x_fct && !y_fct) {
      next
    }
    if (x_fct && y_fct && identical(levels(x_i), levels(y_i))) {
      next
    }
    cli::cli_abort(
      "Can't combine column {.var {name}} of class {.cls factor} with a column that does not have the same levels.",
      call = call
    )
  }
  invisible()
}

# duckdb turns a missing level into the level `"NA"` when creating a relation from a data frame
check_df_factor_levels <- function(df, call = caller_env()) {
  for (i in seq_along(df)) {
    if (is.factor(.subset2(df, i)) && anyNA(levels(.subset2(df, i)))) {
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
