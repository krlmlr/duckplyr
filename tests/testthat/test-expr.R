test_that("can construct expressions", {
  skip_on_cran()

  expect_snapshot({
    show_relexpr(relexpr_reference("column"))
    show_relexpr(relexpr_constant(42))
    show_relexpr(relexpr_function(
      "+",
      list(
        relexpr_reference("column"),
        relexpr_constant(42, alias = "fortytwo")
      )
    ))
  })
})

test_that(".env pronoun works", {
  withr::local_envvar(DUCKPLYR_FORCE = TRUE)

  a <- 2
  data <- data.frame(a = 1)
  out <- data %>% as_duckplyr_df_impl() %>% mutate(b = .env$a)
  expect_equal(out, data.frame(a = 1, b = 2) %>% as_duckplyr_df_impl())
})

test_that("show_relexpr() shows values, classes, and names", {
  show <- function(x) capture.output(show_relexpr(x))

  expect_false(identical(
    show(relexpr_constant(as.Date("2024-01-01"))),
    show(relexpr_constant(as.Date("2025-06-30")))
  ))
  expect_false(identical(
    show(relexpr_constant(c(a = 1))),
    show(relexpr_constant(c(b = 1)))
  ))

  # Not in the snapshot's code, which is echoed depending on the locale
  strings <- c("a\"b", NA, "\u00e4")

  expect_snapshot({
    show_relexpr(relexpr_constant(as.Date("2024-01-01")))
    show_relexpr(list(factor(c(x = "u", y = NA)), strings))
  })
})
