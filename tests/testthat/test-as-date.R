# as.Date() is not translated: these tests pin the fallback.
# The expected values are computed with base R on plain vectors, outside of a verb.

test_that("as.Date() is not translated", {
  data <- data.frame(
    d = Sys.Date(),
    s = "2024-01-01",
    n = 19000,
    p = as.POSIXct("2024-01-01 10:00:00", tz = "UTC")
  )

  msg <- "Can't translate function"
  expect_error(rel_translate(quo(as.Date(d)), data), msg)
  expect_error(rel_translate(quo(as.Date(s)), data), msg)
  expect_error(rel_translate(quo(as.Date(n)), data), msg)
  expect_error(rel_translate(quo(as.Date(p)), data), msg)
  expect_error(rel_translate(quo(base::as.Date(d)), data), msg)
  expect_error(rel_translate(quo(as.Date(s, format = "%Y-%m-%d")), data), msg)
  expect_error(rel_translate(quo(as.Date("2024-01-01")), data), msg)
})

test_that("as.Date() on a Date column falls back", {
  d <- as.Date(c("2024-02-29", NA, "1969-12-31", "0001-01-01"))
  e <- as.Date(c("2024-03-01", "2024-01-01", NA, "0001-01-01"))

  expect_error(
    duckdb_tibble(d = d, .prudence = "stingy") |> mutate(r = as.Date(d)),
    "cannot be carried out by DuckDB"
  )

  df <- duckdb_tibble(d = d, e = e)
  expect_identical(
    df |> mutate(r = as.Date(d)) |> collect(),
    tibble::tibble(d = d, e = e, r = d)
  )
  expect_identical(
    df |> mutate(r = as.Date(d) - e) |> collect(),
    tibble::tibble(d = d, e = e, r = d - e)
  )
  expect_identical(
    df |> filter(as.Date(d) == e) |> collect(),
    tibble::tibble(d = d[4], e = e[4])
  )
  expect_identical(
    df |>
      summarise(
        lo = min(as.Date(d), na.rm = TRUE),
        avg = mean(as.Date(e), na.rm = TRUE)
      ) |>
      collect(),
    tibble::tibble(lo = min(d, na.rm = TRUE), avg = mean(e, na.rm = TRUE))
  )
})

test_that("as.Date() on a character column falls back", {
  s <- c("2024-01-01", NA, "2024/01/02", "foo", "", "2024-01-01abc", "2024-1-5")
  g <- c(1L, 1L, 2L, 2L, 3L, 3L, 3L)

  expect_error(
    duckdb_tibble(s = s, .prudence = "stingy") |> mutate(r = as.Date(s)),
    "cannot be carried out by DuckDB"
  )

  df <- duckdb_tibble(s = s, g = g)
  expect_identical(
    df |> mutate(r = as.Date(s)) |> collect(),
    tibble::tibble(
      s = s,
      g = g,
      r = as.Date(c("2024-01-01", NA, NA, NA, NA, "2024-01-01", "2024-01-05"))
    )
  )
  # The format is chosen from the first non-missing element of each group
  expect_identical(
    df |> mutate(r = as.Date(s), .by = g) |> collect(),
    tibble::tibble(
      s = s,
      g = g,
      r = as.Date(c(
        "2024-01-01",
        NA,
        "2024-01-02",
        NA,
        NA,
        "2024-01-01",
        "2024-01-05"
      ))
    )
  )
  # Base R fails if the first non-missing element matches no format
  expect_error(
    duckdb_tibble(s = c("foo", "2024-01-01")) |>
      mutate(r = as.Date(s)) |>
      collect(),
    "standard unambiguous format"
  )
  expect_identical(
    df |> mutate(r = as.Date(s, format = "%Y/%m/%d")) |> collect(),
    tibble::tibble(
      s = s,
      g = g,
      r = as.Date(c(NA, NA, "2024-01-02", NA, NA, NA, NA))
    )
  )
})

test_that("as.Date() on numeric and POSIXct columns falls back", {
  n <- c(19000, 19000.7, -1.5, NA)
  i <- c(19000L, -1L, 0L, NA)
  p <- as.POSIXct(
    c(
      "2024-01-01 23:59:59.9",
      "1969-12-31 23:59:59",
      "1960-06-15 12:00:01",
      NA
    ),
    tz = "UTC"
  )

  stingy <- duckdb_tibble(n = n, i = i, p = p, .prudence = "stingy")
  expect_error(
    stingy |> mutate(r = as.Date(n)),
    "cannot be carried out by DuckDB"
  )
  expect_error(
    stingy |> mutate(r = as.Date(i)),
    "cannot be carried out by DuckDB"
  )
  expect_error(
    stingy |> mutate(r = as.Date(p)),
    "cannot be carried out by DuckDB"
  )

  df <- duckdb_tibble(n = n, i = i, p = p)
  expect_identical(
    df |> transmute(r = as.Date(p)) |> collect(),
    tibble::tibble(r = as.Date(c("2024-01-01", "1969-12-31", "1960-06-15", NA)))
  )
  expect_identical(
    df |> transmute(r = as.Date(p, tz = "Asia/Tokyo")) |> collect(),
    tibble::tibble(r = as.Date(c("2024-01-02", "1970-01-01", "1960-06-15", NA)))
  )
})

test_that("as.Date() on numeric columns returns the values of base R", {
  # Before R 4.3, as.Date() needs `origin` for numeric input
  skip_if(getRversion() < "4.3.0")

  n <- c(19000, 19000.7, -1.5, NA)
  i <- c(19000L, -1L, 0L, NA)
  df <- duckdb_tibble(n = n, i = i)

  expect_identical(
    df |> transmute(r = as.Date(n)) |> collect(),
    tibble::tibble(r = structure(n, class = "Date"))
  )
  expect_identical(
    df |> transmute(r = as.Date(i)) |> collect(),
    tibble::tibble(r = structure(i, class = "Date"))
  )
})

test_that("a string is parsed in DuckDB through dd$, with DuckDB's rules", {
  s <- c("2025-01-11", "2025-01-11 or so", "foo", NA)

  out <- duckdb_tibble(s = s, .prudence = "stingy") |>
    mutate(
      time = dd$try_strptime(s, "%Y-%m-%d"),
      date = dd$make_date(dd$year(time), dd$month(time), dd$day(time))
    ) |>
    collect()

  expect_identical(
    out,
    tibble::tibble(
      s = s,
      time = as.POSIXct(c("2025-01-11", NA, NA, NA), tz = "UTC"),
      date = as.Date(c("2025-01-11", NA, NA, NA))
    )
  )
  # Base R ignores the trailing characters
  expect_identical(
    as.Date(s, format = "%Y-%m-%d"),
    as.Date(c("2025-01-11", "2025-01-11", NA, NA))
  )
})

test_that("a constant date is injected with !!", {
  d <- as.Date(c("2025-01-11", "2025-01-12", NA))

  expect_identical(
    duckdb_tibble(d = d, .prudence = "stingy") |>
      filter(d > !!as.Date("2025-01-11")) |>
      collect(),
    tibble::tibble(d = d[2])
  )
})
