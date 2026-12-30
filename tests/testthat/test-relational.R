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

test_that("rel_try() with error", {
  withr::local_envvar(
    DUCKPLYR_FALLBACK_INFO = "TRUE",
    DUCKPLYR_FALLBACK_COLLECT = "0",
    DUCKPLYR_FORCE = "FALSE"
  )

  expect_snapshot({
    out <- rel_try(NULL, {
      abort("Not possible")
    })
    class(out)
  })
})

test_that("rel_try() with error ends the fallback notice with a newline", {
  withr::local_envvar(
    DUCKPLYR_FALLBACK_INFO = "TRUE",
    DUCKPLYR_FALLBACK_COLLECT = "0",
    DUCKPLYR_FORCE = "FALSE"
  )

  lines <- stderr_lines({
    out <- rel_try(NULL, {
      abort("Not possible")
    })
    message("next line")
  })

  expect_s3_class(out, "error")

  # Other notes on standard error may come before the notice
  start <- match(
    "Error processing duckplyr query with DuckDB, falling back to dplyr.",
    lines
  )
  expect_equal(
    lines[start + 0:3],
    c(
      "Error processing duckplyr query with DuckDB, falling back to dplyr.",
      "Caused by error:",
      "! Not possible",
      "next line"
    )
  )
})
