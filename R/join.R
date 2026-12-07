rel_join_impl <- function(
  x,
  y,
  by,
  join,
  na_matches,
  suffix = c(".x", ".y"),
  keep = NULL,
  relationship = NULL,
  error_call = caller_env()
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

  # vec_ptype_safe: https://github.com/r-lib/vctrs/issues/1956
  x_in <- map(as.list(x)[vars$x$key], vec_ptype_safe)
  y_in <- map(as.list(y)[vars$y$key], vec_ptype_safe)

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

  x_rel <- oo_prep(x_rel, "___row_number_x")
  if (mutating) {
    y_rel <- oo_prep(y_rel, "___row_number_y")
  }

  x_by_names <- x_by
  y_by_names <- y_by
  x_by <- map(x_by, relexpr_reference, rel = x_rel)
  y_by <- map(y_by, relexpr_reference, rel = y_rel)

  cond_by <- by$condition

  if (na_matches == "na") {
    cond_by[cond_by == "=="] <- "___eq_na_matches_na"
  }

  if (mutating) {
    rel_join_check_relationship(
      relationship,
      x_rel,
      y_rel,
      x_by_names,
      y_by_names,
      by,
      cond_by,
      error_call = error_call
    )
  }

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

# Checks an explicit `relationship` with DuckDB before the join is built.
# `NULL` and `"many-to-many"` cost nothing.
# All errors raised here are caught by `rel_try()`, which hands over to dplyr,
# and dplyr then reports the violation in its own words, including the row.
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

  relationship <- check_join_relationship(relationship, error_call = error_call)
  if (relationship == "many-to-many") {
    return(invisible())
  }

  if (
    length(x_by) == 0 || any(by$condition != "==") || any(by$filter != "none")
  ) {
    cli::cli_abort(
      "{.arg relationship} not supported for non-equi joins",
      call = error_call
    )
  }

  # Same order as in dplyr: first `x`, then `y`
  if (relationship %in% c("one-to-one", "many-to-one")) {
    if (rel_join_matches_multiple(x_rel, y_rel, x_by, y_by, cond_by)) {
      stop_join_relationship(relationship, "x", "y", error_call)
    }
  }

  if (relationship %in% c("one-to-one", "one-to-many")) {
    if (rel_join_matches_multiple(y_rel, x_rel, y_by, x_by, cond_by)) {
      stop_join_relationship(relationship, "y", "x", error_call)
    }
  }

  invisible()
}

stop_join_relationship <- function(relationship, x_name, y_name, error_call) {
  stop_join(
    message = glue(
      "Each row in `{x_name}` must match at most 1 row in `{y_name}`."
    ),
    class = paste0(
      "dplyr_error_join_relationship_",
      gsub("-", "_", relationship)
    ),
    call = error_call
  )
}

# Is there a row in `needles_rel` that matches more than one row in `haystack_rel`?
# For an equi-join, these are the rows whose key occurs more than once in the haystack,
# so that the join itself, which may explode, is never computed.
rel_join_matches_multiple <- function(
  needles_rel,
  haystack_rel,
  needles_by,
  haystack_by,
  cond_by
) {
  dups <- rel_aggregate(
    haystack_rel,
    groups = map(haystack_by, relexpr_reference),
    aggregates = list(relexpr_function("n", list(), alias = "___n"))
  )
  dups <- rel_filter(
    dups,
    list(relexpr_function(
      ">",
      list(relexpr_reference("___n"), relexpr_constant(1L))
    ))
  )
  dups <- rel_set_alias(dups, "dups")

  conds <- pmap(
    list(
      cond_by,
      map(needles_by, relexpr_reference, rel = needles_rel),
      map(haystack_by, relexpr_reference, rel = dups)
    ),
    function(...) {
      relexpr_function(..1, list(..2, ..3))
    }
  )

  multiple <- rel_join(needles_rel, dups, conds, "semi", "regular")
  multiple <- rel_limit(multiple, 1)

  nrow(rel_to_df(multiple, prudence = "lavish")) > 0
}

# Needed because dplyr::tbl_vars() calls dplyr::group_vars() which calls dplyr::group_data()
# https://github.com/tidyverse/dplyr/issues/7668
tbl_vars_safe <- function(x) {
  if (inherits(x, "grouped_df")) {
    return(tbl_vars(x))
  }
  names(x)
}
