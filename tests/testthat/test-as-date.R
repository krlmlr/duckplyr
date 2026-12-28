test_that("as.Date() on a Date column matches dplyr in mutate()", {
  data <- tibble::tibble(
    d = as.Date(c("2024-02-29", NA, "1969-12-31", "0001-01-01", "9999-12-31")),
    g = c(1L, 1L, 2L, 2L, 3L)
  )
  df <- as_duckdb_tibble(data, prudence = "stingy")

  expect_identical(
    df |> mutate(r = as.Date(d)) |> collect(),
    data |> dplyr::mutate(r = as.Date(d))
  )
  expect_identical(
    df |> mutate(r = base::as.Date(x = d)) |> collect(),
    data |> dplyr::mutate(r = base::as.Date(x = d))
  )
  expect_identical(
    df |> mutate(d = as.Date(d)) |> collect(),
    data |> dplyr::mutate(d = as.Date(d))
  )
  expect_identical(
    df |> mutate(r = as.Date(d), .by = g) |> collect(),
    data |> dplyr::mutate(r = as.Date(d), .by = g)
  )
  expect_identical(
    df |> mutate(r = lag(as.Date(d))) |> collect(),
    data |> dplyr::mutate(r = dplyr::lag(as.Date(d)))
  )
  expect_identical(
    df |> mutate(across(d, as.Date, .names = "{.col}_r")) |> collect(),
    data |> dplyr::mutate(dplyr::across(d, as.Date, .names = "{.col}_r"))
  )
})

test_that("as.Date() on a Date column matches dplyr for zero rows and all NA", {
  empty <- tibble::tibble(d = as.Date(character()))
  expect_identical(
    as_duckdb_tibble(empty, prudence = "stingy") |>
      mutate(r = as.Date(d)) |>
      collect(),
    empty |> dplyr::mutate(r = as.Date(d))
  )

  all_na <- tibble::tibble(d = as.Date(c(NA, NA)))
  expect_identical(
    as_duckdb_tibble(all_na, prudence = "stingy") |>
      mutate(r = as.Date(d)) |>
      collect(),
    all_na |> dplyr::mutate(r = as.Date(d))
  )
})

test_that("as.Date() on a Date column matches dplyr in filter() and summarise()", {
  data <- tibble::tibble(
    d = as.Date(c("2024-02-29", NA, "1969-12-31", "0001-01-01", "9999-12-31")),
    e = as.Date(c("2024-02-29", "2024-01-01", NA, "1970-01-01", "2000-01-01")),
    g = c(1L, 1L, 2L, 2L, 3L)
  )
  df <- as_duckdb_tibble(data, prudence = "stingy")

  expect_identical(
    df |> filter(as.Date(d) == e) |> collect(),
    data |> dplyr::filter(as.Date(d) == e)
  )
  expect_identical(
    df |> filter(as.Date(d) > as.Date(e)) |> collect(),
    data |> dplyr::filter(as.Date(d) > as.Date(e))
  )
  expect_identical(
    df |>
      summarise(lo = min(as.Date(d), na.rm = TRUE), hi = max(as.Date(d))) |>
      collect(),
    data |>
      dplyr::summarise(lo = min(as.Date(d), na.rm = TRUE), hi = max(as.Date(d)))
  )
  expect_identical(
    df |>
      summarise(hi = max(as.Date(d), na.rm = TRUE), .by = g) |>
      arrange(g) |>
      collect(),
    data |>
      dplyr::summarise(hi = max(as.Date(d), na.rm = TRUE), .by = g) |>
      dplyr::arrange(g)
  )
})

test_that("as.Date() sees the class of a column redefined in an earlier step", {
  data <- tibble::tibble(d = as.Date(c("2024-02-29", NA)))
  df <- as_duckdb_tibble(data, prudence = "stingy")

  # `d` is a character column by the time `as.Date()` is translated
  expect_error(
    df |> mutate(d = strftime(d, "%Y-%m-%d"), r = as.Date(d)),
    "cannot be carried out by DuckDB"
  )
  expect_identical(
    as_duckdb_tibble(data) |>
      mutate(d = strftime(d, "%Y-%m-%d"), r = as.Date(d)) |>
      collect(),
    data |> dplyr::mutate(d = strftime(d, "%Y-%m-%d"), r = as.Date(d))
  )
})

test_that("as.Date() is translated to a reference to the column", {
  expect_identical(
    rel_translate(quo(as.Date(d)), data.frame(d = Sys.Date())),
    rel_translate(quo(d), data.frame(d = Sys.Date()))
  )
})

test_that("as.Date() with other arguments is not translated", {
  data <- data.frame(d = Sys.Date(), s = "2024-01-01")

  expect_error(
    rel_translate(quo(as.Date(s, format = "%Y-%m-%d")), data),
    "as.Date(format = )",
    fixed = TRUE
  )
  expect_error(
    rel_translate(quo(as.Date(s, tryFormats = "%Y-%m-%d")), data),
    "as.Date(tryFormats = )",
    fixed = TRUE
  )
  expect_error(
    rel_translate(quo(as.Date(d, tz = "UTC")), data),
    "as.Date(tz = )",
    fixed = TRUE
  )
  expect_error(
    rel_translate(quo(as.Date(d, origin = "1970-01-01")), data),
    "as.Date(origin = )",
    fixed = TRUE
  )
  expect_error(
    rel_translate(quo(as.Date(d, optional = TRUE)), data),
    "as.Date(optional = )",
    fixed = TRUE
  )
  expect_error(
    rel_translate(quo(as.Date(s, "%Y-%m-%d")), data),
    "more than one unnamed argument"
  )
})

test_that("as.Date() on anything but a Date column is not translated", {
  data <- data.frame(
    d = Sys.Date(),
    s = "2024-01-01",
    n = 19000,
    i = 19000L,
    l = NA,
    p = as.POSIXct("2024-01-01 10:00:00", tz = "UTC")
  )
  not_a_date <- "s"

  msg <- "only supported for a <Date> column"
  expect_error(rel_translate(quo(as.Date(s)), data), msg)
  expect_error(rel_translate(quo(as.Date(n)), data), msg)
  expect_error(rel_translate(quo(as.Date(i)), data), msg)
  expect_error(rel_translate(quo(as.Date(l)), data), msg)
  expect_error(rel_translate(quo(as.Date(p)), data), msg)
  expect_error(rel_translate(quo(as.Date("2024-01-01")), data), msg)
  expect_error(rel_translate(quo(as.Date(19000)), data), msg)
  expect_error(rel_translate(quo(as.Date(NA)), data), msg)
  expect_error(rel_translate(quo(as.Date(not_a_date)), data), msg)
  expect_error(rel_translate(quo(as.Date(.data$d)), data), msg)
  expect_error(rel_translate(quo(as.Date((d))), data), msg)
  expect_error(rel_translate(quo(as.Date(as.Date(d))), data), msg)
  expect_error(rel_translate(quo(as.Date()), data), msg)
})

test_that("as.Date() on a character column falls back and matches dplyr", {
  data <- tibble::tibble(
    s = c(
      "2024-01-01",
      NA,
      "2024/01/02",
      "foo",
      "",
      "2024-01-01abc",
      "2024-1-5"
    ),
    g = c(1L, 1L, 2L, 2L, 3L, 3L, 3L)
  )

  expect_error(
    as_duckdb_tibble(data, prudence = "stingy") |> mutate(r = as.Date(s)),
    "cannot be carried out by DuckDB"
  )
  expect_error(
    as_duckdb_tibble(data, prudence = "stingy") |>
      mutate(r = as.Date(s, format = "%Y-%m-%d")),
    "cannot be carried out by DuckDB"
  )

  df <- as_duckdb_tibble(data)
  expect_identical(
    df |> mutate(r = as.Date(s)) |> collect(),
    data |> dplyr::mutate(r = as.Date(s))
  )
  # The format is chosen from the first non-missing element of each group
  expect_identical(
    df |> mutate(r = as.Date(s), .by = g) |> collect(),
    data |> dplyr::mutate(r = as.Date(s), .by = g)
  )
  expect_identical(
    df |> mutate(r = as.Date(s, format = "%Y/%m/%d")) |> collect(),
    data |> dplyr::mutate(r = as.Date(s, format = "%Y/%m/%d"))
  )
  expect_identical(
    df |>
      mutate(r = as.Date(s, tryFormats = c("%Y/%m/%d", "%Y-%m-%d"))) |>
      collect(),
    data |>
      dplyr::mutate(r = as.Date(s, tryFormats = c("%Y/%m/%d", "%Y-%m-%d")))
  )
  expect_identical(
    df |> filter(as.Date(s) >= as.Date("2024-01-01")) |> collect(),
    data |> dplyr::filter(as.Date(s) >= as.Date("2024-01-01"))
  )
})

test_that("as.Date() on numeric, logical and POSIXct columns falls back and matches dplyr", {
  data <- tibble::tibble(
    n = c(19000, 19000.7, -1.5, NA),
    i = c(19000L, -1L, 0L, NA),
    l = c(NA, NA, NA, NA),
    p = as.POSIXct(
      c(
        "2024-01-01 23:59:59.9",
        "1969-12-31 23:59:59",
        "1960-06-15 12:00:01",
        NA
      ),
      tz = "UTC"
    )
  )
  stingy <- as_duckdb_tibble(data, prudence = "stingy")
  df <- as_duckdb_tibble(data)

  expect_error(
    stingy |> mutate(r = as.Date(n)),
    "cannot be carried out by DuckDB"
  )
  expect_error(
    stingy |> mutate(r = as.Date(i)),
    "cannot be carried out by DuckDB"
  )
  expect_error(
    stingy |> mutate(r = as.Date(l)),
    "cannot be carried out by DuckDB"
  )
  expect_error(
    stingy |> mutate(r = as.Date(p)),
    "cannot be carried out by DuckDB"
  )
  expect_error(
    stingy |> mutate(r = as.Date("2024-01-01")),
    "cannot be carried out by DuckDB"
  )

  expect_identical(
    df |> mutate(r = as.Date(n)) |> collect(),
    data |> dplyr::mutate(r = as.Date(n))
  )
  expect_identical(
    df |> mutate(r = as.Date(i)) |> collect(),
    data |> dplyr::mutate(r = as.Date(i))
  )
  expect_identical(
    df |> mutate(r = as.Date(l)) |> collect(),
    data |> dplyr::mutate(r = as.Date(l))
  )
  expect_identical(
    df |> mutate(r = as.Date(p)) |> collect(),
    data |> dplyr::mutate(r = as.Date(p))
  )
  expect_identical(
    df |> mutate(r = as.Date(p, tz = "Asia/Tokyo")) |> collect(),
    data |> dplyr::mutate(r = as.Date(p, tz = "Asia/Tokyo"))
  )
  expect_identical(
    df |> mutate(r = as.Date("2024-01-01")) |> collect(),
    data |> dplyr::mutate(r = as.Date("2024-01-01"))
  )
})

test_that("a user-defined as.Date() is not translated", {
  data <- tibble::tibble(d = as.Date(c("2024-02-29", NA)))
  as.Date <- function(x) "mine"

  expect_error(
    as_duckdb_tibble(data, prudence = "stingy") |> mutate(r = as.Date(d)),
    "cannot be carried out by DuckDB"
  )
  expect_identical(
    as_duckdb_tibble(data) |> mutate(r = as.Date(d)) |> collect(),
    data |> dplyr::mutate(r = as.Date(d))
  )
})
