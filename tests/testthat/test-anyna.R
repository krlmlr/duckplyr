test_that("summarise(anyNA()) with and without missing values", {
  df <- tibble(a = c(1, NA, 3), b = c("x", "y", "z"), c = c(NA, NA, NA))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |>
    summarise(na = anyNA(a), nb = base::anyNA(b), nc = anyNA(c)) |>
    collect()

  expect_identical(out, tibble(na = TRUE, nb = FALSE, nc = TRUE))
  expect_identical(
    out,
    df |> summarise(na = anyNA(a), nb = base::anyNA(b), nc = anyNA(c))
  )
})

test_that("anyNA() counts NaN as missing", {
  df <- tibble(g = c(1L, 1L, 2L, 2L), a = c(1, NaN, 3, 4), b = 1:4)
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |> summarise(x = anyNA(a), y = anyNA(b)) |> collect()
  expect_identical(out, tibble(x = TRUE, y = FALSE))
  expect_identical(out, df |> summarise(x = anyNA(a), y = anyNA(b)))

  out_by <- duck |> summarise(x = anyNA(a), .by = g) |> arrange(g) |> collect()
  expect_identical(out_by, tibble(g = 1:2, x = c(TRUE, FALSE)))
  expect_identical(out_by, df |> summarise(x = anyNA(a), .by = g))

  out_mutate <- duck |> mutate(x = anyNA(a)) |> arrange(b) |> collect()
  expect_identical(out_mutate$x, rep(TRUE, 4))
  expect_identical(out_mutate, df |> mutate(x = anyNA(a)))

  out_mutate_by <- duck |>
    mutate(x = anyNA(a), .by = g) |>
    arrange(b) |>
    collect()
  expect_identical(out_mutate_by$x, c(TRUE, TRUE, FALSE, FALSE))
  expect_identical(out_mutate_by, df |> mutate(x = anyNA(a), .by = g))
})

test_that("anyNA() of an expression falls back and agrees with dplyr", {
  df <- tibble(a = c(0, 1), g = 1:2)

  expect_snapshot(error = TRUE, {
    duckdb_tibble(!!!df, .prudence = "stingy") |> summarise(x = anyNA(a / a))
  })

  duck <- duckdb_tibble(!!!df)
  expect_identical(
    duck |> summarise(x = anyNA(a / a)) |> collect(),
    df |> summarise(x = anyNA(a / a))
  )
  expect_identical(
    duck |> mutate(x = anyNA(a / a), .by = g) |> collect(),
    df |> mutate(x = anyNA(a / a), .by = g)
  )
})

test_that("anyNA() of a list column falls back and agrees with dplyr", {
  df <- tibble(l = list(1L, NA_integer_, 2:3))

  expect_snapshot(error = TRUE, {
    rel_translate(expr(anyNA(l)), df)
  })

  # duckdb cannot hold list columns in lazy frames on R < 4.3
  skip_if_not(getRversion() >= "4.3")
  out <- as_duckdb_tibble(df) |> summarise(x = anyNA(l)) |> collect()
  expect_identical(out, tibble(x = TRUE))
  expect_identical(out, df |> summarise(x = anyNA(l)))
})

test_that("anyNA() for non-numeric column types", {
  df <- tibble(
    chr = c("a", NA),
    lgl = c(TRUE, NA),
    int = c(1L, NA),
    fct = factor(c("a", NA)),
    date = as.Date(c("2024-01-01", NA)),
    time = as.POSIXct(c("2024-01-01", NA), tz = "UTC"),
    full = c("a", "b")
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |>
    summarise(
      chr = anyNA(chr),
      lgl = anyNA(lgl),
      int = anyNA(int),
      fct = anyNA(fct),
      date = anyNA(date),
      time = anyNA(time),
      full = anyNA(full)
    ) |>
    collect()
  expect_identical(out, df |> summarise(across(everything(), anyNA)))
  expect_identical(unlist(out, use.names = FALSE), c(rep(TRUE, 6), FALSE))
})

test_that("grouped summarise(anyNA())", {
  df <- tibble(g = c(1L, 1L, 2L, 2L, 3L), a = c(1, 2, NA, 4, NA))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |>
    summarise(x = anyNA(a), .by = g) |>
    arrange(g) |>
    collect()

  expect_identical(out, tibble(g = 1:3, x = c(FALSE, TRUE, TRUE)))
  expect_identical(out, df |> summarise(x = anyNA(a), .by = g) |> arrange(g))
})

test_that("summarise(anyNA()) on an empty data frame", {
  df <- tibble(g = integer(), a = numeric())
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |> summarise(x = anyNA(a)) |> collect()
  expect_identical(out, tibble(x = FALSE))
  expect_identical(out, df |> summarise(x = anyNA(a)))

  out_by <- duck |> summarise(x = anyNA(a), .by = g) |> collect()
  expect_identical(out_by, tibble(g = integer(), x = logical()))
  expect_identical(out_by, df |> summarise(x = anyNA(a), .by = g))
})

test_that("mutate(anyNA())", {
  df <- tibble(g = c(1L, 1L, 2L, 2L, 3L), a = c(1, 2, NA, 4, NA), b = 1:5)
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |> mutate(x = anyNA(a), y = anyNA(b)) |> arrange(b) |> collect()
  expect_identical(out$x, rep(TRUE, 5))
  expect_identical(out$y, rep(FALSE, 5))
  expect_identical(out, df |> mutate(x = anyNA(a), y = anyNA(b)))

  out_by <- duck |> mutate(x = anyNA(a), .by = g) |> arrange(b) |> collect()
  expect_identical(out_by$x, c(FALSE, FALSE, TRUE, TRUE, TRUE))
  expect_identical(out_by, df |> mutate(x = anyNA(a), .by = g))

  out_empty <- duckdb_tibble(a = numeric(), .prudence = "stingy") |>
    mutate(x = anyNA(a)) |>
    collect()
  expect_identical(out_empty, tibble(a = numeric(), x = logical()))
})

test_that("anyNA(recursive = ) is not translated", {
  duck <- duckdb_tibble(a = c(1, NA), .prudence = "stingy")

  expect_snapshot(error = TRUE, {
    duck |> summarise(x = anyNA(a, recursive = TRUE))
  })
})

test_that("anyNA() with .data pronoun", {
  df <- tibble(a = c(1, NaN), b = c(1L, 2L))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |>
    summarise(
      x = anyNA(.data$a),
      y = anyNA(.data[["a"]]),
      z = anyNA(.data$b)
    ) |>
    collect()
  expect_identical(out, tibble(x = TRUE, y = TRUE, z = FALSE))
})

test_that("anyNA() uses the type of a column changed earlier in mutate()", {
  df <- tibble(i = 0:1)
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |> mutate(i = i / i, x = anyNA(i)) |> collect()
  expect_identical(out$x, c(TRUE, TRUE))
  expect_identical(out, df |> mutate(i = i / i, x = anyNA(i)))
})

test_that("anyNA() does not count infinite values", {
  df <- tibble(a = c(1, Inf, -Inf))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |> summarise(x = anyNA(a)) |> collect()
  expect_identical(out, tibble(x = FALSE))
  expect_identical(out, df |> summarise(x = anyNA(a)))

  out_mutate <- duck |> mutate(x = anyNA(a)) |> collect()
  expect_identical(out_mutate, df |> mutate(x = anyNA(a)))
})

test_that("anyNA() with both NA and NaN", {
  df <- tibble(g = c(1L, 1L, 2L, 2L, 3L), a = c(NA, 1, NaN, 2, 3), b = 1:5)
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |> summarise(x = anyNA(a)) |> collect()
  expect_identical(out, tibble(x = TRUE))

  out_by <- duck |> summarise(x = anyNA(a), .by = g) |> arrange(g) |> collect()
  expect_identical(out_by, tibble(g = 1:3, x = c(TRUE, TRUE, FALSE)))
  expect_identical(out_by, df |> summarise(x = anyNA(a), .by = g))

  out_mutate <- duck |> mutate(x = anyNA(a), .by = g) |> arrange(b) |> collect()
  expect_identical(out_mutate, df |> mutate(x = anyNA(a), .by = g))
})

test_that("anyNA() of a list column is refused on a stingy frame", {
  # duckdb cannot hold list columns in lazy frames on R < 4.3
  skip_if_not(getRversion() >= "4.3")

  duck <- duckdb_tibble(a = 1:3, .prudence = "stingy") |>
    mutate(l = dd$list_value(a))

  expect_snapshot(error = TRUE, {
    duck |> summarise(x = anyNA(l))
  })
})

test_that("mutate(anyNA()) for non-numeric column types", {
  df <- tibble(
    chr = c("a", NA),
    lgl = c(TRUE, NA),
    int = c(1L, NA),
    fct = factor(c("a", NA)),
    date = as.Date(c("2024-01-01", NA)),
    time = as.POSIXct(c("2024-01-01", NA), tz = "UTC"),
    full = c("a", "b")
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |>
    mutate(
      n_chr = anyNA(chr),
      n_lgl = anyNA(lgl),
      n_int = anyNA(int),
      n_fct = anyNA(fct),
      n_date = anyNA(date),
      n_time = anyNA(time),
      n_full = anyNA(full)
    ) |>
    collect()
  expect_identical(
    out,
    df |> mutate(across(everything(), anyNA, .names = "n_{.col}"))
  )
  expect_identical(out$n_time, c(TRUE, TRUE))
  expect_identical(out$n_full, c(FALSE, FALSE))
})
