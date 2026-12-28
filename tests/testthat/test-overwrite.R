test_that("attaching does not overwrite dplyr methods", {
  libpath <- skip_if_duckplyr_not_installed()

  owner <- callr::r(
    function() {
      suppressPackageStartupMessages(library(duckplyr))
      methods <- asNamespace("dplyr")[[".__S3MethodsTable__."]]
      method <- get("mutate.data.frame", envir = methods)
      environmentName(topenv(environment(method)))
    },
    libpath = libpath,
    env = c(callr::rcmd_safe_env(), DUCKPLYR_METHODS_OVERWRITE = "")
  )
  expect_identical(owner, "dplyr")
})

test_that("DUCKPLYR_METHODS_OVERWRITE=TRUE overwrites dplyr methods on load", {
  libpath <- skip_if_duckplyr_not_installed()

  owner <- callr::r(
    function() {
      suppressMessages(library(duckplyr))
      methods <- asNamespace("dplyr")[[".__S3MethodsTable__."]]
      method <- get("mutate.data.frame", envir = methods)
      environmentName(topenv(environment(method)))
    },
    libpath = libpath,
    env = c(callr::rcmd_safe_env(), DUCKPLYR_METHODS_OVERWRITE = "TRUE")
  )
  expect_identical(owner, "duckplyr")
})

test_that("unloading restores dplyr methods", {
  libpath <- skip_if_duckplyr_not_installed()

  owner <- callr::r(
    function() {
      suppressPackageStartupMessages(library(duckplyr))
      suppressMessages(methods_overwrite())
      detach("package:duckplyr", unload = TRUE)
      methods <- asNamespace("dplyr")[[".__S3MethodsTable__."]]
      method <- get("mutate.data.frame", envir = methods)
      environmentName(topenv(environment(method)))
    },
    libpath = libpath,
    env = c(callr::rcmd_safe_env(), DUCKPLYR_METHODS_OVERWRITE = "")
  )
  expect_identical(owner, "dplyr")
})

test_that("methods_overwrite() works", {
  expect_snapshot({
    methods_overwrite()
  })
  on.exit(expect_snapshot({
    methods_restore()
  }))

  out <-
    data.frame(a = 1) %>%
    mutate(b = 2)

  expect_false(duckdb$df_is_materialized(out))
})
