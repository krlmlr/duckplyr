test_that("duckdb_rel_from_df()", {
  df <- vctrs::data_frame(
    LOGICAL = TRUE,
    INTEGER = 2L,
    NUMERIC = 3,
    STRING = "four",
    # FACTOR = factor("five"), # https://github.com/duckdb/duckdb/issues/8561
    DATE = as.Date("2023-08-05"),
    DATE_INTEGER = structure(19574L, class = "Date"),
    TIMESTAMP = structure(
      1691210978.25436,
      class = c("POSIXct", "POSIXt"),
      tzone = "UTC"
    ),
    TIME_SECONDS = structure(6, class = "difftime", units = "secs"),
    # TIME_MINUTES etc.: Loss ok
    TIME_SECONDS_INTEGER = structure(11L, class = "difftime", units = "secs"),
    # TIME_MINUTES_INTEGER etc.: Loss ok

    # INTEGER64 = structure(1, class = "integer64"),
    # LIST_OF_NULLS = list(NULL),
    # BLOB = list(raw(16)),

    `NA` = NA,
  )

  if (Sys.getenv("DUCKPLYR_CHECK_ROUNDTRIP") == "TRUE") {
    # Ingestion only
    df$DATE_INTEGER <- NULL
    df$TIME_SECONDS_INTEGER <- NULL
  }

  expect_silent(duckdb_rel_from_df(df))

  # An all-NA logical is only known to be unspecified from its data
  not_na <- setdiff(names(df), "NA")
  expect_identical(
    map(df[not_na], vec_ptype_lazy),
    map(df[not_na], vec_ptype)
  )
  expect_identical(vec_ptype_lazy(df[["NA"]]), logical())

  skip_if(Sys.getenv("DUCKPLYR_CHECK_ROUNDTRIP") == "TRUE")

  # If this is no longer an eror, we need to make sure that subsetting
  # forwards to the vector class
  expect_snapshot(error = TRUE, {
    data.frame(a = vctrs::new_vctr(1:3)) %>%
      duckdb_rel_from_df()
  })
})

test_that("duckdb_rel_from_df() and changing column names", {
  withr::local_envvar(DUCKPLYR_FORCE = TRUE)

  x <-
    data.frame(a = 1) %>%
    duckplyr_select(a)

  names(x) <- "b"
  expect_equal(x %>% duckplyr_filter(b == 1), data.frame(b = 1))
})

test_that("duckdb_rel_from_df() error call", {
  expect_snapshot(error = TRUE, {
    as_duckdb_tibble(data.frame(a = ordered(letters)))
  })
})

test_that("rel_aggregate()", {
  skip_if_not_installed("palmerpenguins")

  expr_species <- relexpr_reference("species")
  expr_aggregate <- relexpr_function(
    alias = "mean_bill_length_mm",
    "avg",
    list(
      relexpr_reference("bill_length_mm")
    )
  )

  grouped <-
    palmerpenguins::penguins %>%
    # https://github.com/duckdb/duckdb/issues/8561
    mutate(species = as.character(species)) %>%
    mutate(island = as.character(island)) %>%
    mutate(sex = as.character(sex)) %>%
    as_duckdb_tibble() %>%
    duckdb_rel_from_df() %>%
    rel_aggregate(list(expr_species), list(expr_aggregate))

  ungrouped <-
    palmerpenguins::penguins %>%
    # https://github.com/duckdb/duckdb/issues/8561
    mutate(species = as.character(species)) %>%
    mutate(island = as.character(island)) %>%
    mutate(sex = as.character(sex)) %>%
    as_duckdb_tibble() %>%
    duckdb_rel_from_df() %>%
    rel_aggregate(list(), list(expr_aggregate))

  expect_snapshot({
    grouped %>%
      rel_to_df(prudence = "lavish") %>%
      arrange(species)
    ungrouped %>%
      rel_to_df(prudence = "lavish")
  })
})

test_that("duckdb_rel_from_df() uses materialized results", {
  skip_if(identical(Sys.getenv("R_COVR"), "true"))

  withr::local_envvar(DUCKPLYR_FORCE = TRUE)
  n_calls <- 0
  withr::local_options(duckdb.materialize_callback = function(...) {
    n_calls <<- n_calls + 1
  })

  df <-
    data.frame(a = 1) %>%
    duckplyr_filter(a == 1)

  transform <- function(x) {
    x <- gsub("0x[0-9a-f]+", "0xdeadbeef", x)
    scrub_plan(x)
  }

  expect_equal(n_calls, 0)

  expect_snapshot(transform = transform, {
    duckdb_rel_from_df(df)
  })

  expect_equal(n_calls, 0)

  expect_snapshot(transform = transform, {
    nrow(df)
  })

  expect_equal(n_calls, 1)

  expect_snapshot(transform = transform, {
    duckdb_rel_from_df(df)
  })

  expect_equal(n_calls, 1)
})

test_that("relexpr_operator()", {
  expr <- relexpr_operator(
    "NOT IN",
    list(relexpr_reference("a"), relexpr_constant(1), relexpr_constant(3))
  )
  expect_s3_class(
    expr,
    c("relational_relexpr_operator", "relational_relexpr"),
    exact = TRUE
  )

  expect_snapshot(error = TRUE, {
    relexpr_operator("LIKE", list(relexpr_reference("a"), relexpr_constant(1)))
    relexpr_operator("IN", list(relexpr_reference("a")))
    relexpr_operator(1, list(relexpr_reference("a"), relexpr_constant(1)))
    relexpr_operator("IN", relexpr_reference("a"))
    relexpr_operator("IN", list(relexpr_reference("a"), 1))
  })

  rel <- duckdb_rel_from_df(data.frame(a = c(1, 2, 3, 4)))
  expect_equal(
    rel_to_df(rel_filter(rel, list(expr)), prudence = "lavish")$a,
    c(2, 4)
  )

  expr_in <- relexpr_operator("IN", expr$exprs)
  expect_equal(
    rel_to_df(rel_filter(rel, list(expr_in)), prudence = "lavish")$a,
    c(1, 3)
  )
})

test_that("relexpr_operator() and recording", {
  expr <- relexpr_operator(
    "IN",
    list(relexpr_reference("a"), relexpr_constant(1), relexpr_constant(3))
  )
  # No snapshot of the code with an alias:
  # it holds a block from the package's source, which changes under coverage instrumentation.
  code <- to_duckdb_expr_meta(expr)
  expect_identical(
    code,
    quote(duckdb$expr_operator(
      "IN",
      list(
        duckdb$expr_reference("a"),
        duckdb$expr_constant(1),
        duckdb$expr_constant(3)
      )
    ))
  )

  # The recorded code builds an expression that gives the same result
  env <- list(duckdb = asNamespace("duckdb"))
  rel <- duckdb_rel_from_df(data.frame(a = c(1, 2, 3, 4)))
  replayed <- eval(code, env)
  expect_equal(
    as.data.frame(duckdb$rel_filter(rel, list(replayed)))$a,
    rel_to_df(rel_filter(rel, list(expr)), prudence = "lavish")$a
  )

  code_alias <- to_duckdb_expr_meta(relexpr_set_alias(expr, "b"))
  replayed_alias <- eval(code_alias, env)
  expect_named(
    as.data.frame(duckdb$rel_project(rel, list(replayed_alias))),
    "b"
  )
})

test_that("DUCKPLYR_CHECK_ROUNDTRIP detects a lossy conversion", {
  withr::local_envvar(DUCKPLYR_CHECK_ROUNDTRIP = "TRUE")

  exact <- data.frame(
    a = 1:3,
    time = as.POSIXct("2024-01-01", tz = "UTC") + 1:3
  )
  expect_silent(duckdb_rel_from_df(exact))

  # duckdb stores timestamps with microsecond resolution
  lossy <- data.frame(time = .POSIXct(0.12345678, tz = "UTC"))
  expect_snapshot(error = TRUE, {
    duckdb_rel_from_df(lossy)
  })
})

test_that("a failing relational call raises the DuckDB error and leaves the input usable", {
  rel <- duckdb_rel_from_df(as_duckdb_tibble(data.frame(a = 1:3)))
  bad <- list(relexpr_function("no_such_fn", list(relexpr_reference("a"))))
  good <- list(relexpr_function(
    ">",
    list(relexpr_reference("a"), relexpr_constant(1L))
  ))

  expect_error(rel_filter(rel, bad), "no_such_fn")
  expect_error(rel_project(rel, bad), "no_such_fn")
  expect_error(rel_aggregate(rel, list(), bad), "no_such_fn")
  expect_error(rel_order(rel, bad), "no_such_fn")
  expect_error(rel_join(rel, rel, bad, "inner", "regular"), "no_such_fn")

  expect_identical(rel_to_df(rel_filter(rel, good), prudence = "lavish")$a, 2:3)
})

test_that("a failing relational call is recorded for replay", {
  # Only with DUCKPLYR_META_ENABLE=TRUE when the package is loaded,
  # never in the built package
  skip_if_not(exists(
    "meta_replay",
    asNamespace("duckplyr"),
    mode = "function",
    inherits = FALSE
  ))

  meta_reset()
  withr::defer(meta_reset())

  rel <- duckdb_rel_from_df(as_duckdb_tibble(data.frame(a = 1:3)))
  bad <- list(relexpr_function("no_such_fn", list(relexpr_reference("a"))))
  good <- list(relexpr_function(
    ">",
    list(relexpr_reference("a"), relexpr_constant(1L))
  ))

  expect_error(rel_filter(rel, bad), "no_such_fn")
  out <- rel_filter(rel, good)

  code <- capture.output(meta_replay())
  expect_length(grep("^try\\($", code), 1)
  expect_length(grep("no_such_fn", code), 1)
  expect_length(grep("rel2 <- duckdb\\$rel_filter", code), 2)

  # The recorded code runs past the failing call and gives the result
  withr::local_options(show.error.messages = FALSE)
  env <- new.env()
  withr::defer(
    if (exists("con", env, inherits = FALSE)) {
      DBI::dbDisconnect(env$con, shutdown = TRUE)
    }
  )
  replayed <- eval(parse(text = code), env)
  expect_identical(replayed$a, 2:3)
})

test_that("an error in recording a failing relational call keeps the DuckDB error", {
  # Only with DUCKPLYR_META_ENABLE=TRUE when the package is loaded,
  # never in the built package
  skip_if_not(exists(
    "meta_replay",
    asNamespace("duckplyr"),
    mode = "function",
    inherits = FALSE
  ))

  rel <- duckdb_rel_from_df(as_duckdb_tibble(data.frame(a = 1:3)))
  bad <- list(relexpr_function("no_such_fn", list(relexpr_reference("a"))))

  # The input relation is now unknown to the recording
  meta_reset()
  withr::defer(meta_reset())

  expect_error(rel_filter(rel, bad), "no_such_fn")
  expect_length(capture.output(meta_replay(add_pre_code = FALSE)), 2)
})
