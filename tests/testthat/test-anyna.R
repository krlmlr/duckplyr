test_that("summarise(anyNA()) with and without missing values", {
  df <- data.frame(a = c(1, NA, 3), b = c("x", "y", "z"), c = c(NA, NA, NA))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- duck |>
    summarise(
      na = anyNA(a),
      nb = anyNA(b),
      nc = anyNA(c),
      nd = base::anyNA(a + 1)
    )

  expect_identical(
    collect(out),
    tibble(na = TRUE, nb = FALSE, nc = TRUE, nd = TRUE)
  )
  expect_identical(
    collect(out),
    as_tibble(df) |>
      summarise(
        na = anyNA(a),
        nb = anyNA(b),
        nc = anyNA(c),
        nd = base::anyNA(a + 1)
      )
  )
})

test_that("summarise(anyNA()) agrees with any(is.na())", {
  duck <- duckdb_tibble(a = c(1, NA, 3), g = c(1, 2, 2), .prudence = "stingy")

  expect_identical(
    duck |> summarise(x = anyNA(a), .by = g) |> arrange(g) |> collect(),
    duck |> summarise(x = any(is.na(a)), .by = g) |> arrange(g) |> collect()
  )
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
