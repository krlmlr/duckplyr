# `R/meta.R` is only active if `DUCKPLYR_META_ENABLE` is `TRUE` when the package is loaded,
# and it is not part of the built package.

test_that("meta_replay() refers to a global data frame of any class", {
  skip_if_not(exists(
    "meta_replay",
    asNamespace("duckplyr"),
    mode = "function",
    inherits = FALSE
  ))
  withr::local_envvar(DUCKPLYR_META_GLOBAL = "TRUE")

  replay_df <- function(value, wrap = identity) {
    name <- "duckplyr_test_meta_global"
    # Materialize before the global object exists and before recording starts
    force(value)
    nrow(value)
    assign(name, value, .GlobalEnv)
    withr::defer(rm(list = name, envir = .GlobalEnv))
    meta_clear()
    withr::defer(meta_clear())

    wrap(get(name, .GlobalEnv)) |> filter(a > 1L)
    code <- utils::capture.output(meta_replay(add_pre_code = FALSE))
    grep("^df1 <- ", code, value = TRUE)
  }

  expected <- "df1 <- duckplyr_test_meta_global"

  expect_equal(replay_df(data.frame(a = 1:3), as_duckdb_tibble), expected)
  expect_equal(replay_df(tibble(a = 1:3), as_duckdb_tibble), expected)
  expect_equal(replay_df(as_duckdb_tibble(data.frame(a = 1:3))), expected)
  expect_equal(replay_df(as_duckdb_tibble(tibble(a = 1:3))), expected)
})

test_that("meta_replay() skips global objects that are not data frames", {
  skip_if_not(exists(
    "meta_replay",
    asNamespace("duckplyr"),
    mode = "function",
    inherits = FALSE
  ))
  withr::local_envvar(DUCKPLYR_META_GLOBAL = "TRUE")

  name <- "duckplyr_test_meta_global"
  # Not a data frame, and a data frame with different contents
  assign(name, list(a = 1:3), .GlobalEnv)
  assign(paste0(name, "_2"), data.frame(a = 3:1), .GlobalEnv)
  withr::defer(rm(list = paste0(name, c("", "_2")), envir = .GlobalEnv))
  meta_clear()
  withr::defer(meta_clear())

  as_duckdb_tibble(data.frame(a = 1:3)) |> filter(a > 1L)
  code <- utils::capture.output(meta_replay(add_pre_code = FALSE))
  expect_equal(
    grep("^df1 <- ", code, value = TRUE),
    "df1 <- tibble::tibble(a = 1:3)"
  )
})

test_that("meta_df_register() does not materialize lazy global data frames", {
  skip_if_not(exists(
    "meta_replay",
    asNamespace("duckplyr"),
    mode = "function",
    inherits = FALSE
  ))
  withr::local_envvar(DUCKPLYR_META_GLOBAL = "TRUE")

  is_lazy <- function(x) {
    !is.null(duckdb$rel_from_altrep_df(
      x,
      strict = FALSE,
      allow_materialized = FALSE
    ))
  }

  name <- "duckplyr_test_meta_global"
  # Lazy, one with other column names and one with the same column names
  assign(
    name,
    as_duckdb_tibble(data.frame(b = 1:3)) |> filter(b > 0L),
    .GlobalEnv
  )
  assign(
    paste0(name, "_2"),
    as_duckdb_tibble(data.frame(a = 1:3)) |> filter(a > 0L),
    .GlobalEnv
  )
  withr::defer(rm(list = paste0(name, c("", "_2")), envir = .GlobalEnv))
  meta_clear()
  withr::defer(meta_clear())

  as_duckdb_tibble(data.frame(a = 3:1)) |> filter(a > 1L)

  expect_true(is_lazy(get(name, .GlobalEnv)))
  expect_true(is_lazy(get(paste0(name, "_2"), .GlobalEnv)))
})
