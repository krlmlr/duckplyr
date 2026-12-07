# `R/meta.R` is only active if `DUCKPLYR_META_ENABLE` is `TRUE` when the package is loaded,
# and it is not part of the built package.

test_that("meta_replay() refers to a global data frame of any class", {
  skip_if_not(exists("meta_replay", asNamespace("duckplyr")))
  withr::local_envvar(DUCKPLYR_META_GLOBAL = "TRUE")

  replay_df <- function(value, wrap = identity) {
    name <- "duckplyr_test_meta_global"
    meta_clear()
    withr::defer(meta_clear())
    assign(name, value, .GlobalEnv)
    withr::defer(rm(list = name, envir = .GlobalEnv))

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

test_that("meta_replay() constructs a data frame that is not in the global environment", {
  skip_if_not(exists("meta_replay", asNamespace("duckplyr")))
  withr::local_envvar(DUCKPLYR_META_GLOBAL = "TRUE")

  name <- "duckplyr_test_meta_global"
  meta_clear()
  withr::defer(meta_clear())
  # Not a data frame, and a data frame with different contents
  assign(name, list(a = 1:3), .GlobalEnv)
  assign(paste0(name, "_2"), data.frame(a = 3:1), .GlobalEnv)
  withr::defer(rm(list = paste0(name, c("", "_2")), envir = .GlobalEnv))

  as_duckdb_tibble(data.frame(a = 1:3)) |> filter(a > 1L)
  code <- utils::capture.output(meta_replay(add_pre_code = FALSE))
  expect_equal(
    grep("^df1 <- ", code, value = TRUE),
    "df1 <- tibble::tibble(a = 1:3)"
  )
})
