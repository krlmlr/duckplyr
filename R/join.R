rel_join_impl <- function(
  x,
  y,
  by,
  join,
  na_matches,
  suffix = c(".x", ".y"),
  keep = NULL,
  relationship = NULL,
  error_call = caller_env(),
  relationship_call = error_call
) {
  mutating <- !(join %in% c("semi", "anti"))

  if (mutating) {
    check_keep(keep, error_call = error_call)
  }

  na_matches <- check_na_matches(na_matches, error_call = error_call)

  x_names <- tbl_vars_safe(x)
  y_names <- tbl_vars_safe(y)

  if (is_null(by)) {
    by <- join_by_common(x_names, y_names, error_call = error_call)
  } else {
    by <- as_join_by(by, error_call = error_call)
  }

  x_by <- by$x
  y_by <- by$y
  x_rel <- duckdb_rel_from_df(x)
  x_rel <- rel_set_alias(x_rel, "lhs")
  y_rel <- duckdb_rel_from_df(y)
  y_rel <- rel_set_alias(y_rel, "rhs")

  # FIXME: Split join_cols, https://github.com/tidyverse/dplyr/issues/7050
  vars <- join_cols(
    x_names = x_names,
    y_names = y_names,
    by = by,
    suffix = suffix,
    keep = keep,
    error_call = error_call
  )

  # Prototypes only, lazy columns must not be materialized
  ptypes <- map2(
    as.list(x)[vars$x$key],
    as.list(y)[vars$y$key],
    vec_ptype_lazy2
  )
  for (i in seq_along(ptypes)) {
    unread <- ptypes[[i]]$unread
    if (!is.null(unread)) {
      col <- names(vars[[unread]]$key)[[i]]
      cli::cli_abort(
        c(
          "Can't check if join keys are compatible.",
          i = "The logical column {.code {unread}${col}} could not be read to check if it only contains missing values, because materialization is restricted for this duckplyr frame."
        ),
        call = error_call
      )
    }
  }

  x_in <- map(ptypes, function(.x) .x$x)
  y_in <- map(ptypes, function(.x) .x$y)

  x_key <- as.data.frame(set_names(x_in, names(vars$x$key)))
  y_key <- as.data.frame(set_names(y_in, names(vars$x$key)))

  # Side effect: check join compatibility
  join_ptype_common(x_key, y_key, vars, error_call = error_call)

  # Rename if non-unique column names
  if (mutating) {
    if (length(intersect(x_names, y_names)) != 0) {
      x_names_remap <- paste0(x_names, "_x")
      x_by <- paste0(x_by, "_x")
      x_exprs <- exprs_from_loc(
        x,
        set_names(seq_along(x_names_remap), x_names_remap)
      )
      x_rel <- rel_project(x_rel, x_exprs)

      y_names_remap <- paste0(y_names, "_y")
      y_by <- paste0(y_by, "_y")
      y_exprs <- exprs_from_loc(
        y,
        set_names(seq_along(y_names_remap), y_names_remap)
      )
      y_rel <- rel_project(y_rel, y_exprs)
    } else {
      x_names_remap <- x_names
      y_names_remap <- y_names
    }
  }

  cond_by <- by$condition

  if (na_matches == "na") {
    cond_by[cond_by == "=="] <- "___eq_na_matches_na"
  }

  if (mutating) {
    # Before the row numbers are added, which the check does not need
    rel_join_check_relationship(
      relationship,
      x_rel,
      y_rel,
      x_by,
      y_by,
      by,
      cond_by,
      error_call = relationship_call
    )
  }

  x_rel <- oo_prep(x_rel, "___row_number_x")
  if (mutating) {
    y_rel <- oo_prep(y_rel, "___row_number_y")
  }

  x_by <- map(x_by, relexpr_reference, rel = x_rel)
  y_by <- map(y_by, relexpr_reference, rel = y_rel)

  conds <- pmap(list(cond_by, x_by, y_by), function(...) {
    relexpr_function(..1, list(..2, ..3))
  })

  if (any(by$filter != "none")) {
    join_ref_type <- "asof"
  } else {
    join_ref_type <- "regular"
  }

  joined <- rel_join(x_rel, y_rel, conds, join, join_ref_type)

  if (mutating) {
    joined <- oo_restore_order(
      joined,
      c("___row_number_x", "___row_number_y"),
      list(x_rel, y_rel)
    )

    exprs <- c(
      nexprs_from_loc(x_names_remap, vars$x$out),
      nexprs_from_loc(y_names_remap, vars$y$out)
    )

    remap <- (is.null(keep) || is_false(keep))

    if (remap) {
      by_pos <- match(names(vars$x$key), x_names)
      # Only coalesce for equi-joins
      eq_idx <- (by$condition == "==")

      if (join == "right") {
        exprs[by_pos[eq_idx]] <- map2(
          y_by[eq_idx],
          names(vars$x$key)[eq_idx],
          relexpr_set_alias
        )
      } else {
        exprs[by_pos[eq_idx]] <- pmap(
          list(x_by[eq_idx], y_by[eq_idx], names(vars$x$key)[eq_idx]),
          function(...) {
            relexpr_function("___coalesce", list(..1, ..2), alias = ..3)
          }
        )
      }
    }

    out <- rel_project(joined, exprs)
  } else {
    out <- oo_restore(joined, "___row_number_x", list(x_rel))
  } # if (mutating)

  out <- duckplyr_reconstruct(out, x)

  return(out)
}

# Used as a fallback condition in the mutating joins:
# the check below is only implemented for equality joins.
join_relationship_needs_fallback <- function(relationship, by) {
  if (is_null(relationship) || identical(relationship, "many-to-many")) {
    return(FALSE)
  }

  # An invalid value is reported by rel_join_check_relationship()
  valid <- c("one-to-one", "one-to-many", "many-to-one")
  if (!is_string(relationship) || !(relationship %in% valid)) {
    return(FALSE)
  }

  # A character `by` is always an equality join
  inherits(by, "dplyr_join_by") &&
    (any(by$condition != "==") || any(by$filter != "none"))
}

# Checks an explicit `relationship` with DuckDB before the join is built.
# `NULL` and `"many-to-many"` cost nothing.
# An invalid value and a violation are errors marked with rel_no_fallback().
# Where a fallback is possible, dplyr raises its own error for them.
# Otherwise they are raised as they are: with the class of dplyr's error,
# but for a violation the side and the row named can differ from dplyr's,
# which reports the first violation it meets when it walks through `x`.
rel_join_check_relationship <- function(
  relationship,
  x_rel,
  y_rel,
  x_by,
  y_by,
  by,
  cond_by,
  error_call = caller_env()
) {
  if (is_null(relationship)) {
    # FIXME: dplyr warns here for an unexpected many-to-many relationship
    return(invisible())
  }

  relationship <- rel_no_fallback(
    check_join_relationship(relationship, error_call = error_call)
  )
  if (relationship == "many-to-many") {
    return(invisible())
  }

  # Handled as a fallback condition by the callers
  stopifnot(length(x_by) > 0, by$condition == "==", by$filter == "none")

  # Each input is scanned once
  if (relationship == "one-to-one") {
    multiple <- rel_join_matches_multiple_both(
      x_rel,
      y_rel,
      x_by,
      y_by,
      cond_by
    )
  } else if (relationship == "many-to-one") {
    multiple <- c(
      x = rel_join_matches_multiple(x_rel, y_rel, x_by, y_by, cond_by),
      y = FALSE
    )
  } else {
    multiple <- c(
      x = FALSE,
      y = rel_join_matches_multiple(y_rel, x_rel, y_by, x_by, cond_by)
    )
  }

  if (multiple[["x"]]) {
    i <- rel_join_first_multiple(x_rel, y_rel, x_by, y_by, cond_by)
    stop_join_relationship(relationship, i, "x", "y", error_call)
  }
  if (multiple[["y"]]) {
    i <- rel_join_first_multiple(y_rel, x_rel, y_by, x_by, cond_by)
    stop_join_relationship(relationship, i, "y", "x", error_call)
  }

  invisible()
}

stop_join_relationship <- function(
  relationship,
  i,
  x_name,
  y_name,
  error_call
) {
  rel_no_fallback(
    stop_join_matches_multiple(
      i = i,
      x_name = x_name,
      y_name = y_name,
      class = paste0(
        "dplyr_error_join_relationship_",
        gsub("-", "_", relationship)
      ),
      call = error_call
    )
  )
}

# The keys that occur more than once in `rel`, with their count in `n_name`
rel_join_dups <- function(rel, by, alias, n_name = "___n", min_n = 2L) {
  dups <- rel_aggregate(
    rel,
    groups = map(by, relexpr_reference),
    aggregates = list(relexpr_function("n", list(), alias = n_name))
  )
  if (min_n > 1L) {
    dups <- rel_filter(
      dups,
      list(relexpr_function(
        ">=",
        list(relexpr_reference(n_name), relexpr_constant(min_n))
      ))
    )
  }
  rel_set_alias(dups, alias)
}

rel_join_conds <- function(cond_by, lhs_rel, lhs_by, rhs_rel, rhs_by) {
  pmap(
    list(
      cond_by,
      map(lhs_by, relexpr_reference, rel = lhs_rel),
      map(rhs_by, relexpr_reference, rel = rhs_rel)
    ),
    function(...) {
      relexpr_function(..1, list(..2, ..3))
    }
  )
}

# Is there a row in `needles_rel` that matches more than one row in `haystack_rel`?
# For an equality join, these are the rows whose key occurs more than once in the haystack,
# so that the join itself, which may explode, is never computed.
rel_join_matches_multiple <- function(
  needles_rel,
  haystack_rel,
  needles_by,
  haystack_by,
  cond_by
) {
  dups <- rel_join_dups(haystack_rel, haystack_by, "dups")
  conds <- rel_join_conds(cond_by, needles_rel, needles_by, dups, haystack_by)

  multiple <- rel_join(needles_rel, dups, conds, "semi", "regular")
  multiple <- rel_limit(multiple, 1)

  nrow(rel_to_df(multiple, prudence = "lavish")) > 0
}

# The same in both directions with one query:
# the keys of both inputs are counted, and the counts are joined.
rel_join_matches_multiple_both <- function(x_rel, y_rel, x_by, y_by, cond_by) {
  x_n <- rel_join_dups(x_rel, x_by, "dups_x", "___n_x", min_n = 1L)
  y_n <- rel_join_dups(y_rel, y_by, "dups_y", "___n_y", min_n = 1L)
  conds <- rel_join_conds(cond_by, x_n, x_by, y_n, y_by)

  joined <- rel_join(x_n, y_n, conds, "inner", "regular")
  max_n <- rel_aggregate(
    joined,
    groups = list(),
    aggregates = list(
      relexpr_function("max", list(relexpr_reference("___n_y")), alias = "x"),
      relexpr_function("max", list(relexpr_reference("___n_x")), alias = "y")
    )
  )

  max_n <- rel_to_df(max_n, prudence = "lavish")
  # No match at all gives `NA`
  c(x = isTRUE(max_n$x > 1), y = isTRUE(max_n$y > 1))
}

# The first row in `needles_rel` that matches more than one row in `haystack_rel`,
# only computed for the error message
rel_join_first_multiple <- function(
  needles_rel,
  haystack_rel,
  needles_by,
  haystack_by,
  cond_by
) {
  row_number <- "___row_number"
  while (row_number %in% rel_names(needles_rel)) {
    row_number <- paste0(row_number, "_")
  }
  needles_rel <- oo_prep(needles_rel, row_number, force = TRUE)
  needles_rel <- rel_set_alias(needles_rel, "needles")
  dups <- rel_join_dups(haystack_rel, haystack_by, "dups")
  conds <- rel_join_conds(cond_by, needles_rel, needles_by, dups, haystack_by)

  multiple <- rel_join(needles_rel, dups, conds, "semi", "regular")
  first <- rel_aggregate(
    multiple,
    groups = list(),
    aggregates = list(
      relexpr_function(
        "min",
        list(relexpr_reference(row_number)),
        alias = "i"
      )
    )
  )

  as.integer(rel_to_df(first, prudence = "lavish")$i)
}

# Marks an error that is also an error in dplyr.
# With a fallback, dplyr raises its own error.
# Without one, check_prudence() and rel_try() raise the marked error
# instead of reporting that DuckDB cannot carry out the operation.
rel_no_fallback <- function(expr) {
  try_fetch(
    expr,
    error = function(cnd) {
      class(cnd) <- c("duckplyr_error_no_fallback", class(cnd))
      cnd_signal(cnd)
    }
  )
}

rel_signal_no_fallback <- function(cnd) {
  class(cnd) <- setdiff(class(cnd), "duckplyr_error_no_fallback")
  cnd_signal(cnd)
}

# Needed because dplyr::tbl_vars() calls dplyr::group_vars() which calls dplyr::group_data()
# https://github.com/tidyverse/dplyr/issues/7668
tbl_vars_safe <- function(x) {
  if (inherits(x, "grouped_df")) {
    return(tbl_vars(x))
  }
  names(x)
}
