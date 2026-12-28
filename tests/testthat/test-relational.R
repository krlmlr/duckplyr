test_that("rel_try() with reason", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  expect_snapshot({
    rel_try(
      NULL,
      "Not affected: {.code FALSE}" = FALSE,
      "Affected: {.code TRUE}" = TRUE,
      {}
    )
  })
})

test_that("rel_try() with caught error", {
  withr::local_envvar(
    DUCKPLYR_FALLBACK_INFO = "TRUE",
    DUCKPLYR_FORCE = "FALSE",
    DUCKPLYR_FALLBACK_COLLECT = "0"
  )

  untranslatable <- function(x) x + 1

  expect_snapshot({
    out <- mutate(duckdb_tibble(a = 1:3), b = untranslatable(a))
  })

  expect_identical(collect(out), tibble(a = 1:3, b = c(2, 3, 4)))
})
