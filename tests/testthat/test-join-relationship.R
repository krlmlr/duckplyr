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
    inner_join(x, y, by = "k", relationship = "one-to-many") %>%
      arrange(k, a, b) %>%
      collect(),
    dplyr::inner_join(
      collect(x),
      collect(y),
      by = "k",
      relationship = "one-to-many"
    ) %>%
      arrange(k, a, b)
  )

  expect_snapshot(error = TRUE, {
    inner_join(x, y, by = "k", relationship = "one-to-one")
    inner_join(x, y, by = "k", relationship = "many-to-one")
    inner_join(y, x, by = "k", relationship = "one-to-many")
  })
})

test_that("a violated relationship is the dplyr error for stingy frames", {
  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")

  x <- duckdb_tibble(k = c(3, 1, 1, 2), a = 1:4, .prudence = "stingy")
  y <- duckdb_tibble(k = c(2, 2, 3, 1), b = 1:4, .prudence = "stingy")

  expect_error(
    left_join(x, y, by = "k", relationship = "one-to-one"),
    class = "dplyr_error_join_relationship_one_to_one"
  )
  expect_snapshot(error = TRUE, {
    left_join(x, y, by = "k", relationship = "one-to-one")
    left_join(x, y, by = "k", relationship = "one-to-many")
    left_join(x, y, by = "k", relationship = "one-to-none")
  })

  # A relationship that holds keeps the result stingy
  u <- duckdb_tibble(k = 1:2, .prudence = "stingy")
  v <- duckdb_tibble(k = c(1L, 1L, 2L), b = 1:3, .prudence = "stingy")
  out <- left_join(u, v, by = "k", relationship = "one-to-many")
  expect_error(nrow(out))
  expect_identical(
    out %>% arrange(b) %>% collect(),
    tibble(k = c(1L, 1L, 2L), b = 1:3)
  )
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

test_that("relationship in a non-equality join falls back to dplyr", {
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

  u <- duckdb_tibble(k = c(1, 2))
  v <- duckdb_tibble(k = c(1, 5))
  expect_identical(
    inner_join(u, v, by = join_by(k >= k), relationship = "many-to-one") %>%
      collect(),
    dplyr::inner_join(
      collect(u),
      collect(v),
      by = join_by(k >= k),
      relationship = "many-to-one"
    )
  )
})

test_that("relationship in a non-equality join and stingy frames", {
  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")

  x <- duckdb_tibble(k = c(1, 1, 2, 3), .prudence = "stingy")
  y <- duckdb_tibble(k = c(1, 2, 3, 3), .prudence = "stingy")

  # Reported as a fallback that is not possible, not as an error from DuckDB
  expect_snapshot(error = TRUE, {
    inner_join(x, y, by = join_by(k >= k), relationship = "one-to-many")
  })

  # No relationship to check: DuckDB
  out <- inner_join(x, y, by = join_by(k >= k), relationship = "many-to-many")
  expect_identical(nrow(collect(out)), 8L)
  out <- inner_join(x, y, by = join_by(k >= k))
  expect_identical(nrow(collect(out)), 8L)
})

test_that("no relationship and many-to-many are not checked", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  x <- duckdb_tibble(k = c(1, 1))

  local_mocked_bindings(
    rel_join_dups = function(...) {
      cli::cli_abort("Unexpected check of the relationship.")
    }
  )

  expect_identical(nrow(left_join(x, x, by = "k")), 4L)
  expect_identical(
    nrow(left_join(x, x, by = "k", relationship = "many-to-many")),
    4L
  )
})

test_that("a violation names the same row as dplyr where dplyr takes over", {
  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")

  # More than one key violates on the `y` side
  x1 <- tibble(k = c(3, 1, 1, 2, 2, 2, 1), a = 1:7)
  y1 <- tibble(k = c(2, 2, 3, 1, 1, 9), b = 1:6)
  # Both sides violate, dplyr meets the `y` side first
  x2 <- tibble(k = c(1, 4, NA, 1, 2, 5, NA, 3), a = 1:8)
  y2 <- tibble(k = c(6, 2, 3, 3, 1, 5, 5, 2), b = 1:8)

  cases <- list(
    list(x1, y1, "one-to-many"),
    list(x1, y1, "one-to-one"),
    list(x2, y2, "one-to-one")
  )

  for (case in cases) {
    expected <- rlang::catch_cnd(
      dplyr::left_join(
        case[[1]],
        case[[2]],
        by = "k",
        relationship = case[[3]]
      ),
      "error"
    )
    actual <- rlang::catch_cnd(
      left_join(
        as_duckdb_tibble(case[[1]]),
        as_duckdb_tibble(case[[2]]),
        by = "k",
        relationship = case[[3]]
      ),
      "error"
    )
    expect_identical(class(actual), class(expected))
    expect_identical(conditionMessage(actual), conditionMessage(expected))
  }

  expect_snapshot(error = TRUE, {
    left_join(
      as_duckdb_tibble(x1),
      as_duckdb_tibble(y1),
      by = "k",
      relationship = "one-to-many"
    )
    left_join(
      as_duckdb_tibble(x2),
      as_duckdb_tibble(y2),
      by = "k",
      relationship = "one-to-one"
    )
  })
})

test_that("a violation without a fallback has the class and the call of dplyr", {
  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")

  # Both sides violate: dplyr names row 5 of `y`, the check names the `x` side
  x <- duckdb_tibble(
    k = c(1, 4, NA, 1, 2, 5, NA, 3),
    `___row_number` = 1:8,
    .prudence = "stingy"
  )
  y <- duckdb_tibble(
    k = c(6, 2, 3, 3, 1, 5, 5, 2),
    b = 1:8,
    .prudence = "stingy"
  )
  wrapper <- function(...) {
    left_join(x, y, by = "k", ...)
  }

  expected <- rlang::catch_cnd(
    dplyr::left_join(
      tibble(k = c(1, 4, NA, 1, 2, 5, NA, 3)),
      tibble(k = c(6, 2, 3, 3, 1, 5, 5, 2)),
      by = "k",
      relationship = "one-to-one"
    ),
    "error"
  )
  actual <- rlang::catch_cnd(wrapper(relationship = "one-to-one"), "error")
  expect_identical(class(actual), class(expected))
  expect_identical(rlang::call_name(actual$call), "left_join")

  expect_snapshot(error = TRUE, {
    left_join(x, y, by = "k", relationship = "one-to-one")
    wrapper(relationship = "one-to-one")
    wrapper(relationship = "one-to-many")
    wrapper(relationship = "one-to-none")
    right_join(x, y, by = "k", relationship = "many-to-one")
    inner_join(x, y, by = "k", relationship = "many-to-one")
    full_join(x, y, by = "k", relationship = "many-to-one")
  })

  # Disjoint column names: no suffixes, the row number column must avoid a name
  z <- duckdb_tibble(j = c(6, 2, 3, 3, 1, 5, 5, 2), .prudence = "stingy")
  expect_snapshot(error = TRUE, {
    left_join(x, z, by = join_by(k == j), relationship = "many-to-one")
  })

  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")
  x <- duckdb_tibble(k = c(1, 1))
  wrapper <- function(...) {
    left_join(x, x, by = "k", ...)
  }
  actual <- rlang::catch_cnd(wrapper(relationship = "one-to-one"), "error")
  expect_identical(class(actual), class(expected))
  expect_snapshot(error = TRUE, {
    wrapper(relationship = "one-to-one")
    wrapper(relationship = "one-to-none")
  })
})

test_that("an invalid relationship is reported before the join is looked at", {
  withr::local_envvar(DUCKPLYR_FORCE = "FALSE")

  x <- duckdb_tibble(k = 1, .prudence = "stingy")

  expect_snapshot(error = TRUE, {
    inner_join(x, x, by = join_by(k >= k), relationship = "one-to-none")
    inner_join(x, x, by = join_by(k >= k), relationship = 1)
  })
})
