test_that("attaching does not overwrite dplyr methods", {
  # Meaningful when the tests run against the attached package, as in `R CMD check`.
  skip_if(Sys.getenv("DUCKPLYR_METHODS_OVERWRITE") == "TRUE")

  methods <- asNamespace("dplyr")[[".__S3MethodsTable__."]]
  method <- get("mutate.data.frame", envir = methods)
  expect_identical(topenv(environment(method)), asNamespace("dplyr"))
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
