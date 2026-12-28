#' Convert a duckplyr frame to a dbplyr table
#'
#' @description
#' `r lifecycle::badge("experimental")`
#'
#' This function converts a lazy duckplyr frame or a data frame to a dbplyr table in duckplyr's internal connection.
#' This allows using dbplyr functions on the data,
#' including hand-written SQL queries.
#' Use [as_duckdb_tibble()] to convert back to a lazy duckplyr frame.
#'
#' @details
#' The data is exposed to dbplyr as a temporary view.
#' The view is dropped when the dbplyr table, everything derived from it with dbplyr verbs,
#' and every duckplyr frame created from those with [as_duckdb_tibble()] have been garbage-collected.
#'
#' @param .data A lazy duckplyr frame or a data frame.
#' @return A dbplyr table.
#' @export
#' @examplesIf requireNamespace("dbplyr", quietly = TRUE)
#' df <- duckdb_tibble(a = 1L)
#' df
#'
#' tbl <- as_tbl(df)
#' tbl
#'
#' tbl %>%
#'   mutate(b = sql("a + 1")) %>%
#'   as_duckdb_tibble()
as_tbl <- function(.data) {
  check_installed("dbplyr")

  # The view is read back via the default connection,
  # fail before creating it elsewhere
  check_df_default_connection(.data)

  # A good moment to drop views whose drop was refused earlier:
  # we are about to use the connection anyway.
  as_tbl_drop_pending()

  rel <- duckdb_rel_from_df(.data)

  con <- get_default_duckdb_connection()
  name <- unique_table_name("as_tbl_")

  # Side effect
  duckdb$rel_to_view(rel, "", name, temporary = TRUE)

  # Drop view when object goes out of scope
  scope_guard <- as_tbl_new_scope_guard(con, name, rel)

  out <- dplyr::tbl(con, name)
  attr(out$lazy_query, "duckplyr_scope_guard") <- scope_guard
  out
}

# The life cycle of the view behind as_tbl():
#
# - The view lives as long as its scope guard, an environment with a finalizer.
# - The dbplyr table holds the guard in an attribute of its base lazy query,
#   dbplyr verbs nest that query and keep the attribute.
# - `live` finds the guard by the name of the view, without keeping it alive.
#   A relation created from SQL that names the view takes hold of the guard,
#   see as_tbl_protect_rel().
# - The finalizer moves the view to `pending` and tries to drop it.
#   A view stays in `pending`, together with the data it reads, until the drop has succeeded.
as_tbl_views <- new_environment(list(
  # Named list of weak references to scope guards, by view name
  live = list(),
  # List of views to drop, each a list with components `con`, `name` and `rel`
  pending = list()
))

as_tbl_view_name_rx <- "as_tbl_duckplyr_[a-zA-Z0-9]{10}"

as_tbl_new_scope_guard <- function(con, name, rel) {
  # The view reads from the relation and from the data behind it,
  # both must stay alive until the view is dropped.
  scope_guard <- new_environment(list(con = con, name = name, rel = rel))
  reg.finalizer(scope_guard, as_tbl_finalize_scope_guard, onexit = FALSE)

  as_tbl_views$live[[name]] <- new_weakref(scope_guard)

  scope_guard
}

as_tbl_finalize_scope_guard <- function(scope_guard) {
  as_tbl_views$live[[scope_guard$name]] <- NULL
  as_tbl_views$pending <- c(as_tbl_views$pending, list(as.list(scope_guard)))

  as_tbl_drop_pending()
}

# Drops the views whose scope guard is gone.
#
# Called from a finalizer, at an arbitrary point in time:
# must never fail and never write to the console.
# DuckDB refuses the statement if the garbage collection that runs the finalizer
# comes while it works on another query or signals the error of one,
# the view is then kept for the next attempt.
as_tbl_drop_pending <- function() {
  pending <- as_tbl_views$pending
  if (length(pending) == 0) {
    return(invisible())
  }

  # Not reentrant: a garbage collection during the loop below can call us again.
  as_tbl_views$pending <- list()

  dropped <- map_lgl(pending, as_tbl_drop_view)

  # Views that failed to drop come first, new ones may have been added in the meantime
  as_tbl_views$pending <- c(pending[!dropped], as_tbl_views$pending)

  invisible()
}

# Returns TRUE if the view is gone, FALSE if dropping must be tried again
as_tbl_drop_view <- function(view) {
  tryCatch(
    {
      # A temporary view goes away with its connection
      if (DBI::dbIsValid(view$con)) {
        DBI::dbExecute(view$con, paste0("DROP VIEW IF EXISTS ", view$name))
      }
      TRUE
    },
    error = function(e) {
      FALSE
    }
  )
}

# Returns the scope guards of the as_tbl() views that the SQL names
as_tbl_scope_guards <- function(sql) {
  live <- as_tbl_views$live
  if (length(live) == 0) {
    return(list())
  }

  names <- unique(regmatches(sql, gregexpr(as_tbl_view_name_rx, sql))[[1]])
  names <- intersect(names, names(live))

  # NULL if the guard has been collected already
  compact(map(live[names], wref_key))
}

# Makes a relation created from SQL keep the as_tbl() views alive that the SQL names.
#
# The guards are attached to the relation object, an external pointer.
# Everything that can still run the query holds on to this very object:
# a duckplyr frame through its ALTREP columns and row names,
# a relation derived from it through its protection list.
as_tbl_protect_rel <- function(rel, sql) {
  scope_guards <- as_tbl_scope_guards(sql)
  if (length(scope_guards) > 0) {
    attr(rel, "duckplyr_scope_guards") <- scope_guards
  }
  rel
}
