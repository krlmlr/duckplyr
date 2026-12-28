# Pins the behavior for spatial data, see tidyverse/duckplyr#91.

test_that("sf objects are rejected with an error", {
  skip_if_not_installed("sf")

  pts <- sf::st_sf(
    id = 1:3,
    geometry = sf::st_sfc(
      sf::st_point(c(1, 2)),
      sf::st_point(c(3, 4)),
      sf::st_point(c(5, 6)),
      crs = 4326
    )
  )

  # The message is expected to change if sf input gets a dedicated error,
  # only the fact that there is an error is pinned for good.
  expect_snapshot(error = TRUE, {
    as_duckdb_tibble(pts)
    as_duckdb_tibble(pts, prudence = "stingy")
    duckdb_tibble(pts)
    duckdb_tibble(id = 1:3, geometry = pts$geometry)
    as_duckdb_tibble(tibble::as_tibble(pts))
  })
})

test_that("sf objects keep class, geometry, and CRS with methods_overwrite()", {
  skip_if_not_installed("sf")
  # For the registration of sf's dplyr methods
  requireNamespace("sf", quietly = TRUE)
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  pts <- sf::st_sf(
    id = c(1L, 2L, 2L),
    v = c(2, 1, 3),
    geometry = sf::st_sfc(
      sf::st_point(c(1, 2)),
      sf::st_point(c(3, 4)),
      sf::st_point(c(3, 4)),
      crs = 4326
    )
  )
  other <- tibble(id = 1:2, z = c("a", "b"))

  run <- function() {
    list(
      filter = filter(pts, id > 1),
      select = select(pts, id),
      arrange = arrange(pts, v),
      mutate = mutate(pts, w = v + 1),
      summarise = summarise(pts, n = n()),
      count = count(pts, id),
      distinct = distinct(pts, id, .keep_all = TRUE),
      distinct_drop = distinct(pts, id),
      left_join = left_join(pts, other, by = "id"),
      left_join_rhs = left_join(other, pts, by = "id"),
      tibble_filter = filter(tibble::as_tibble(pts), id > 1),
      tibble_arrange = arrange(tibble::as_tibble(pts), v)
    )
  }

  # Attaching duckplyr overwrites the methods, as in `R CMD check`
  was_overwritten <- identical(
    get("filter.data.frame", asNamespace("dplyr")$.__S3MethodsTable__.),
    filter.duckplyr_df
  )
  withr::defer({
    if (was_overwritten) {
      suppressMessages(methods_overwrite())
    } else {
      suppressMessages(methods_restore())
    }
  })

  suppressMessages(methods_restore())
  dplyr_out <- run()

  suppressMessages(methods_overwrite())

  duckplyr_out <- suppressMessages(run())

  expect_identical(duckplyr_out, dplyr_out)
  expect_s3_class(duckplyr_out$filter, "sf")
  expect_identical(sf::st_crs(duckplyr_out$filter), sf::st_crs(pts))
})

test_that("a GEOMETRY column is read as a list of WKB raw vectors", {
  skip_if_no_geometry()

  for (prudence in c("lavish", "thrifty", "stingy")) {
    out <- collect(read_sql_duckdb(geo_sql(), prudence = prudence))
    expect_identical(
      out$geom,
      list(wkb_point(1, 2), wkb_point(3, 4), wkb_point(3, 4), NULL)
    )
  }
})

test_that("verbs keep a GEOMETRY column, stingy frame", {
  skip_if_no_geometry()
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- read_sql_duckdb(geo_sql(), prudence = "stingy")
  ref <- collect(df)
  other <- tibble(id = 1:2, z = c("a", "b"))

  expect_identical(collect(select(df, geom, id)), select(ref, geom, id))
  expect_identical(collect(filter(df, id > 1)), filter(ref, id > 1))
  expect_identical(collect(arrange(df, v)), arrange(ref, v))
  expect_identical(collect(mutate(df, w = v + 1)), mutate(ref, w = v + 1))
  expect_identical(
    collect(left_join(df, other, by = "id")),
    left_join(ref, other, by = "id")
  )
  expect_identical(
    collect(inner_join(other, df, by = "id")),
    inner_join(other, ref, by = "id")
  )
  expect_identical(
    collect(summarise(df, n = n(), .by = id)),
    summarise(ref, n = n(), .by = id)
  )
  expect_identical(collect(head(df, 2)), head(ref, 2))
})

test_that("verbs keep a GEOMETRY column, Parquet", {
  skip_if_no_geometry()
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  path <- withr::local_tempfile(fileext = ".parquet")
  compute_parquet(read_sql_duckdb(geo_sql(), prudence = "stingy"), path)

  df <- read_parquet_duckdb(path, prudence = "stingy")
  ref <- collect(df)
  other <- tibble(id = 1:2, z = c("a", "b"))

  expect_identical(
    ref$geom,
    list(wkb_point(1, 2), wkb_point(3, 4), wkb_point(3, 4), NULL)
  )
  expect_identical(collect(select(df, geom, id)), select(ref, geom, id))
  expect_identical(collect(filter(df, id > 1)), filter(ref, id > 1))
  expect_identical(collect(arrange(df, v)), arrange(ref, v))
  expect_identical(collect(mutate(df, w = v + 1)), mutate(ref, w = v + 1))
  expect_identical(
    collect(left_join(df, other, by = "id")),
    left_join(ref, other, by = "id")
  )
  expect_identical(
    collect(summarise(df, n = n(), .by = id)),
    summarise(ref, n = n(), .by = id)
  )
})

test_that("spatial functions work via dd$ on a GEOMETRY column", {
  skip_if_no_geometry()
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")
  skip_on_cran()
  skip_if_not(can_load_extension("spatial"))

  db_exec("INSTALL spatial")
  db_exec("LOAD spatial")

  path <- withr::local_tempfile(fileext = ".parquet")
  compute_parquet(read_sql_duckdb(geo_sql(), prudence = "stingy"), path)

  inputs <- list(
    read_sql_duckdb(geo_sql(), prudence = "stingy"),
    read_parquet_duckdb(path, prudence = "stingy")
  )

  for (df in inputs) {
    out <-
      df |>
      mutate(wkt = dd$ST_AsText(geom), x = dd$ST_X(geom)) |>
      select(id, wkt, x) |>
      collect()

    expect_identical(
      out,
      tibble(
        id = c(1L, 2L, 2L, 3L),
        wkt = c("POINT (1 2)", "POINT (3 4)", "POINT (3 4)", NA),
        x = c(1, 3, 3, NA)
      )
    )

    out <-
      df |>
      filter(dd$ST_Within(geom, dd$ST_MakeEnvelope(0, 0, 2, 3))) |>
      select(id) |>
      collect()

    expect_identical(out, tibble(id = 1L))
  }
})

test_that("a GEOMETRY column converts to sf with the CRS from DuckDB", {
  skip_if_no_geometry()
  skip_on_cran()
  skip_if_not(can_load_extension("spatial"))
  skip_if_not_installed("sf")

  db_exec("INSTALL spatial")
  db_exec("LOAD spatial")

  df <- read_sql_duckdb(
    "SELECT 1 AS id, ST_SetCRS(ST_Point(1, 2), 'EPSG:4326') AS geom",
    prudence = "stingy"
  )

  crs <- df |> distinct(crs = dd$ST_CRS(geom)) |> pull()
  expect_identical(crs, "EPSG:4326")

  out <- collect(df)
  out$geom <- sf::st_as_sfc(structure(out$geom, class = "WKB"), crs = crs)
  out <- sf::st_as_sf(out)

  expect_identical(
    out,
    sf::st_as_sf(tibble(
      id = 1L,
      geom = sf::st_sfc(sf::st_point(c(1, 2)), crs = 4326)
    ))
  )
})

test_that("WKB from sf converts to a GEOMETRY column", {
  skip_if_no_geometry()
  skip_on_cran()
  skip_if_not(can_load_extension("spatial"))
  skip_if_not_installed("sf")

  db_exec("INSTALL spatial")
  db_exec("LOAD spatial")

  geometry <- sf::st_sfc(sf::st_point(c(1, 2)), sf::st_point(c(3, 4)))

  out <-
    duckdb_tibble(
      id = 1:2,
      wkb = unclass(sf::st_as_binary(geometry)),
      .prudence = "stingy"
    ) |>
    mutate(geom = dd$ST_GeomFromWKB(wkb)) |>
    mutate(type = dd$typeof(geom), wkt = dd$ST_AsText(geom)) |>
    select(id, type, wkt) |>
    collect()

  expect_identical(
    out,
    tibble(
      id = 1:2,
      type = "GEOMETRY",
      wkt = c("POINT (1 2)", "POINT (3 4)")
    )
  )
})
