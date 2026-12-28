#' @return A string or a condition object.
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

    # The limits stored in the frame are not necessarily those that DuckDB
    # enforces, and materialization can fail for other reasons,
    # therefore the reason is taken from the failure itself.
    reason <- msg
    # DuckDB refuses to materialize more rows than the limit allows.
    # The hints below already say how to materialize in this case.
    size_pattern <- paste0(
      "^GetQueryResult: (Materialization would result in more than .+ rows[.])",
      " Use `collect[(][)]` or `as_tibble[(][)]` to materialize[.]$"
    )
    too_large <- tryCatch(
      isTRUE(grepl(size_pattern, msg)),
      condition = function(cnd) FALSE
    )
    if (too_large) {
      reason <- sub(size_pattern, "\\1", msg)
    }
    reason_msg <- if (isTRUE(nzchar(reason))) "{reason}"

    limits <- attr(x, "prudence")
    if (!is_prudent_duckplyr_df(x)) {
      # Not prudent: materialization is allowed but failed.
      # Materializing to temporary storage would fail in the same way.
      kind <- if (is_duckdb_tibble(x)) "lavish duckplyr frame" else "data frame"
      header <- "This operation cannot be carried out by DuckDB, and the input is a {kind} that could not be materialized."
      hint <- FALSE
    } else if (length(limits) == 0 || any(limits == 0)) {
      # A frame that forbids materialization altogether is stingy.
      header <- "This operation cannot be carried out by DuckDB, and the input is a stingy duckplyr frame."
      reason_msg <- NULL
      hint <- TRUE
    } else {
      # All other prudent frames are thrifty, also with custom limits.
      header <- "This operation cannot be carried out by DuckDB, and the input is a thrifty duckplyr frame."
      hint <- too_large
    }

    cli::cli_abort(
      parent = duckplyr_error_parent,
      call = call,
      c(
        header,
        "x" = reason_msg,
        "*" = duckplyr_error_msg,
        "i" = if (hint) {
          'Use {.code compute(prudence = "lavish")} to materialize to temporary storage and continue with {.pkg duckplyr}.'
        },
        "i" = 'See {.run vignette("prudence")} for other options.'
      )
    )
  }
}
