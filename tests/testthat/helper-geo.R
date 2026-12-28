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
