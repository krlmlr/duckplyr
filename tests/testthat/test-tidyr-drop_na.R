test_that("drop_na() on a stingy frame is identical to tidyr for all supported types", {
  skip_if_not_installed("tidyr")

  df <- tibble(
    lgl = c(TRUE, NA, FALSE, TRUE, TRUE, TRUE, TRUE, TRUE),
    int = c(1L, 2L, NA, 4L, 5L, 6L, 7L, 7L),
    dbl = c(1.5, 2.5, 3.5, NA, NaN, Inf, -Inf, -Inf),
    chr = c("a", "b", "c", "d", "e", NA, "", ""),
    fct = factor(
      c("u", "v", "u", "v", "u", "v", NA, NA),
      levels = c("v", "u", "w")
    )
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(collect(tidyr::drop_na(duck)), tidyr::drop_na(df))
  for (col in names(df)) {
    expect_identical(
      collect(tidyr::drop_na(duck, all_of(col))),
      tidyr::drop_na(df, all_of(col))
    )
  }
})

test_that("drop_na() treats NaN as missing and keeps infinite values", {
  skip_if_not_installed("tidyr")

  df <- tibble(id = 1:5, x = c(NaN, Inf, NA, -Inf, 0))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- collect(tidyr::drop_na(duck))
  expect_identical(out, tidyr::drop_na(df))
  expect_identical(out$id, c(2L, 4L, 5L))
})

test_that("drop_na() keeps the row order, duplicated rows and the column order", {
  skip_if_not_installed("tidyr")

  df <- tibble(
    b = c(3, 1, NA, 3, 2, 1, NA, 3),
    a = c("z", "y", "x", "z", NA, "y", "x", "z")
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- collect(tidyr::drop_na(duck))
  expect_identical(out, tidyr::drop_na(df))
  expect_identical(out$b, c(3, 1, 3, 1, 3))

  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")
  expect_identical(collect(tidyr::drop_na(duck)), tidyr::drop_na(df))
})

test_that("drop_na() selects columns like tidyr", {
  skip_if_not_installed("tidyr")

  df <- tibble(
    x = c(1L, NA, 3L, NA),
    y = c("a", "b", NA, NA),
    z = c(NA, 1, 2, 3)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(collect(tidyr::drop_na(duck, x)), tidyr::drop_na(df, x))
  expect_identical(
    collect(tidyr::drop_na(duck, x, y)),
    tidyr::drop_na(df, x, y)
  )
  expect_identical(
    collect(tidyr::drop_na(duck, c(z, x))),
    tidyr::drop_na(df, c(z, x))
  )
  expect_identical(collect(tidyr::drop_na(duck, -z)), tidyr::drop_na(df, -z))
  expect_identical(collect(tidyr::drop_na(duck, x:y)), tidyr::drop_na(df, x:y))
  expect_identical(
    collect(tidyr::drop_na(duck, starts_with("y"))),
    tidyr::drop_na(df, starts_with("y"))
  )
  expect_identical(collect(tidyr::drop_na(duck, 2)), tidyr::drop_na(df, 2))
})

test_that("drop_na() with an empty selection keeps all rows", {
  skip_if_not_installed("tidyr")

  df <- tibble(x = c(1L, NA), y = c(NA, "b"))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(
    collect(tidyr::drop_na(duck, any_of("nope"))),
    tidyr::drop_na(df, any_of("nope"))
  )
})

test_that("drop_na() works with empty input and with all rows dropped", {
  skip_if_not_installed("tidyr")

  df <- tibble(
    x = integer(),
    y = character(),
    z = double(),
    f = factor(character())
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")
  expect_identical(collect(tidyr::drop_na(duck)), tidyr::drop_na(df))
  expect_identical(collect(tidyr::drop_na(duck, z)), tidyr::drop_na(df, z))

  df <- tibble(x = c(NA, 1L), y = c("a", NA))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")
  expect_identical(collect(tidyr::drop_na(duck)), tidyr::drop_na(df))
})

test_that("drop_na() returns a duckplyr frame of the same prudence without materializing", {
  skip_if_not_installed("tidyr")

  duck <- duckdb_tibble(x = c(1, NA), .prudence = "stingy")
  out <- tidyr::drop_na(duck)

  expect_s3_class(out, "duckplyr_df")
  expect_error(nrow(out), "Materialization is disabled")
  expect_identical(collect(out), tibble(x = 1))

  lavish <- tidyr::drop_na(duckdb_tibble(x = c(1, NA), .prudence = "lavish"))
  expect_s3_class(lavish, "duckplyr_df")
  expect_identical(nrow(lavish), 1L)
})

test_that("drop_na() falls back for classed columns that are inspected", {
  skip_if_not_installed("tidyr")

  df <- tibble(
    x = c(1L, NA, 3L),
    date = as.Date(c("2024-01-01", "2024-01-02", NA)),
    time = as.POSIXct(c(NA, 1, 2), tz = "UTC")
  )

  stingy <- duckdb_tibble(!!!df, .prudence = "stingy")
  expect_error(tidyr::drop_na(stingy), "only implemented for bare")
  expect_error(tidyr::drop_na(stingy, date), "only implemented for bare")
  expect_error(tidyr::drop_na(stingy, time), "only implemented for bare")
  # Classed columns that are not inspected do not matter.
  expect_identical(collect(tidyr::drop_na(stingy, x)), tidyr::drop_na(df, x))

  lavish <- duckdb_tibble(!!!df, .prudence = "lavish")
  expect_identical(as_tibble(tidyr::drop_na(lavish)), tidyr::drop_na(df))
  expect_identical(
    as_tibble(tidyr::drop_na(lavish, date)),
    tidyr::drop_na(df, date)
  )
  expect_identical(
    as_tibble(tidyr::drop_na(lavish, time)),
    tidyr::drop_na(df, time)
  )
})

test_that("drop_na() falls back when fallback is forced", {
  skip_if_not_installed("tidyr")

  withr::local_envvar(DUCKPLYR_FALLBACK_FORCE = "TRUE")

  df <- tibble(x = c(1, NaN, NA), y = c("a", "b", NA))

  expect_error(
    tidyr::drop_na(duckdb_tibble(!!!df, .prudence = "stingy")),
    "cannot be carried out by DuckDB"
  )
  expect_identical(
    as_tibble(tidyr::drop_na(duckdb_tibble(!!!df, .prudence = "lavish"))),
    tidyr::drop_na(df)
  )
})

test_that("drop_na() raises the same selection errors as tidyr", {
  skip_if_not_installed("tidyr")

  df <- tibble(x = c(1L, NA))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(
    conditionMessage(expect_error(tidyr::drop_na(duck, nope))),
    conditionMessage(expect_error(tidyr::drop_na(df, nope)))
  )
  expect_identical(
    conditionMessage(expect_error(tidyr::drop_na(duck, y = x))),
    conditionMessage(expect_error(tidyr::drop_na(df, y = x)))
  )
})

test_that("drop_na() on grouped or rowwise input is handled by tidyr", {
  skip_if_not_installed("tidyr")

  df <- tibble(g = c(1L, 1L, 2L), x = c(1, NA, NaN))
  duck <- duckdb_tibble(!!!df, .prudence = "lavish")

  expect_identical(
    tidyr::drop_na(group_by(duck, g)),
    tidyr::drop_na(group_by(df, g))
  )
  expect_identical(
    tidyr::drop_na(rowwise(duck, g)),
    tidyr::drop_na(rowwise(df, g))
  )
})

test_that("drop_na() falls back for list, difftime and struct columns that are inspected", {
  skip_if_not_installed("tidyr")

  df <- tibble(
    x = c(1L, NA, 3L),
    lst = list(1, NULL, 3),
    dur = as.difftime(c(1, NA, 3), units = "secs")
  )

  stingy <- duckdb_tibble(!!!df, .prudence = "stingy")
  expect_error(tidyr::drop_na(stingy), "only implemented for bare")
  expect_error(tidyr::drop_na(stingy, lst), "only implemented for bare")
  expect_error(tidyr::drop_na(stingy, dur), "only implemented for bare")
  expect_identical(collect(tidyr::drop_na(stingy, x)), tidyr::drop_na(df, x))

  lavish <- duckdb_tibble(!!!df, .prudence = "lavish")
  expect_identical(as_tibble(tidyr::drop_na(lavish)), tidyr::drop_na(df))
  expect_identical(
    as_tibble(tidyr::drop_na(lavish, lst)),
    tidyr::drop_na(df, lst)
  )
  expect_identical(
    as_tibble(tidyr::drop_na(lavish, dur)),
    tidyr::drop_na(df, dur)
  )

  struct <- read_sql_duckdb(
    "SELECT * FROM (VALUES (1, {'a': 1}), (NULL, {'a': 2}), (3, NULL)) t(x, s)",
    prudence = "stingy"
  )
  expect_error(tidyr::drop_na(struct), "only implemented for bare")
  expect_error(tidyr::drop_na(struct, s), "only implemented for bare")
  expect_identical(nrow(collect(tidyr::drop_na(struct, x))), 2L)
})

test_that("drop_na() with where() selects by type without materializing", {
  skip_if_not_installed("tidyr")

  df <- tibble(x = c(1L, NA, 3L), y = c("a", "b", NA), z = c(NaN, 1, 2))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(
    collect(tidyr::drop_na(duck, where(is.numeric))),
    tidyr::drop_na(df, where(is.numeric))
  )
  expect_identical(
    collect(tidyr::drop_na(duck, where(is.character))),
    tidyr::drop_na(df, where(is.character))
  )
  # A predicate that reads values materializes, as in `select()`.
  expect_error(
    tidyr::drop_na(duck, where(~ anyNA(.x))),
    "Materialization is disabled"
  )
  expect_error(
    select(duck, where(~ anyNA(.x))),
    "Materialization is disabled"
  )
})
