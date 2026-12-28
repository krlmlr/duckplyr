# The GEOMETRY type is part of DuckDB's core only in recent versions.
# Older versions need the spatial extension for it,
# and the behavior pinned in the tests was only observed with duckdb 2.0.1.
skip_if_no_geometry <- function() {
  skip_if_not_installed("duckdb", "2.0.0")
}

# A relation with a GEOMETRY column that contains a missing value,
# built without the spatial extension.
geo_sql <- function() {
  paste0(
    "SELECT * FROM (VALUES ",
    "(1, 2.0, 'POINT (1 2)'::GEOMETRY), ",
    "(2, 1.0, 'POINT (3 4)'::GEOMETRY), ",
    "(2, 3.0, 'POINT (3 4)'::GEOMETRY), ",
    "(3, 0.5, NULL)",
    ") t(id, v, geom)"
  )
}

# Little-endian WKB of a two-dimensional point
wkb_point <- function(x, y) {
  c(
    as.raw(c(1, 1, 0, 0, 0)),
    writeBin(c(x, y), raw(), size = 8, endian = "little")
  )
}

# Restores dplyr's methods for data frames until the end of the calling test,
# then puts back the state found.
# Attaching duckplyr overwrites the methods, as in `R CMD check`,
# and a reference computed on a plain data frame would then come from duckplyr.
local_dplyr_methods <- function(.local_envir = parent.frame()) {
  was_overwritten <- identical(
    get("filter.data.frame", asNamespace("dplyr")$.__S3MethodsTable__.),
    filter.duckplyr_df
  )
  withr::defer(
    if (was_overwritten) {
      suppressMessages(methods_overwrite())
    } else {
      suppressMessages(methods_restore())
    },
    envir = .local_envir
  )

  suppressMessages(methods_restore())
}
