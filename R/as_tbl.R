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
#' A duckplyr frame created with [read_sql_duckdb()] from SQL that names the view keeps it alive in the same way.
#'
#' The view is not dropped right away:
#' it can take several garbage collections until the last object that reads it is released,
#' and DuckDB holds on to the frame that it materialized last.
#' A view is never dropped inside a transaction.
#' The commit or rollback does not drop it either.
#' After the transaction has ended, the view is dropped by the next call to `as_tbl()`,
#' by the next garbage collection that releases another such view,
#' or by a duckplyr verb, which tries at most once per second.
#' Checking for a transaction runs a query,
#' which fixes the snapshot of a transaction that has not read or written anything yet.
#'
#' [dplyr::collapse()] and `tbl(con, sql(...))` create a dbplyr table from SQL text
#' and do not keep the view alive.
#' Keep the original dbplyr table as long as such a table is in use.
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
# - The dbplyr table holds the guard in an attribute of its base lazy query.
#   dbplyr verbs nest that query and keep the attribute.
# - `live` finds the guard by the name of the view, without keeping it alive.
#   A relation created from SQL that names the view takes hold of the guard,
#   see as_tbl_protect_rel().
# - The finalizer moves the view to `pending` and tries to drop it.
#   A view stays in `pending`, together with the data it reads,
#   until the drop has succeeded.
#   as_tbl() and rel_to_df() try again, the latter at most once per second after a refusal.
#
# A finalizer can run at any allocation, also in the middle of the functions below.
# `live` and `pending` are therefore environments with one binding per view:
# creating and removing a binding does not rewrite the other entries,
# as modifying a list would, so no entry is lost if a finalizer comes in between.
# The names are in lower case, DuckDB identifiers are case-insensitive.
as_tbl_views <- new_environment(list(
  # Weak references to scope guards, by view name
  live = new_environment(),
  # Views to drop, by view name, each a list with components `con`, `name` and `rel`
  pending = new_environment(),
  # TRUE while as_tbl_drop_pending() is at work
  dropping = FALSE,
  # rel_to_df() does not try again in the second before this time, as of as_tbl_now().
  # Reset by a call without a refusal and with the default connection.
  retry_after = -Inf
))

# In lower case only, as_tbl_scope_guards() converts the SQL to lower case first
as_tbl_view_name_rx <- "as_tbl_duckplyr_[a-z0-9]{10}"

as_tbl_new_scope_guard <- function(con, name, rel) {
  # The view reads from the relation and from the data behind it,
  # both must stay alive until the view is dropped
  scope_guard <- new_environment(list(con = con, name = name, rel = rel))
  reg.finalizer(scope_guard, as_tbl_finalize_scope_guard, onexit = FALSE)

  env_poke(as_tbl_views$live, tolower(name), new_weakref(scope_guard))

  scope_guard
}

as_tbl_finalize_scope_guard <- function(scope_guard) {
  key <- tolower(scope_guard$name)
  env_poke(as_tbl_views$pending, key, as.list(scope_guard))
  env_unbind(as_tbl_views$live, key)

  as_tbl_drop_pending()
}

# Drops the views whose scope guard is gone.
#
# Called from a finalizer, at an arbitrary point in time, and before queries:
# must be cheap if nothing is pending, must never fail and never write to the console.
# DuckDB refuses the statement if the garbage collection that runs the finalizer
# comes while it works on another query or signals the error of one.
# The view is then kept for the next attempt.
#
# An attempt in a transaction costs two statements and is refused every time.
# With `force = FALSE`, for callers on a hot path,
# nothing is tried for a second after a refusal.
as_tbl_drop_pending <- function(force = TRUE) {
  pending <- as_tbl_views$pending
  if (length(pending) == 0) {
    return(invisible())
  }

  if (!force) {
    # Only inside the window, the clock may have been set back
    wait <- as_tbl_views$retry_after - as_tbl_now()
    if (wait > 0 && wait <= 1) {
      return(invisible())
    }
  }

  # A finalizer that runs during the loop below only adds its view.
  # The loop works on the names it has seen at its start,
  # the next call picks up the new view.
  if (as_tbl_views$dropping) {
    return(invisible())
  }
  as_tbl_views$dropping <- TRUE
  on.exit(as_tbl_views$dropping <- FALSE)

  # All views are on the default connection, a view on an earlier one is gone with it:
  # if a drop is refused, the others are refused too
  refused <- FALSE

  for (key in env_names(pending)) {
    view <- env_get(pending, key, default = NULL)
    if (is.null(view)) {
      next
    }
    if (!as_tbl_drop_view(view)) {
      refused <- TRUE
      break
    }
    env_unbind(pending, key)
  }

  if (refused) {
    as_tbl_views$retry_after <- as_tbl_now() + 1
  } else {
    as_tbl_views$retry_after <- -Inf
  }

  invisible()
}

# Seconds, only differences matter
as_tbl_now <- function() {
  proc.time()[["elapsed"]]
}

# Returns TRUE if the view is gone, FALSE if dropping must be tried again
as_tbl_drop_view <- function(view) {
  tryCatch(
    {
      con <- view$con

      # A temporary view goes away with its connection
      if (!DBI::dbIsValid(con)) {
        return(TRUE)
      }

      # A rollback would bring the view back after we have released its data
      if (as_tbl_in_transaction(con)) {
        return(FALSE)
      }

      DBI::dbExecute(con, paste0("DROP VIEW IF EXISTS ", view$name))
      TRUE
    },
    error = function(e) {
      FALSE
    }
  )
}

# duckdb has no accessor for the transaction state of a connection.
# Outside of a transaction, each statement runs in a transaction of its own
# and sees a new identifier.
# Fails if the transaction is aborted or the connection is busy.
#
# Not free of side effects: in a transaction that has not run a statement yet,
# the query fixes the snapshot that the transaction reads from.
as_tbl_in_transaction <- function(con) {
  sql <- "SELECT txid_current() AS id"
  first <- DBI::dbGetQuery(con, sql)$id
  second <- DBI::dbGetQuery(con, sql)$id
  identical(first, second)
}

# Returns the scope guards of the as_tbl() views that the SQL names
as_tbl_scope_guards <- function(sql) {
  live <- as_tbl_views$live
  if (length(live) == 0) {
    return(list())
  }

  sql <- tolower(sql)
  keys <- unique(regmatches(sql, gregexpr(as_tbl_view_name_rx, sql))[[1]])

  # NULL if the view is not ours, or if the guard has been collected already
  compact(map(keys, function(key) {
    wref <- env_get(live, key, default = NULL)
    if (is.null(wref)) NULL else wref_key(wref)
  }))
}

# Makes a relation created from SQL keep alive the as_tbl() views that the SQL names.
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
