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

  expect_identical(
    map(df, vec_ptype_safe),
    map(df, vec_ptype)
  )

  # FIXME: Test that vec_ptype_safe() does not materialize (#149),
  # remove test-altrep.R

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

test_that("duckdb_rel_from_df() uses materialized intermediate results", {
  skip_if(identical(Sys.getenv("R_COVR"), "true"))

  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = FALSE)

  df1 <- duckdb_tibble(a = 1)
  df2 <- df1 |> arrange(a)
  df3 <- df2 |> mutate(b = 2)

  rel2 <- duckdb:::rel_from_altrep_df(df2, wrap = TRUE)
  expect_length(strsplit(duckdb:::rel_tostring(rel2, "tree"), "\n")[[1]], 4)

  rel3 <- duckdb:::rel_from_altrep_df(df3, wrap = TRUE)
  expect_length(strsplit(duckdb:::rel_tostring(rel3, "tree"), "\n")[[1]], 6)

  # Side effect: trigger intermediate materialization
  nrow(df2)

  # The depth of the rel2 tree is shorter thanks to `wrap = TRUE`
  expect_length(strsplit(duckdb:::rel_tostring(rel2, "tree"), "\n")[[1]], 2)

  # The depth of the rel3 tree is shorter now too
  expect_length(strsplit(duckdb:::rel_tostring(rel3, "tree"), "\n")[[1]], 4)
})

test_that("duckdb_rel_from_df() keeps renamed columns apart after materialization", {
  skip_if(identical(Sys.getenv("R_COVR"), "true"))

  df <- duckdb_tibble(a = 1, b = 2) |> select(a, b)
  names(df) <- c("b", "a")
  out <- df |> mutate(z = a * 10)

  # Side effect: trigger materialization of the renamed parent
  nrow(df)

  expect_identical(collect(out), tibble(b = 1, a = 2, z = 20))

  df <- duckdb_tibble(a = 1, b = 2) |> select(a, b)
  names(df) <- c("c", "d")
  out <- df |> mutate(z = c * 10)

  nrow(df)

  expect_identical(collect(out), tibble(c = 1, d = 2, z = 10))
})

test_that("duckdb_rel_from_df() does not materialize the parent of a derived frame", {
  skip_if(identical(Sys.getenv("R_COVR"), "true"))

  n_calls <- 0
  withr::local_options(duckdb.materialize_callback = function(...) {
    n_calls <<- n_calls + 1
  })

  df1 <- duckdb_tibble(a = 1:3) |> filter(a > 1)
  df2 <- df1 |> mutate(b = a + 1L)

  expect_identical(collect(df2), tibble(a = 2:3, b = 3:4))
  expect_equal(n_calls, 1)

  nrow(df1)
  expect_equal(n_calls, 2)

  df3 <- df1 |> mutate(b = a + 1L)
  expect_identical(collect(df3), tibble(a = 2:3, b = 3:4))
  expect_equal(n_calls, 3)
})

test_that("duckdb_rel_from_df() reuses a materialized parent under each prudence", {
  skip_if(identical(Sys.getenv("R_COVR"), "true"))

  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = FALSE)

  tree_depth <- function(df) {
    rel <- duckdb_rel_from_df(df)
    length(strsplit(duckdb$rel_tostring(rel, "tree"), "\n")[[1]])
  }

  for (prudence in c("lavish", "thrifty")) {
    df1 <- duckdb_tibble(a = 1:3, .prudence = prudence) |> filter(a > 1)
    df2 <- df1 |> mutate(b = a + 1L)
    expect_equal(tree_depth(df2), 6)

    nrow(df1)
    expect_equal(tree_depth(df2), 4)
    expect_identical(collect(df2), tibble(a = 2:3, b = 3:4))
    expect_identical(get_prudence_duckplyr_df(df2), prudence)
  }

  # A stingy frame never materializes, the child keeps the full tree
  df1 <- duckdb_tibble(a = 1:3, .prudence = "stingy") |> filter(a > 1)
  df2 <- df1 |> mutate(b = a + 1L)
  expect_error(nrow(df1))
  expect_equal(tree_depth(df2), 6)
  expect_error(nrow(df2))
  expect_identical(collect(df2), tibble(a = 2:3, b = 3:4))
})
