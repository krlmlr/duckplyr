test_that("an explicit relationship that holds is checked by DuckDB", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  x <- duckdb_tibble(k = c(1, 2, 2, NA), a = 1:4)
  y <- duckdb_tibble(k = c(1, 2, 3, NA), b = 1:4)

  expect_identical(
    collect(left_join(x, y, by = "k", relationship = "many-to-one")),
    dplyr::left_join(
      collect(x),
      collect(y),
      by = "k",
      relationship = "many-to-one"
    )
  )
  expect_identical(
    collect(right_join(y, x, by = "k", relationship = "one-to-many")),
    dplyr::right_join(
      collect(y),
      collect(x),
      by = "k",
      relationship = "one-to-many"
    )
  )
  expect_identical(
    collect(inner_join(y, y, by = "k", relationship = "one-to-one")),
    dplyr::inner_join(
      collect(y),
      collect(y),
      by = "k",
      relationship = "one-to-one"
    )
  )
  expect_identical(
    collect(full_join(x, x, by = c("k", "a"), relationship = "one-to-one")),
    dplyr::full_join(
      collect(x),
      collect(x),
      by = c("k", "a"),
      relationship = "one-to-one"
    )
  )
})

test_that("a violated relationship gives the same error as dplyr", {
  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")

  x <- duckdb_tibble(k = c(3, 2, 1, 2, NA, NA), a = 1:6)
  y <- duckdb_tibble(k = c(5, 2, 2, 1, 1, 3, 3, NA, NA), b = 1:9)
  x_df <- collect(x)
  y_df <- collect(y)

  for (relationship in c("one-to-one", "one-to-many", "many-to-one")) {
    for (join in c("left_join", "right_join", "inner_join", "full_join")) {
      expected <- rlang::catch_cnd(
        get(join, asNamespace("dplyr"))(
          x_df,
          y_df,
          by = "k",
          relationship = relationship
        ),
        "error"
      )
      actual <- rlang::catch_cnd(
        get(join)(x, y, by = "k", relationship = relationship),
        "error"
      )
      expect_s3_class(
        actual,
        paste0("dplyr_error_join_relationship_", gsub("-", "_", relationship))
      )
      expect_identical(conditionMessage(actual), conditionMessage(expected))
    }
  }
})

test_that("a violated relationship is detected without a fallback", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  x <- duckdb_tibble(k = c(1, 1, 2), a = 1:3)
  y <- duckdb_tibble(k = c(2, 2, 3), b = 1:3)

  # No row of `y` matches more than one row of `x`:
  # the duplicates on both sides do not meet
  expect_identical(
    collect(inner_join(x, y, by = "k", relationship = "one-to-many")),
    tibble(k = c(2, 2), a = c(3L, 3L), b = 1:2)
  )

  expect_snapshot(error = TRUE, {
    inner_join(x, y, by = "k", relationship = "one-to-one")
    inner_join(x, y, by = "k", relationship = "many-to-one")
    inner_join(y, x, by = "k", relationship = "one-to-many")
  })
})

test_that("relationship and na_matches", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  x <- duckdb_tibble(k = c(9, NA, NA))
  y <- duckdb_tibble(k = c(NA, 9))

  expect_error(
    inner_join(x, y, by = "k", relationship = "one-to-one"),
    class = "dplyr_error_join_relationship_one_to_one"
  )
  expect_identical(
    collect(inner_join(
      x,
      y,
      by = "k",
      relationship = "one-to-one",
      na_matches = "never"
    )),
    tibble(k = 9)
  )
})

test_that("relationship is validated", {
  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")

  x <- duckdb_tibble(k = 1)

  expect_snapshot(error = TRUE, {
    left_join(x, x, by = "k", relationship = "one-to-none")
  })
})

test_that("relationship in a non-equi join falls back to dplyr", {
  x <- duckdb_tibble(k = c(1, 1, 2, 3))
  y <- duckdb_tibble(k = c(1, 2, 3, 3))

  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")
  expect_snapshot(error = TRUE, {
    inner_join(x, y, by = join_by(k >= k), relationship = "many-to-one")
  })

  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")
  expect_error(
    inner_join(x, y, by = join_by(k >= k), relationship = "many-to-one"),
    class = "dplyr_error_join_relationship_many_to_one"
  )
  expect_identical(
    collect(inner_join(
      x,
      y,
      by = join_by(k >= k),
      relationship = "many-to-many"
    )),
    dplyr::inner_join(
      collect(x),
      collect(y),
      by = join_by(k >= k),
      relationship = "many-to-many"
    )
  )
})

test_that("no relationship and many-to-many are not checked", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  x <- duckdb_tibble(k = c(1, 1))

  local_mocked_bindings(
    rel_join_matches_multiple = function(...) {
      cli::cli_abort("Unexpected check of the relationship.")
    }
  )

  expect_identical(nrow(left_join(x, x, by = "k")), 4L)
  expect_identical(
    nrow(left_join(x, x, by = "k", relationship = "many-to-many")),
    4L
  )
})
