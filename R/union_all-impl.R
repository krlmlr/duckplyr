# Appends the rows of `y` to the rows of `x`, in this order.
# `y` must have the columns of `x`, in any order.
rel_union_all_impl <- function(x, y, x_names = names(x), y_names = names(y)) {
  x_rel <- duckdb_rel_from_df(x)
  y_rel <- duckdb_rel_from_df(y)
  if (!identical(x_names, y_names)) {
    # FIXME: Select by position
    exprs <- nexprs_from_loc(x_names, set_names(seq_along(x_names), x_names))
    y_rel <- rel_project(y_rel, exprs)
  }

  x_rel <- oo_prep(
    x_rel,
    "___row_number_x",
    extra_cols_post = "___row_number_y"
  )
  y_rel <- oo_prep(y_rel, "___row_number_y", extra_cols_pre = "___row_number_x")

  rel <- rel_union_all(x_rel, y_rel)

  # NULLs sort first in duckdb!
  rel <- oo_restore(rel, c("___row_number_x", "___row_number_y"))

  duckplyr_reconstruct(rel, x)
}
