test_that("add_count() counts by columns of several types, with missing values in the keys", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(
    int = c(1L, 1L, 2L, NA, NA, 3L, 1L),
    dbl = c(1.5, 1.5, NaN, NA, NA, Inf, -0),
    chr = c("a", "a", NA, NA, "b", "", "a"),
    lgl = c(TRUE, NA, NA, FALSE, TRUE, TRUE, TRUE),
    date = as.Date(c(
      "2024-01-01",
      NA,
      NA,
      "2024-01-02",
      "2024-01-01",
      "2024-01-01",
      NA
    )),
    fct = factor(c("x", "y", NA, "x", "x", NA, "y"), levels = c("z", "y", "x")),
    val = 7:1
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(collect(add_count(duck, int)), dplyr::add_count(df, int))
  expect_identical(collect(add_count(duck, dbl)), dplyr::add_count(df, dbl))
  expect_identical(collect(add_count(duck, chr)), dplyr::add_count(df, chr))
  expect_identical(collect(add_count(duck, lgl)), dplyr::add_count(df, lgl))
  expect_identical(collect(add_count(duck, date)), dplyr::add_count(df, date))
  expect_identical(collect(add_count(duck, fct)), dplyr::add_count(df, fct))
  expect_identical(
    collect(add_count(duck, int, chr)),
    dplyr::add_count(df, int, chr)
  )
  expect_identical(
    collect(add_count(duck, lgl, fct, date)),
    dplyr::add_count(df, lgl, fct, date)
  )
  # A repeated column
  expect_identical(
    collect(add_count(duck, int, int)),
    dplyr::add_count(df, int, int)
  )
  # All columns
  expect_identical(
    collect(add_count(duck, int, dbl, chr, lgl, date, fct, val)),
    dplyr::add_count(df, int, dbl, chr, lgl, date, fct, val)
  )
})

test_that("add_count() returns a duckplyr frame with an integer count as last column", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(g = c(2L, 1L, 2L), x = c("a", "b", "c"))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  out <- add_count(duck, g)
  expect_s3_class(out, "duckplyr_df")
  expect_identical(names(out), c("g", "x", "n"))

  out <- collect(out)
  expect_identical(out$n, c(2L, 1L, 2L))
  expect_identical(out, dplyr::add_count(df, g))
})

test_that("add_count() without columns counts all rows", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(g = c(2L, 1L, NA), x = c("a", "b", "c"))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(collect(add_count(duck)), dplyr::add_count(df))
  expect_identical(
    collect(add_count(duck, sort = TRUE)),
    dplyr::add_count(df, sort = TRUE)
  )
})

test_that("add_count() works with duplicated rows", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(
    g = c(1L, 1L, 2L, 1L, 2L, NA, NA),
    x = c("a", "a", "b", "a", "b", NA, NA)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(collect(add_count(duck, g)), dplyr::add_count(df, g))
  expect_identical(collect(add_count(duck, g, x)), dplyr::add_count(df, g, x))
  expect_identical(
    collect(add_count(duck, x, sort = TRUE)),
    dplyr::add_count(df, x, sort = TRUE)
  )
})

test_that("add_count() works with empty input", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(g = integer(), x = character())
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(collect(add_count(duck)), dplyr::add_count(df))
  expect_identical(collect(add_count(duck, g)), dplyr::add_count(df, g))
  expect_identical(
    collect(add_count(duck, g, x, sort = TRUE)),
    dplyr::add_count(df, g, x, sort = TRUE)
  )
  expect_identical(
    collect(add_count(duck, g, name = "x")),
    dplyr::add_count(df, g, name = "x")
  )
})

test_that("add_count() picks the name like dplyr and informs once", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(g = c(1L, 1L, 2L), n = c(3, 2, 1))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_no_message(
    out <- add_count(duckdb_tibble(g = 1L, .prudence = "stingy"), g)
  )
  expect_identical(names(out), c("g", "n"))

  expect_snapshot({
    out <- add_count(duck, g)
  })
  expect_identical(collect(out), suppressMessages(dplyr::add_count(df, g)))

  df <- tibble::tibble(g = c(1L, 1L, 2L), nn = 1:3, n = c(3, 2, 1))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")
  expect_snapshot({
    out <- add_count(duck, g)
  })
  expect_identical(names(out), c("g", "nn", "n", "nnn"))
  expect_identical(collect(out), suppressMessages(dplyr::add_count(df, g)))
})

test_that("add_count() with `name`, also for an existing column", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(
    g = c(1L, 1L, 2L, NA),
    n = c(3, 2, 1, 0),
    x = c("a", "b", "c", "d")
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_no_message(out <- add_count(duck, g, name = "count"))
  expect_identical(collect(out), dplyr::add_count(df, g, name = "count"))

  # Overwritten in place, without a message
  expect_no_message(out <- add_count(duck, g, name = "n"))
  expect_identical(names(out), c("g", "n", "x"))
  expect_identical(collect(out), dplyr::add_count(df, g, name = "n"))

  expect_identical(
    collect(add_count(duck, g, name = "n", sort = TRUE)),
    dplyr::add_count(df, g, name = "n", sort = TRUE)
  )
  expect_identical(
    collect(add_count(duck, name = "x")),
    dplyr::add_count(df, name = "x")
  )
})

test_that("add_count() keeps the order of the rows of a larger input", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  withr::local_seed(20240607)
  n <- 200000
  df <- tibble::tibble(
    a = sample(c(1:50, NA), n, replace = TRUE),
    b = sample(c(letters[1:5], NA), n, replace = TRUE),
    id = seq_len(n)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(collect(add_count(duck, a, b)), dplyr::add_count(df, a, b))
  expect_identical(collect(add_count(duck, a)), dplyr::add_count(df, a))
  expect_identical(collect(add_count(duck)), dplyr::add_count(df))
})

test_that("add_count(sort = TRUE) orders the ties like dplyr", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  withr::local_seed(20240608)
  n <- 200000
  df <- tibble::tibble(
    # Many groups of the same size
    a = sample(rep(c(1:400, NA), length.out = n)),
    b = sample(c("x", "y", NA), n, replace = TRUE, prob = c(0.6, 0.3, 0.1)),
    id = seq_len(n)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(
    collect(add_count(duck, a, sort = TRUE)),
    dplyr::add_count(df, a, sort = TRUE)
  )
  expect_identical(
    collect(add_count(duck, b, sort = TRUE)),
    dplyr::add_count(df, b, sort = TRUE)
  )
  expect_identical(
    collect(add_count(duck, a, b, sort = TRUE)),
    dplyr::add_count(df, a, b, sort = TRUE)
  )
  expect_identical(
    collect(add_count(duck, a, sort = TRUE, name = "id")),
    dplyr::add_count(df, a, sort = TRUE, name = "id")
  )
})

test_that("add_count() falls back for `wt`", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(
    g = c(1L, 1L, 2L, NA, NA, 3L),
    int = c(1L, NA, NA, 2L, 3L, NA),
    dbl = c(1.5, NA, NA, NaN, 2, NA),
    big = rep(.Machine$integer.max, 6)
  )
  stingy <- duckdb_tibble(!!!df, .prudence = "stingy")
  duck <- duckdb_tibble(!!!df)

  expect_snapshot(error = TRUE, {
    add_count(stingy, g, wt = int)
  })
  expect_error(add_count(stingy, g, wt = dbl))

  expect_identical(
    collect(add_count(duck, g, wt = int)),
    dplyr::add_count(df, g, wt = int)
  )
  expect_type(add_count(duck, g, wt = int)$n, "integer")
  expect_identical(
    collect(add_count(duck, g, wt = dbl)),
    dplyr::add_count(df, g, wt = dbl)
  )
  expect_type(add_count(duck, g, wt = dbl)$n, "double")
  expect_identical(
    collect(add_count(duck, wt = int + 1)),
    dplyr::add_count(df, wt = int + 1)
  )
  expect_identical(
    collect(add_count(duck, g, wt = dbl, sort = TRUE, name = "total")),
    dplyr::add_count(df, g, wt = dbl, sort = TRUE, name = "total")
  )

  # Integer overflow: `NA` with a warning or a double, depending on the version of R
  expect_identical(
    suppressWarnings(collect(add_count(duck, g, wt = big))),
    suppressWarnings(dplyr::add_count(df, g, wt = big))
  )
})

test_that("add_count() falls back for expressions, renaming and unknown columns in `...`", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(g = c(1L, 1L, 2L, NA), x = c("a", "b", "c", "d"))
  stingy <- duckdb_tibble(!!!df, .prudence = "stingy")
  duck <- duckdb_tibble(!!!df)

  expect_snapshot(error = TRUE, {
    add_count(stingy, g + 1L)
  })
  expect_error(add_count(stingy, h = g))
  expect_error(add_count(stingy, .data$g))
  expect_error(add_count(stingy, g, toupper(x)))
  # dplyr fails too for a variable from the environment
  env_var <- c(1L, 2L, 1L, 2L)
  expect_identical(
    tryCatch(add_count(duck, env_var), error = conditionMessage),
    tryCatch(dplyr::add_count(df, env_var), error = conditionMessage)
  )

  expect_identical(
    collect(add_count(duck, g + 1L)),
    dplyr::add_count(df, g + 1L)
  )
  expect_identical(collect(add_count(duck, h = g)), dplyr::add_count(df, h = g))
  expect_identical(
    collect(add_count(duck, .data$g)),
    dplyr::add_count(df, .data$g)
  )
  expect_identical(
    collect(add_count(duck, g, toupper(x))),
    dplyr::add_count(df, g, toupper(x))
  )
  expect_identical(
    collect(add_count(duck, h = g, sort = TRUE)),
    dplyr::add_count(df, h = g, sort = TRUE)
  )
})

test_that("add_count() falls back for a `name` that is a column in `...` or not a string", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(g = c(1L, 1L, 2L, NA), x = c("a", "b", "c", "d"))
  stingy <- duckdb_tibble(!!!df, .prudence = "stingy")
  duck <- duckdb_tibble(!!!df)

  expect_snapshot(error = TRUE, {
    add_count(stingy, g, name = "g")
    add_count(stingy, g, name = 1)
    add_count(stingy, g, name = "")
  })
  expect_error(add_count(stingy, g, name = NA_character_))
  expect_error(add_count(stingy, g, name = c("a", "b")))

  expect_identical(
    collect(add_count(duck, g, name = "g")),
    dplyr::add_count(df, g, name = "g")
  )
  expect_identical(
    collect(add_count(duck, g, x, name = "x", sort = TRUE)),
    dplyr::add_count(df, g, x, name = "x", sort = TRUE)
  )
  # Same errors as dplyr
  expect_snapshot(error = TRUE, {
    add_count(duck, g, name = 1)
    add_count(duck, g, name = "")
    add_count(duck, g, name = NA_character_)
    add_count(duck, g, name = c("a", "b"))
  })
})

test_that("add_count() falls back for a `sort` that is not a flag and for `.drop`", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(g = c(1L, 1L, 2L, NA), x = c("a", "b", "c", "d"))
  stingy <- duckdb_tibble(!!!df, .prudence = "stingy")
  duck <- duckdb_tibble(!!!df)

  expect_snapshot(error = TRUE, {
    add_count(stingy, g, sort = NA)
    add_count(stingy, g, .drop = TRUE)
  })
  expect_error(add_count(stingy, g, sort = "yes"))

  # Same errors as dplyr
  expect_snapshot(error = TRUE, {
    add_count(duck, g, sort = NA)
    add_count(duck, g, .drop = TRUE)
  })
})

test_that("add_count() on grouped and rowwise input behaves as dplyr", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(
    g = c(1L, 1L, 2L, NA, 1L),
    h = c("a", "b", "a", "a", "a"),
    x = 5:1
  )
  duck <- duckdb_tibble(!!!df)

  expect_identical(
    add_count(dplyr::group_by(duck, g), h),
    dplyr::add_count(dplyr::group_by(df, g), h)
  )
  expect_identical(
    add_count(dplyr::group_by(duck, g), h, sort = TRUE),
    dplyr::add_count(dplyr::group_by(df, g), h, sort = TRUE)
  )
  expect_identical(
    add_count(dplyr::group_by(duck, g)),
    dplyr::add_count(dplyr::group_by(df, g))
  )
  expect_identical(
    add_count(dplyr::rowwise(duck, g), h),
    dplyr::add_count(dplyr::rowwise(df, g), h)
  )
})

test_that("add_count() falls back if the helper column for the order exists", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(g = c(1L, 1L, 2L), `___row_number` = c(3L, 2L, 1L))
  stingy <- duckdb_tibble(!!!df, .prudence = "stingy")
  duck <- duckdb_tibble(!!!df)

  expect_error(add_count(stingy, g))
  expect_identical(collect(add_count(duck, g)), dplyr::add_count(df, g))
  expect_identical(
    collect(add_count(
      duckdb_tibble(g = c(1L, 1L, 2L)),
      g,
      name = "___row_number"
    )),
    dplyr::add_count(
      tibble::tibble(g = c(1L, 1L, 2L)),
      g,
      name = "___row_number"
    )
  )
})

test_that("add_count() returns the same rows without `DUCKPLYR_OUTPUT_ORDER`", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = NA)
  withr::local_seed(20240609)

  n <- 200000
  df <- tibble::tibble(
    a = sample(c(1:50, NA), n, replace = TRUE),
    b = sample(c(letters[1:5], NA), n, replace = TRUE),
    id = seq_len(n)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  # The order is only promised with `DUCKPLYR_OUTPUT_ORDER`
  by_id <- function(x) {
    x <- collect(x)
    x[order(x$id), ]
  }

  expect_identical(by_id(add_count(duck, a, b)), dplyr::add_count(df, a, b))
  expect_identical(by_id(add_count(duck)), dplyr::add_count(df))
  expect_identical(
    by_id(add_count(duck, a, sort = TRUE)),
    by_id(dplyr::add_count(df, a, sort = TRUE))
  )
  expect_identical(
    by_id(add_count(duck, a, name = "b")),
    dplyr::add_count(df, a, name = "b")
  )
})

test_that("add_count() after and before other lazy verbs", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(
    g = c(1L, 1L, 2L, NA, NA, 3L, 1L, 2L),
    h = c("a", "b", "a", NA, "b", "a", "a", "a"),
    x = c(8, 7, 6, 5, 4, 3, 2, 1)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(
    duck |> filter(x > 2) |> add_count(g) |> collect(),
    df |> dplyr::filter(x > 2) |> dplyr::add_count(g)
  )
  expect_identical(
    duck |>
      mutate(y = x * 2) |>
      select(h, y, g) |>
      add_count(h, g) |>
      collect(),
    df |>
      dplyr::mutate(y = x * 2) |>
      dplyr::select(h, y, g) |>
      dplyr::add_count(h, g)
  )
  expect_identical(
    duck |> arrange(x) |> add_count(g, sort = TRUE) |> collect(),
    df |> dplyr::arrange(x) |> dplyr::add_count(g, sort = TRUE)
  )
  expect_identical(
    duck |>
      add_count(g) |>
      filter(n > 1L) |>
      add_count(h, name = "m") |>
      collect(),
    df |>
      dplyr::add_count(g) |>
      dplyr::filter(n > 1L) |>
      dplyr::add_count(h, name = "m")
  )
  expect_identical(
    duck |>
      add_count(g) |>
      summarise(total = sum(x, na.rm = TRUE), .by = n) |>
      arrange(n) |>
      collect(),
    df |>
      dplyr::add_count(g) |>
      dplyr::summarise(total = sum(x, na.rm = TRUE), .by = n) |>
      dplyr::arrange(n)
  )
  expect_identical(
    duck |> distinct(g, h) |> add_count(g) |> collect(),
    df |> dplyr::distinct(g, h) |> dplyr::add_count(g)
  )
})

test_that("add_count() distinguishes strings by case and trailing space", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble::tibble(
    s = c(
      "a",
      "A",
      "a ",
      "a",
      " a",
      "A",
      "",
      " ",
      NA,
      "a\t",
      "\u00e4",
      "\u00c4",
      "a"
    )
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(collect(add_count(duck, s)), dplyr::add_count(df, s))
  expect_identical(
    collect(add_count(duck, s, sort = TRUE)),
    dplyr::add_count(df, s, sort = TRUE)
  )
})
