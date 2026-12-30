# Translation of dplyr::case_when(), called from rel_translate_lang().
#
# dplyr computes the result type as the vctrs common type of all right-hand sides
# and `.default`, and fails for incompatible types.
# DuckDB casts implicitly instead.
# The translation is therefore only attempted
# when the type of every right-hand side is known and the common type is the same in both systems,
# and when every condition is known to be logical.

rel_translate_case_when <- function(expr, do_translate, data, env, call) {
  args <- as.list(expr[-1])
  arg_names <- names2(args)

  bad <- !(arg_names %in% c("", ".default"))
  if (any(bad)) {
    cli::cli_abort(
      "{.code case_when({arg_names[which(bad)[[1]]]} = )} not supported",
      call = call
    )
  }

  cases <- args[arg_names == ""]
  if (length(cases) == 0) {
    cli::cli_abort(
      "{.code case_when()} needs at least one case to be translated",
      call = call
    )
  }

  # A formula object that was injected carries its own environment,
  # dplyr evaluates its sides there and not in the data.
  two_sided <- map_lgl(cases, function(case) {
    is_call(case, "~", n = 2) && is.null(attributes(case))
  })
  if (!all(two_sided) || !identical(get0("~", env), base::`~`)) {
    cli::cli_abort(
      "{.code case_when()} can only be translated if all cases are two-sided formulas",
      call = call
    )
  }

  conditions <- map(cases, function(case) case[[2]])
  values <- map(cases, function(case) case[[3]])
  default <- args[[".default"]]
  if (!is.null(default)) {
    values <- c(values, list(default))
  }

  # Translating first makes sure that all functions are known and map to the expected package,
  # the type inference below relies on that.
  rel_conditions <- map(conditions, do_translate)
  rel_values <- map(values, do_translate)

  # No sub-expression may be one whose translation is known to differ from dplyr.
  cache <- new_environment()
  for (checked in c(conditions, values)) {
    unsafe <- find_unsafe_call(checked, data, env, cache)
    if (!is.null(unsafe)) {
      cli::cli_abort(
        "{.code case_when()} can't be translated with {.code {expr_deparse(unsafe$expr)}}: {unsafe$reason}",
        call = call
      )
    }
  }

  condition_types <- map(
    conditions,
    infer_type_of_expr,
    data,
    env,
    cache = cache
  )
  bad <- !map_lgl(condition_types, function(type) {
    identical(type, "logical") || identical(type, "NA")
  })
  if (any(bad)) {
    cli::cli_abort(
      "{.code case_when()} can only be translated if all conditions are known to be logical, check {.code {expr_deparse(conditions[[which(bad)[[1]]]])}}",
      call = call
    )
  }

  value_types <- map(values, infer_type_of_expr, data, env, cache = cache)
  type <- common_type_of_exprs(value_types)
  if (is.null(type)) {
    shown <- map_chr(value_types, function(type) type %||% "unknown")
    cli::cli_abort(
      "{.code case_when()} can only be translated if all values are known to have the same type, got {shown}",
      call = call
    )
  }

  # dplyr deprecated scalar conditions with longer values in 1.2.0,
  # and fails for a longer default.
  if (
    all(map_lgl(conditions, is_scalar_expr, data)) &&
      !all(map_lgl(values, is_scalar_expr, data))
  ) {
    cli::cli_abort(
      "{.code case_when()} can only be translated if at least one condition depends on the data",
      call = call
    )
  }

  if (type == "NA") {
    return(relexpr_function("___null", list()))
  }

  # An untyped `NA` is emitted as an untyped `NULL`,
  # so that it never takes part in DuckDB's choice of the result type.
  is_na <- map_lgl(value_types, identical, "NA")

  if (is.null(default) || is_na[[length(values)]]) {
    # No (typed) default: rows that match nothing are `NULL`.
    # Trailing cases that give `NA` are the same as no match.
    last <- max(which(!is_na))
    out <- relexpr_function(
      "___case_when_last",
      list(rel_conditions[[last]], rel_values[[last]])
    )
  } else {
    last <- length(values)
    out <- rel_values[[last]]
  }

  for (i in rev(seq_len(last - 1L))) {
    if (is_na[[i]]) {
      out <- relexpr_function("___case_when_na", list(rel_conditions[[i]], out))
    } else {
      out <- relexpr_function(
        "___case_when",
        list(rel_conditions[[i]], rel_values[[i]], out)
      )
    }
  }

  # DuckDB limits the depth of an expression, and gets very slow before it reaches the limit.
  if (relexpr_depth(out) > 100) {
    cli::cli_abort(
      "Can't translate {.code case_when()} if the result is nested more than 100 levels deep.",
      call = call
    )
  }

  out
}

relexpr_depth <- function(x) {
  if (!is.list(x)) {
    return(0L)
  }
  depth <- max(0L, map_int(unclass(x), relexpr_depth))
  if (inherits(x, "relational_relexpr")) {
    depth <- depth + 1L
  }
  depth
}

# The name of the function of a call that was translated successfully,
# or `NULL` if the call is passed through to DuckDB.
translated_call_name <- function(expr) {
  fun <- expr[[1]]
  if (is_call(fun, "::", n = 2)) {
    if (identical(fun[[2]], quote(dd))) {
      return(NULL)
    }
    fun <- fun[[3]]
  }
  if (!is_symbol(fun)) {
    return(NULL)
  }
  as.character(fun)
}

# Is the result of evaluating `expr` in dplyr known to be of size 1 in a group of any size?
# Only valid for expressions that were translated successfully.
is_scalar_expr <- function(expr, data) {
  if (is_symbol(expr)) {
    return(!(as.character(expr) %in% names(data)))
  }
  if (!is_call(expr)) {
    return(TRUE)
  }
  name <- translated_call_name(expr) %||% ""
  if (name == "$") {
    return(!identical(expr[[2]], quote(.data)))
  }
  if (name %in% c("row_number", "lag", "lead")) {
    return(FALSE)
  }
  aggregates <- c(
    c("n", "sum", "min", "max", "any", "all", "mean", "sd", "median"),
    c("n_distinct", "first", "last", "nth")
  )
  if (name %in% aggregates) {
    return(TRUE)
  }
  all(map_lgl(as.list(expr[-1]), is_scalar_expr, data))
}

# Returns the type of the result of evaluating `expr` in dplyr, as one of
# "NA" (an untyped missing value), "logical", "integer", "numeric", "character", "Date",
# or `NULL` if the type is not known for sure.
# Only valid for expressions that were translated successfully and passed find_unsafe_call().
#
# With `loose = TRUE`, the type that DuckDB computes with is returned where it is known,
# even if R differs for an empty or entirely missing input, and "factor" for a factor.
# This is only good for deciding if operands are compatible.
#
# `cache` is an environment that remembers the types of calls and of variables in `env`,
# so that the walk in find_unsafe_call() does not infer them again at every level.
infer_type_of_expr <- function(
  expr,
  data,
  env,
  loose = FALSE,
  cache = new_environment()
) {
  cached <- function(key, value) {
    if (is.null(cache[[key]])) {
      # Wrapped, because the type can be `NULL`
      cache[[key]] <- list(value)
    }
    cache[[key]][[1]]
  }

  switch(
    typeof(expr),
    logical = ,
    integer = ,
    double = ,
    character = infer_type_of_value(expr, scalar = TRUE),
    symbol = {
      name <- as.character(expr)
      if (name %in% names(data)) {
        infer_type_of_value(data[[name]], scalar = FALSE, loose = loose)
      } else {
        cached(
          paste0("symbol ", name),
          infer_type_of_value(eval_tidy(expr, env = env), scalar = TRUE)
        )
      }
    },
    language = cached(
      paste("call", loose, hash(expr)),
      infer_type_of_call(expr, data, env, loose, cache)
    ),
    NULL
  )
}

infer_type_of_value <- function(x, scalar, loose = FALSE) {
  if (scalar && length(x) != 1) {
    return(NULL)
  }
  if (loose && identical(class(x), "factor")) {
    return("factor")
  }
  if (inherits(x, "Date", which = TRUE) == 1 && length(class(x)) == 1) {
    if (typeof(x) %in% c("double", "integer") && length(attributes(x)) == 1) {
      return("Date")
    }
    return(NULL)
  }
  if (!is.null(attributes(x))) {
    return(NULL)
  }
  switch(
    typeof(x),
    # vctrs treats a logical vector that consists only of missing values as untyped.
    # For a column this depends on the data, callers must cope with both.
    logical = if (scalar && is.na(x)) "NA" else "logical",
    integer = "integer",
    double = "numeric",
    character = "character",
    NULL
  )
}

infer_type_of_call <- function(expr, data, env, loose, cache) {
  name <- translated_call_name(expr)
  if (is.null(name)) {
    return(NULL)
  }
  pkg <- rel_find_packages(name)
  if (length(pkg) != 1) {
    return(NULL)
  }

  infer <- function(x) {
    infer_type_of_expr(x, data, env, loose, cache)
  }
  # The type of the argument, if it is one of `types`
  infer_among <- function(x, types) {
    type <- infer(x)
    if (is.null(type) || !(type %in% types)) {
      return(NULL)
    }
    type
  }
  matched_args <- function(fn) {
    # args() for primitives, as in rel_translate_lang()
    if (is.null(formals(fn))) {
      fn <- args(fn)
    }
    as.list(call_match(expr, fn, dots_env = env)[-1])
  }

  switch(
    name,
    "(" = infer(expr[[2]]),
    "$" = {
      if (identical(expr[[2]], quote(.data))) {
        if (as.character(expr[[3]]) %in% names(data)) {
          infer(expr[[3]])
        }
      } else if (identical(expr[[2]], quote(.env))) {
        var_name <- as.character(expr[[3]])
        if (exists(var_name, envir = env)) {
          infer_type_of_value(get(var_name, env), scalar = TRUE)
        }
      }
    },
    #
    "==" = ,
    "!=" = ,
    "<" = ,
    "<=" = ,
    ">" = ,
    ">=" = "logical",
    "!" = ,
    "&" = ,
    "|" = {
      # Base R also accepts numbers, DuckDB fails for other types at run time.
      types <- map(as.list(expr[-1]), infer_among, c("logical", "NA"))
      if (!any(map_lgl(types, is.null))) {
        "logical"
      }
    },
    "is.na" = ,
    "%in%" = ,
    "grepl" = "logical",
    #
    "+" = ,
    "-" = ,
    "*" = {
      types <- map(as.list(expr[-1]), infer_among, c("integer", "numeric"))
      # Integer overflow is `NA` with a warning in R, and an error in DuckDB.
      # Only the unary minus cannot overflow.
      overflows <- !loose &&
        length(types) > 1 &&
        !any(map_lgl(types, identical, "numeric"))
      if (!any(map_lgl(types, is.null)) && !overflows) {
        common_type_of_exprs(types)
      }
    },
    "/" = ,
    "log" = ,
    "log10" = {
      types <- map(as.list(expr[-1]), infer_among, c("integer", "numeric"))
      if (!any(map_lgl(types, is.null))) {
        "numeric"
      }
    },
    "abs" = infer_among(expr[[2]], c("integer", "numeric")),
    #
    "as.integer" = ,
    "n" = ,
    "row_number" = "integer",
    # Counts and parts of a date-time, only good as operands of a comparison:
    # their class in R is not always the one that the translation returns.
    "n_distinct" = ,
    "hour" = ,
    "minute" = ,
    "wday" = if (loose) "integer",
    "second" = if (loose) "numeric",
    # Aggregates only where neither the type nor the value for an empty
    # or entirely missing input differs between R and DuckDB.
    # sum(), mean(), min() and max() give 0, NaN, Inf and -Inf in R for such an input,
    # sum() and median() of integers are integer or double.
    "mean" = ,
    "sd" = {
      args <- matched_args(get(name, envir = asNamespace(pkg)))
      if (name == "mean" && !loose) {
        NULL
      } else if (!is.null(infer_among(args$x, c("integer", "numeric")))) {
        "numeric"
      }
    },
    "median" = ,
    "round" = {
      args <- matched_args(get(name, envir = asNamespace(pkg)))
      if (loose) {
        if (!is.null(infer_among(args$x, c("integer", "numeric")))) {
          "numeric"
        }
      } else {
        infer_among(args$x, "numeric")
      }
    },
    "sum" = ,
    "min" = ,
    "max" = {
      args <- as.list(expr[-1])
      args <- args[names2(args) == ""]
      if (!loose || length(args) != 1) {
        NULL
      } else if (name == "sum") {
        # The sum of integers or logicals is an integer in R, and can overflow there.
        type <- infer_among(args[[1]], c("logical", "integer", "numeric"))
        if (identical(type, "logical")) "integer" else type
      } else {
        types <- c("logical", "integer", "numeric", "character", "Date")
        infer_among(args[[1]], types)
      }
    },
    "lag" = ,
    "lead" = ,
    "first" = ,
    "last" = ,
    "nth" = {
      args <- matched_args(get(name, envir = asNamespace("dplyr")))
      if (name == "nth" && !loose) {
        NULL
      } else if (is.null(args$default)) {
        infer(args$x)
      } else if (loose) {
        types <- list(infer(args$x), infer(args$default))
        if (!any(map_lgl(types, is.null)) && length(unique(types)) == 1) {
          types[[1]]
        } else {
          common_type_of_exprs(types)
        }
      }
    },
    #
    "substr" = ,
    "sub" = ,
    "gsub" = ,
    "strftime" = "character",
    #
    "if_else" = {
      args <- matched_args(dplyr::if_else)
      if (all(names2(args) %in% c("condition", "true", "false"))) {
        common_type_of_exprs(list(infer(args$true), infer(args$false)))
      }
    },
    "coalesce" = common_type_of_exprs(map(as.list(expr[-1]), infer)),
    "case_when" = {
      args <- matched_args(dplyr::case_when)
      if (all(names2(args) %in% c("", ".default"))) {
        values <- map(args[names2(args) == ""], function(case) case[[3]])
        if (!is.null(args$.default)) {
          values <- c(values, list(args$.default))
        }
        common_type_of_exprs(map(values, infer))
      }
    },
    NULL
  )
}

# Returns the first call in `expr`, at any depth, whose translation is known to differ from dplyr
# for some input, as a list with the call and the reason, or `NULL` if there is none.
# The translation of such a call is correct on `main` where it stands alone,
# or the difference is not visible at translation time.
find_unsafe_call <- function(expr, data, env, cache = new_environment()) {
  if (!is_call(expr)) {
    return(NULL)
  }
  args <- as.list(expr[-1])
  name <- translated_call_name(expr) %||% ""
  if (name == "$") {
    return(NULL)
  }

  # Innermost first, so that the call that is the cause is reported.
  # The right-hand side of `%in%` is evaluated in R.
  for (arg in if (name == "%in%") args[1] else args) {
    unsafe <- find_unsafe_call(arg, data, env, cache)
    if (!is.null(unsafe)) {
      return(unsafe)
    }
  }

  types <- map(args, infer_type_of_expr, data, env, loose = TRUE, cache = cache)
  known <- !any(map_lgl(types, is.null))

  reason <- NULL
  if (name %in% c("+", "-", "*") && length(args) == 2) {
    if (!known || !all(unlist(types) %in% c("integer", "numeric"))) {
      reason <- "the operands are not known to be numbers"
    } else if (!("numeric" %in% unlist(types))) {
      # `NA` with a warning in R, an error at run time in DuckDB
      reason <- "integer arithmetic can overflow"
    }
  } else if (
    name %in% c("==", "!=", "<", "<=", ">", ">=") && length(args) == 2
  ) {
    is_factor <- map_lgl(types, identical, "factor")
    if (!known) {
      reason <- "the operands are not known to be comparable"
    } else if (any(is_factor)) {
      # dplyr fails for factors with different levels.
      # A factor column can be compared with a string for equality.
      if (
        sum(is_factor) != 1 ||
          !(name %in% c("==", "!=")) ||
          !is_column_expr(args[[which(is_factor)]], data) ||
          !is_string_expr(args[[which(!is_factor)]], data, env)
      ) {
        reason <- "a factor column can only be compared with a string, with `==` or `!=`"
      }
    } else {
      types <- setdiff(unlist(types), "NA")
      if (length(types) == 2 && !all(types %in% c("integer", "numeric"))) {
        reason <- "the operands are not known to be comparable"
      } else if ("character" %in% types && !(name %in% c("==", "!="))) {
        # R orders strings by the collation of the locale, DuckDB by their bytes.
        reason <- "strings are ordered differently"
      }
    }
  } else if (name == "as.integer") {
    # A factor gives its codes in R, a date the number of days
    good <- c("logical", "integer", "numeric", "character", "NA")
    if (!known || !all(unlist(types) %in% good)) {
      reason <- "only logical, numeric, and character input is known to give the same"
    }
  } else if (name %in% c("any", "all")) {
    # `NA` for an empty input and for a missing value next to a decisive one
    reason <- "the result differs for empty input and for missing values"
  }
  if (!is.null(reason)) {
    return(list(expr = expr, reason = reason))
  }

  NULL
}

# Is `expr` a column of `data`, as `x`, `(x)` or `.data$x`?
is_column_expr <- function(expr, data) {
  expr <- strip_parens(expr)
  if (is_call(expr, "$", n = 2) && identical(expr[[2]], quote(.data))) {
    expr <- expr[[3]]
  }
  is_symbol(expr) && as.character(expr) %in% names(data)
}

# Is `expr` a string, as a constant, a variable in `env` or `.env$x`?
is_string_expr <- function(expr, data, env) {
  expr <- strip_parens(expr)
  if (is_call(expr, "$", n = 2) && identical(expr[[2]], quote(.env))) {
    name <- as.character(expr[[3]])
    return(exists(name, envir = env) && is_string(get(name, env)))
  }
  if (is_symbol(expr)) {
    if (as.character(expr) %in% names(data)) {
      return(FALSE)
    }
    expr <- eval_tidy(expr, env = env)
  }
  is_string(expr) && !is.na(expr)
}

strip_parens <- function(expr) {
  while (is_call(expr, "(", n = 1)) {
    expr <- expr[[2]]
  }
  expr
}

# The common type as computed by vctrs, if DuckDB is known to agree, or `NULL`.
common_type_of_exprs <- function(types) {
  if (any(map_lgl(types, is.null))) {
    return(NULL)
  }
  types <- setdiff(unlist(types), "NA")
  if (length(types) == 0) {
    return("NA")
  }
  if (length(types) == 1) {
    return(types)
  }
  # DuckDB also combines logical with integer, but not with double.
  if (all(types %in% c("integer", "numeric"))) {
    return("numeric")
  }
  NULL
}
