# Translation of dplyr::if_else(), called from rel_translate_lang().
#
# DuckDB's CASE is more lenient than dplyr::if_else():
# it casts a non-logical condition, broadcasts a scalar condition,
# converts string literals to the type of the other branch,
# and combines factors with different levels to a string.
# The checks below abort the translation where the result could differ from dplyr.

rel_translate_if_else <- function(
  expr,
  do_translate,
  data,
  env,
  in_window,
  call = caller_env()
) {
  # call_match() already applied by the caller
  args <- as.list(expr[-1])
  bad <- !(names(args) %in% c("condition", "true", "false", "missing"))
  if (any(bad)) {
    cli::cli_abort(
      "{.code if_else({names(args)[which(bad)[[1]]]} = )} not supported",
      call = call
    )
  }
  if (!all(c("condition", "true", "false") %in% names(args))) {
    cli::cli_abort(
      "{.fun if_else} needs {.arg condition}, {.arg true}, and {.arg false}.",
      call = call
    )
  }

  # `missing = NULL` is the default
  args <- args[c(
    "condition",
    "true",
    "false",
    if (!is.null(args$missing)) "missing"
  )]

  # Translating first lets a nested `if_else()` hand over what it knows,
  # which keeps the work linear in the nesting depth.
  # This relies on the attribute staying on the expression that is returned here,
  # and on `(`, `.data$` and `.env$` being the only calls
  # whose translation is the unchanged translation of their argument.
  out <- map(args, do_translate, in_window = in_window)
  infos <- map2(args, out, function(arg, translated) {
    if_else_translated_info(translated) %||% if_else_info(arg, data, env)
  })
  condition <- infos$condition
  branches <- infos[-1]

  if (!(condition$type %in% c("logical", "unspecified", "passthrough"))) {
    cli::cli_abort(
      "Can't translate {.fun if_else} if {.arg condition} is not known to be logical.",
      call = call
    )
  }

  combined <- if_else_combine(branches)
  if (combined$type == "mismatch") {
    cli::cli_abort(
      "Can't translate {.fun if_else} for factors with different levels or mixed with other types.",
      call = call
    )
  }
  if (combined$type == "unspecified") {
    cli::cli_abort(
      "Can't translate {.fun if_else} if all values are {.code NA}.",
      call = call
    )
  }

  scalar <- map_lgl(branches, ~ .x$scalar)
  if (isTRUE(condition$scalar) && any(!scalar, na.rm = TRUE)) {
    cli::cli_abort(
      "Can't translate {.fun if_else} with a scalar {.arg condition} and non-scalar values.",
      call = call
    )
  }

  # A string literal would be cast to the type of the other values,
  # an explicit type makes DuckDB reject the combination like dplyr does.
  for (name in names(branches)) {
    if (if_else_is_string_literal(out[[name]])) {
      out[[name]] <- relexpr_function("___if_else_chr", list(out[[name]]))
    }
  }

  if (is.null(out$missing)) {
    fun <- relexpr_function("if_else", out, order_bys = list())
  } else {
    fun <- relexpr_function("___if_else_missing", out, order_bys = list())
  }

  combined$scalar <- condition$scalar
  attr(fun, "if_else_info") <- combined
  fun
}

# A string constant, also inside `suppressWarnings()` which is a transparent macro.
# A factor constant is passed to DuckDB as a string too.
if_else_is_string_literal <- function(x) {
  if (inherits(x, "relational_relexpr_constant")) {
    return(is.character(x$val) || is.factor(x$val))
  }
  if_else_is_suppress_warnings(x) && if_else_is_string_literal(x$args[[1]])
}

# What a translated `if_else()` knows about itself, also inside `suppressWarnings()`
if_else_translated_info <- function(x) {
  info <- attr(x, "if_else_info")
  if (is.null(info) && if_else_is_suppress_warnings(x)) {
    info <- if_else_translated_info(x$args[[1]])
  }
  info
}

if_else_is_suppress_warnings <- function(x) {
  inherits(x, "relational_relexpr_function") &&
    identical(x$name, "suppressWarnings") &&
    length(x$args) == 1
}

# Describes what is known about an expression without translating it:
#
# - `type`: `"logical"`, `"character"`, `"factor"` (with `levels`),
#   `"factor_constant"` (a factor that is not a column),
#   `"unspecified"` (a bare `NA`), `"other"` (known to be none of the above),
#   `"mismatch"` (DuckDB and dplyr disagree on the type),
#   `"passthrough"` (a `dd$` call, only DuckDB knows),
#   or `"opaque"` (unknown, not accepted as a condition).
# - `scalar`: `TRUE` if dplyr computes a value of size one,
#   `FALSE` for one value per row, `NA` if unknown.
#
# Only needs to be accurate for expressions that can be translated,
# the translation of everything else fails later.
if_else_info <- function(expr, data, env) {
  opaque <- list(type = "opaque", scalar = NA)
  passthrough <- list(type = "passthrough", scalar = NA)

  if (typeof(expr) == "symbol") {
    name <- as.character(expr)
    if (name %in% names(data)) {
      return(if_else_value_info(data[[name]], scalar = FALSE))
    }
    val <- tryCatch(eval_tidy(expr, env = env), error = function(e) NULL)
    return(if_else_value_info(val, scalar = TRUE))
  }

  if (typeof(expr) != "language") {
    return(if_else_value_info(expr, scalar = TRUE))
  }

  fun <- expr[[1]]
  if (is.call(fun) && identical(fun[[1]], quote(`::`))) {
    if (identical(fun[[2]], quote(dd))) {
      return(passthrough)
    }
    fun <- fun[[3]]
  } else if (is.call(fun) && identical(fun[[1]], quote(`$`))) {
    if (identical(fun[[2]], quote(dd))) {
      return(passthrough)
    }
  }
  if (!is.symbol(fun)) {
    return(opaque)
  }
  name <- as.character(fun)

  if (name == "$") {
    if (identical(expr[[2]], quote(.data))) {
      return(if_else_info(expr[[3]], data, env))
    }
    if (identical(expr[[2]], quote(.env))) {
      val <- tryCatch(
        get(as.character(expr[[3]]), env),
        error = function(e) NULL
      )
      return(if_else_value_info(val, scalar = TRUE))
    }
    return(opaque)
  }

  args <- tryCatch(
    as.list(if_else_call_match(expr, name, env)[-1]),
    error = function(e) NULL
  )
  if (is.null(args)) {
    return(opaque)
  }

  infos <- map(args, if_else_info, data = data, env = env)
  # The first argument that holds data, after `call_match()`
  x <- infos[names2(infos) %in% c("", "x", "expr")]
  x <- if (length(x) > 0) x[[1]] else opaque

  scalars <- map_lgl(infos, ~ .x$scalar)
  scalar <- if (any(!scalars, na.rm = TRUE)) FALSE else all(scalars)

  switch(
    name,
    "(" = ,
    "suppressWarnings" = x,
    #
    "==" = ,
    "!=" = ,
    "<" = ,
    ">" = ,
    "<=" = ,
    ">=" = ,
    "!" = ,
    "&" = ,
    "|" = ,
    "is.na" = ,
    "grepl" = list(type = "logical", scalar = scalar),
    "%in%" = list(type = "logical", scalar = x$scalar),
    "any" = ,
    "all" = list(type = "logical", scalar = TRUE),
    #
    "sum" = ,
    "mean" = ,
    "sd" = ,
    "median" = ,
    "n" = ,
    "n_distinct" = list(type = "other", scalar = TRUE),
    # min() and max() return an integer for a logical input
    "min" = ,
    "max" = {
      if (x$type %in% c("logical", "unspecified")) {
        x$type <- "other"
      }
      x$scalar <- TRUE
      x
    },
    "first" = ,
    "last" = ,
    "nth" = {
      x$scalar <- TRUE
      x
    },
    #
    # dplyr casts `default` to the type of `x`, DuckDB may cast the other way
    "lag" = ,
    "lead" = {
      default <- infos$default
      if (!is.null(default) && !(default$type %in% c("unspecified", x$type))) {
        x$type <- "mismatch"
      }
      x
    },
    "row_number" = list(type = "other", scalar = FALSE),
    #
    "coalesce" = {
      out <- if_else_combine(infos)
      out$scalar <- scalar
      out
    },
    "if_else" = {
      out <- if_else_combine(infos[names2(infos) != "condition"])
      out$scalar <- infos$condition$scalar %||% NA
      out
    },
    #
    "sub" = ,
    "gsub" = ,
    "substr" = ,
    "strftime" = list(type = "character", scalar = scalar),
    #
    "+" = ,
    "-" = ,
    "*" = ,
    "/" = ,
    "abs" = ,
    "round" = ,
    "as.integer" = ,
    "log" = ,
    "log10" = ,
    "hour" = ,
    "minute" = ,
    "second" = ,
    "wday" = list(type = "other", scalar = scalar),
    #
    opaque
  )
}

if_else_value_info <- function(x, scalar) {
  # Only inspects the type and the attributes,
  # must not materialize a column of a duckplyr frame
  if (is.null(x)) {
    type <- "opaque"
  } else if (is.factor(x) && scalar) {
    # A factor constant is passed to DuckDB as a string
    type <- "factor_constant"
  } else if (is.factor(x)) {
    return(list(
      type = "factor",
      scalar = scalar,
      levels = list(levels(x), class(x))
    ))
  } else if (is.object(x)) {
    type <- "other"
  } else if (is.logical(x)) {
    # A logical `NA` constant takes on the type of the other values
    type <- if (scalar && length(x) == 1 && is.na(x)) {
      "unspecified"
    } else {
      "logical"
    }
  } else if (is.character(x)) {
    type <- "character"
  } else {
    type <- "other"
  }
  list(type = type, scalar = scalar)
}

# The type that results from combining values as in `vctrs::vec_ptype_common()`,
# `"mismatch"` if DuckDB computes a different type or fails
if_else_combine <- function(infos) {
  types <- map_chr(infos, ~ .x$type)
  infos <- infos[types != "unspecified"]
  types <- types[types != "unspecified"]

  # A factor constant is a string for DuckDB.
  # This agrees with dplyr only if a string makes the result a string.
  if ("factor_constant" %in% types && "character" %in% types) {
    types[types == "factor_constant"] <- "character"
  }

  if (length(types) == 0) {
    type <- "unspecified"
  } else if (any(c("mismatch", "factor_constant") %in% types)) {
    type <- "mismatch"
  } else if ("factor" %in% types) {
    levels <- unique(map(infos[types == "factor"], ~ .x$levels))
    if (all(types == "factor")) {
      if (length(levels) == 1) {
        return(list(type = "factor", scalar = NA, levels = levels[[1]]))
      }
      # DuckDB returns a string, dplyr a factor with the union of the levels
      type <- "mismatch"
    } else if (all(types %in% c("factor", "character"))) {
      type <- "character"
    } else {
      type <- "mismatch"
    }
  } else if ("opaque" %in% types) {
    type <- "opaque"
  } else if ("passthrough" %in% types) {
    type <- "passthrough"
  } else if (all(types == "logical")) {
    type <- "logical"
  } else if (all(types == "character")) {
    type <- "character"
  } else {
    type <- "other"
  }

  list(type = type, scalar = NA)
}

if_else_call_match <- function(expr, name, env) {
  pkgs <- rel_find_packages(name)
  if (is.null(pkgs)) {
    return(NULL)
  }
  fn <- get0(name, envir = asNamespace(pkgs[[1]]), mode = "function")
  if (!is.null(fn) && is.null(formals(fn))) {
    fn <- args(fn)
  }
  if (is.null(fn)) {
    return(expr)
  }
  call_match(expr, fn, dots_env = env)
}
