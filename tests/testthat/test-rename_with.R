test_that("rename_with() is translated on a stingy frame", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- duckdb_tibble(A = 1, B = 2, .prudence = "stingy")
  out <- rename_with(df, tolower)

  expect_s3_class(out, "prudent_duckplyr_df")
  expect_named(out, c("a", "b"))
  expect_identical(collect(out), tibble(a = 1, b = 2))
})

test_that("rename_with() does not materialize", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- duckdb_tibble(A = 1:3, B = 4:6, .prudence = "stingy")
  out <- rename_with(df, tolower)

  expect_error(nrow(out), "Materialization is disabled")
  expect_identical(collect(out), tibble(a = 1:3, b = 4:6))
})

test_that("rename_with() with a `.cols` subset", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- tibble(Aa = 1, Bb = "x", Cc = TRUE)

  expect_identical(
    df %>% as_duckdb_tibble() %>% rename_with(toupper, c(Aa, Cc)) %>% collect(),
    df %>% rename_with(toupper, c(Aa, Cc))
  )
  expect_identical(
    df %>% as_duckdb_tibble() %>% rename_with(toupper, 2) %>% collect(),
    df %>% rename_with(toupper, 2)
  )
  expect_identical(
    df %>%
      as_duckdb_tibble() %>%
      rename_with(toupper, starts_with("B")) %>%
      collect(),
    df %>% rename_with(toupper, starts_with("B"))
  )
  expect_identical(
    df %>%
      as_duckdb_tibble() %>%
      rename_with(toupper, where(is.numeric)) %>%
      collect(),
    df %>% rename_with(toupper, where(is.numeric))
  )
})

test_that("rename_with() with an empty `.cols` selection", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- tibble(Aa = 1, Bb = "x")

  expect_identical(
    df %>%
      as_duckdb_tibble() %>%
      rename_with(toupper, starts_with("z")) %>%
      collect(),
    df %>% rename_with(toupper, starts_with("z"))
  )
})

test_that("rename_with() with a formula and a lambda", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- tibble(a = 1, b = 2)

  expect_identical(
    df %>% as_duckdb_tibble() %>% rename_with(~ paste0(.x, "_1")) %>% collect(),
    df %>% rename_with(~ paste0(.x, "_1"))
  )
  expect_identical(
    df %>%
      as_duckdb_tibble() %>%
      rename_with(function(x) paste0("x_", x), b) %>%
      collect(),
    df %>% rename_with(function(x) paste0("x_", x), b)
  )
})

test_that("rename_with() passes `...` to `.fn`", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- tibble(a.x = 1, b.x = 2)

  expect_identical(
    df %>%
      as_duckdb_tibble() %>%
      rename_with(gsub, pattern = ".", replacement = "_", fixed = TRUE) %>%
      collect(),
    df %>% rename_with(gsub, pattern = ".", replacement = "_", fixed = TRUE)
  )
  expect_identical(
    df %>%
      as_duckdb_tibble() %>%
      rename_with(paste, a.x, "new", sep = "_") %>%
      collect(),
    df %>% rename_with(paste, a.x, "new", sep = "_")
  )
})

test_that("rename_with() can swap names", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- tibble(a = 1, b = "x")

  expect_identical(
    df %>% as_duckdb_tibble() %>% rename_with(rev) %>% collect(),
    df %>% rename_with(rev)
  )
})

test_that("rename_with() gives the same errors as dplyr", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- tibble(a = 1, b = 2)
  duck <- duckdb_tibble(a = 1, b = 2, .prudence = "stingy")

  expect_dplyr_error <- function(.fn, ...) {
    expected <- tryCatch(rename_with(df, .fn, ...), error = identity)
    actual <- tryCatch(rename_with(duck, .fn, ...), error = identity)
    expect_s3_class(expected, "error")
    expect_identical(class(actual), class(expected))
    expect_identical(conditionMessage(actual), conditionMessage(expected))
    expect_identical(
      format(conditionCall(actual)[[1]]),
      format(conditionCall(expected)[[1]])
    )
  }

  # Duplicate names
  expect_dplyr_error(~ rep_along(.x, "X"))
  expect_dplyr_error(~"b", a)
  # Not a character vector
  expect_dplyr_error(~1L, a)
  expect_dplyr_error(~NULL)
  # Wrong length
  expect_dplyr_error(~ c("x", "y", "z"))
  # Problems in `.cols`
  expect_dplyr_error(toupper, c(y = a))
  expect_dplyr_error(toupper, nope)
  # Error in `.fn`
  expect_dplyr_error(function(x) stop("oops"))
})

test_that("rename_with() errors are snapshotted", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  duck <- duckdb_tibble(a = 1, b = 2, .prudence = "stingy")

  expect_snapshot(error = TRUE, {
    rename_with(duck, ~ rep_along(.x, "X"))
    rename_with(duck, ~1L, a)
    rename_with(duck, ~ c("x", "y", "z"))
    rename_with(duck, toupper, c(y = a))
  })
})

test_that("rename_with() on a grouped frame keeps the groups", {
  # group_by() needs the fallback, grouped frames are handled by dplyr
  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")

  df <- tibble(g = c(1, 1, 2), x = 1:3)

  expect_identical(
    df %>% as_duckdb_tibble() %>% group_by(g) %>% rename_with(toupper),
    df %>% group_by(g) %>% rename_with(toupper)
  )
})

test_that("rename_with() falls back with DUCKPLYR_FALLBACK_FORCE", {
  withr::local_envvar(DUCKPLYR_FALLBACK_FORCE = "TRUE")

  df <- tibble(a = 1, b = 2)

  expect_identical(
    df %>% as_duckdb_tibble() %>% rename_with(toupper) %>% collect(),
    df %>% rename_with(toupper)
  )
})

test_that("rename_with() with a type-only `where()` on a stingy frame", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  df <- duckdb_tibble(a = 1:3, b = c("x", "y", "z"), .prudence = "stingy")
  out <- rename_with(df, toupper, where(is.numeric))

  expect_named(out, c("A", "b"))
  expect_error(nrow(out), "Materialization is disabled")
  expect_identical(collect(out), tibble(A = 1:3, b = c("x", "y", "z")))
})

test_that("rename_with() evaluates `.fn` once when falling back", {
  withr::local_envvar(DUCKPLYR_FALLBACK_FORCE = "TRUE")

  calls <- 0L
  fn <- function(x, suffix) {
    calls <<- calls + 1L
    paste0(x, suffix)
  }

  df <- tibble(a = 1, b = 2)
  out <- df %>% as_duckdb_tibble() %>% rename_with(fn, b, suffix = "_z")

  expect_identical(calls, 1L)
  expect_identical(collect(out), tibble(a = 1, b_z = 2))
})

test_that("rename_with() evaluates `.fn` once when translated", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  calls <- 0L
  fn <- function(x) {
    calls <<- calls + 1L
    toupper(x)
  }

  out <- duckdb_tibble(a = 1, b = 2) %>% rename_with(fn)

  expect_identical(calls, 1L)
  expect_named(out, c("A", "B"))
})
