# The GEOMETRY type is part of DuckDB's core only in recent versions,
# older versions need the spatial extension for it.
skip_if_no_geometry <- function() {
  ok <- tryCatch(
    {
      collect(read_sql_duckdb("SELECT 'POINT (1 2)'::GEOMETRY AS g"))
      TRUE
    },
    error = function(e) FALSE
  )
  skip_if_not(ok, "No GEOMETRY type without the spatial extension")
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
