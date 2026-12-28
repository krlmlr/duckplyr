test_that(".sql$ prefix is recognized like dd$", {
  expect_identical(rel_find_call(quote(.sql$ROW), baseenv()), c(".sql", "ROW"))

  df <- duckdb_tibble(a = c("duckdb", NA), g = 1:2, .prudence = "stingy")

  expect_identical(
    collect(mutate(df, b = .sql$ascii(a))),
    collect(mutate(df, b = dd$ascii(a)))
  )
  expect_identical(
    collect(mutate(df, b = .sql$ascii(a)))$b,
    c(100L, NA)
  )
  expect_identical(
    collect(filter(df, .sql$ascii(a) == 100L)),
    tibble::tibble(a = "duckdb", g = 1L)
  )
  expect_identical(
    collect(summarise(df, b = .sql$max(g))),
    tibble::tibble(b = 2L)
  )
})

test_that(".sql$ prefix passes unknown functions to DuckDB", {
  # Fails without the passthrough: the error then is "Can't translate function"
  expect_error(
    duckdb_tibble(a = "duckdb", .prudence = "stingy") |>
      mutate(b = .sql$no_such_duckdb_function(a)),
    "no_such_duckdb_function does not exist"
  )
})

test_that(".sql$ prefix works with dbplyr's `.sql`", {
  .sql <- NULL

  out <- duckdb_tibble(a = "duckdb", .prudence = "stingy") |>
    mutate(b = .sql$ascii(a))
  expect_identical(collect(out)$b, 100L)
})

test_that(".sql$ prefix yields to a user object named `.sql`", {
  .sql <- list(abs = function(x) x + 100)

  expect_identical(
    duckdb_tibble(n = c(-1, 2)) |>
      mutate(b = .sql$abs(n)) |>
      collect(),
    tibble::tibble(n = c(-1, 2)) |>
      dplyr::mutate(b = .sql$abs(n))
  )
  expect_error(
    duckdb_tibble(n = c(-1, 2), .prudence = "stingy") |>
      mutate(b = .sql$abs(n)),
    "if a column or object `.sql` exists",
    fixed = TRUE
  )
})

test_that(".sql$ prefix yields to a column named `.sql`", {
  expect_error(
    duckdb_tibble(.sql = 1, n = -1, .prudence = "stingy") |>
      mutate(b = .sql$abs(n)),
    "if a column or object `.sql` exists",
    fixed = TRUE
  )
})

test_that("other shapes with `.sql` are not recognized", {
  df <- duckdb_tibble(a = "duckdb", .prudence = "stingy")

  # Evaluated as an R expression, not as a column or function reference
  expect_error(mutate(df, b = .sql$a), "object '.sql' not found")
  expect_error(mutate(df, b = .sql$x$ascii(a)), "Can't translate")
  expect_error(mutate(df, b = .sql::ascii(a)), "Can't translate")
  expect_error(mutate(df, b = .sql[["ascii"]](a)), "Can't translate")
})

test_that(".sql$ prefix yields to a summary variable named `.sql`", {
  expect_identical(
    tryCatch(
      duckdb_tibble(n = c(-1, 2)) |>
        summarise(.sql = 1, b = .sql$max(n)),
      error = function(e) conditionMessage(e$parent)
    ),
    tryCatch(
      tibble::tibble(n = c(-1, 2)) |>
        dplyr::summarise(.sql = 1, b = .sql$max(n)),
      error = function(e) conditionMessage(e$parent)
    )
  )
  expect_error(
    tibble::tibble(n = c(-1, 2)) |>
      dplyr::summarise(.sql = 1, b = .sql$max(n)),
    "$ operator is invalid for atomic vectors",
    fixed = TRUE
  )
  expect_error(
    duckdb_tibble(n = c(-1, 2), .prudence = "stingy") |>
      summarise(.sql = 1, b = .sql$max(n)),
    "if a column or object `.sql` exists",
    fixed = TRUE
  )
})

test_that(".sql$ prefix yields to a local `.sql` in a wrapper function", {
  wrapper <- function(data) {
    .sql <- list(abs = function(x) x + 100)
    dplyr::mutate(data, b = .sql$abs(n))
  }

  expect_identical(
    collect(wrapper(duckdb_tibble(n = c(-1, 2)))),
    wrapper(tibble::tibble(n = c(-1, 2)))
  )
  expect_error(
    wrapper(duckdb_tibble(n = c(-1, 2), .prudence = "stingy")),
    "if a column or object `.sql` exists",
    fixed = TRUE
  )
})

test_that(".sql$ prefix in an across() lambda", {
  out <- duckdb_tibble(n = c(-1, 2), m = c(3, -4), .prudence = "stingy") |>
    mutate(across(c(n, m), ~ .sql$abs(.x)))
  expect_identical(collect(out), tibble::tibble(n = c(1, 2), m = c(3, 4)))

  .sql <- list(abs = function(x) x + 100)

  expect_identical(
    duckdb_tibble(n = c(-1, 2), m = c(3, -4)) |>
      mutate(across(c(n, m), ~ .sql$abs(.x))) |>
      collect(),
    tibble::tibble(n = c(-1, 2), m = c(3, -4)) |>
      dplyr::mutate(dplyr::across(c(n, m), ~ .sql$abs(.x)))
  )
  expect_error(
    duckdb_tibble(n = c(-1, 2), m = c(3, -4), .prudence = "stingy") |>
      mutate(across(c(n, m), ~ .sql$abs(.x))),
    "if a column or object `.sql` exists",
    fixed = TRUE
  )
})
