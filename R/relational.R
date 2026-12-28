#' Try the DuckDB implementation of a verb, prepare the dplyr fallback
#'
#' @description
#' Every `duckplyr_df` method that can fall back to dplyr wraps its DuckDB code in `rel_try()`.
#' `rel_try()` runs that code unless one of the conditions for an early drop-out applies.
#' If a condition applies or the code fails, `rel_try()` counts, records, and optionally announces the fallback, and returns the reason.
#' It does not run the fallback itself, the calling method does that next, usually with dplyr's data frame method.
#' The exceptions are `compute()`, which raises an error, `explain()`, which only writes a line,
#' and `head()`, which calls `NextMethod()`.
#'
#' It must be called directly from the method, because it derives the verb name from the calling function.
#'
#' @details
#' A call in a verb looks like this, shortened from `filter.duckplyr_df()`:
#'
#' ```r
#' duckplyr_error <- rel_try(
#'   list(name = "filter", x = .data, args = try_list(dots = dots, by = by, preserve = .preserve)),
#'   "Can't use relational without filter conditions." = (length(dots) == 0),
#'   {
#'     rel <- duckdb_rel_from_df(.data)
#'     # ... build the relation ...
#'     out <- duckplyr_reconstruct(out_rel, .data)
#'     return(out)
#'   }
#' )
#'
#' # dplyr fallback: reached only if the block above didn't return
#' check_prudence(.data, duckplyr_error) # fails for data that must not be materialized
#' filter <- dplyr$filter.data.frame
#' out <- filter(.data, ..., .by = {{ .by }}, .preserve = .preserve)
#' ```
#'
#' @section Environment variables:
#' Each variable takes effect only if set to `"TRUE"`.
#'
#' - `DUCKPLYR_FALLBACK_FORCE`: always fall back.
#'   Neither the conditions nor the block are evaluated, and nothing is recorded or announced.
#'   Takes precedence over `DUCKPLYR_FORCE`.
#' - `DUCKPLYR_FORCE`: never fall back.
#'   A condition that applies raises an error.
#'   Before that, the reason is recorded if logging is enabled,
#'   and also printed if `DUCKPLYR_FALLBACK_INFO` is set.
#'   The block runs without error handling, so its errors reach the user unchanged.
#' - `DUCKPLYR_FALLBACK_INFO`: print a message for each fallback,
#'   with the reason or with the error from the block as parent.
#'   With `DUCKPLYR_FORCE`, only the message for a condition is printed.
#'
#' @section Telemetry:
#' `tel_collect()` records the reason and an anonymized version of `call` in a local file,
#' unless logging is disabled, see `?fallback`.
#' This function does not upload anything.
#'
#' Two variables are meant for testing, both act before the variables above:
#' `DUCKPLYR_TELEMETRY_PREP_TEST` evaluates `call`,
#' `DUCKPLYR_TELEMETRY_TEST` raises an error that contains the JSON representation of `call`.
#' Currently the tests set only the latter.
#'
#' @param call A description of the verb call for telemetry:
#'   a list with elements `name`, `x`, `y` for two-table verbs, and `args`,
#'   the latter usually built with `try_list()`, which turns errors into strings.
#'   With `NULL`, only the reason is recorded:
#'   this is used by verbs without a DuckDB implementation, and by `compute()` and `slice_head()`.
#'   `pull()` passes its data as `.data` instead of `x`, so the data is not described in the record.
#'   Evaluated only when needed.
#' @param rel A `{}` block with the DuckDB implementation.
#'   It is evaluated in the calling method, and must end with `return()`,
#'   which returns from that method.
#'   A block that completes without `return()` or an error is an internal error.
#' @param ... Conditions for an early drop-out, each named with the reason as a \pkg{cli} message.
#'   All conditions are evaluated before the first one that is `TRUE` wins,
#'   so a condition cannot rely on an earlier one being `FALSE`.
#'   A reason of `"-"` is not recorded.
#' @return Only returns if the method must fall back:
#'   the name of the condition that applies (a string),
#'   `"Fallback enforced"`, or the error raised by the block (a condition object).
#' @noRd
rel_try <- function(call, rel, ...) {
  call_name <- as.character(sys.call(-1)[[1]])

  meta_call(gsub("[.]duckplyr_df$", "", call_name))

  # Avoid error when called via dplyr:::filter.data.frame() (in yamlet)
  if (length(call_name) == 1 && !(call_name %in% stats$calls)) {
    stats$calls <- c(stats$calls, call_name)
  }

  stats$attempts <- stats$attempts + 1L

  if (Sys.getenv("DUCKPLYR_TELEMETRY_PREP_TEST") == "TRUE") {
    force(call)
  }

  if (Sys.getenv("DUCKPLYR_TELEMETRY_TEST") == "TRUE") {
    force(call)
    json <- call_to_json(
      error_cnd(message = paste0("Error in ", call$name)),
      call
    )
    cli::cli_abort("{call$name}: {json}")
  }

  if (Sys.getenv("DUCKPLYR_FALLBACK_FORCE") == "TRUE") {
    stats$fallback <- stats$fallback + 1L
    return("Fallback enforced")
  }

  dots <- list(...)
  for (i in seq_along(dots)) {
    if (isTRUE(dots[[i]])) {
      stats$fallback <- stats$fallback + 1L
      if (!dplyr_mode) {
        message <- names(dots)[[i]]
        if (message != "-") {
          tel_collect(message, call)
        }

        if (Sys.getenv("DUCKPLYR_FALLBACK_INFO") == "TRUE") {
          inform(
            message = c(
              "Cannot process duckplyr query with DuckDB, falling back to dplyr.",
              i = cli::format_inline(message)
            )
          )
        }
        if (Sys.getenv("DUCKPLYR_FORCE") == "TRUE") {
          cli::cli_abort(c(
            "Fallback not available with {.envvar DUCKPLYR_FORCE}.",
            i = message
          ))
        }
      }

      return(message)
    }
  }

  if (Sys.getenv("DUCKPLYR_FORCE") == "TRUE") {
    force(rel)
    cli::cli_abort(
      "Must use a {.code return()} in {.code rel_try()}.",
      .internal = TRUE
    )
  }

  out <- rlang::try_fetch(rel, error = identity)
  if (inherits(out, "error")) {
    tel_collect(out, call)

    if (Sys.getenv("DUCKPLYR_FALLBACK_INFO") == "TRUE") {
      rlang::cnd_signal(rlang::message_cnd(
        message = "Error processing duckplyr query with DuckDB, falling back to dplyr.",
        parent = out
      ))
    }
    stats$fallback <- stats$fallback + 1L
    return(out)
  }

  # Never reached due to return() in code
  cli::cli_abort(
    "Must use a {.code return()} in {.code rel_try()}.",
    .internal = TRUE
  )
}

rel_translate_dots <- function(dots, data, call = caller_env()) {
  if (is.null(names(dots))) {
    map(dots, rel_translate, data, call = call)
  } else {
    imap(dots, rel_translate, data = data, call = call)
  }
}

# Currently does not support referring to names created during the `summarise()` call.
# Also has specific support for `across()`.
rel_translate_dots_summarise <- function(dots, data, call = caller_env()) {
  stopifnot(
    !is.null(names(dots))
  )

  out <- reduce(seq_along(dots), .init = NULL, function(.x, .y) {
    current_names <- c(names(data), .x$new)

    dot <- dots[[.y]]
    expanded <- duckplyr_expand_across(data, dot)

    if (is.null(expanded)) {
      new <- names(dots)[[.y]]
      translation <- list(rel_translate(
        dots[[.y]],
        alias = new,
        data,
        names_forbidden = .x$new,
        call = call
      ))
    } else {
      new <- names(expanded)
      translation <- imap(expanded, function(expr, name) {
        rel_translate(
          expr,
          alias = name,
          data,
          names_forbidden = .x$new,
          call = call
        )
      })
    }

    list(
      new = c(.x$new, new),
      translation = c(.x$translation, translation)
    )
  })
  out$translation
}

new_failing_mask <- function(names_data) {
  env <- new_environment()
  walk(
    names_data,
    ~ env_bind_lazy(env, !!.x := stop("Can't access data in this context"))
  )
  new_data_mask(env)
}

#' @param duckplyr_error Return value from rel_try()
#' @noRd
check_prudence <- function(x, duckplyr_error, call = caller_env()) {
  msg <- tryCatch(nrow(x), error = conditionMessage)
  if (is.character(msg)) {
    duckplyr_error_msg <- if (is.character(duckplyr_error)) duckplyr_error
    duckplyr_error_parent <- if (is_condition(duckplyr_error)) duckplyr_error
    cli::cli_abort(
      parent = duckplyr_error_parent,
      call = call,
      c(
        "This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame.",
        "*" = duckplyr_error_msg,
        "i" = 'Use {.code compute(prudence = "lavish")} to materialize to temporary storage and continue with {.pkg duckplyr}.',
        "i" = 'See {.run vignette("prudence")} for other options.'
      )
    )
  }
}
