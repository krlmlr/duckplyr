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

test_that("duckdb_rel_from_df() names all refused columns and why", {
  df <- tibble(
    a = 1:2,
    b = ordered(c("x", "y")),
    c = c(u = 1, v = 2),
    `d{e}` = vctrs::new_vctr(1:2),
    f = as.POSIXct(1:2, tz = "Europe/Zurich"),
    g = as.POSIXlt(as.POSIXct(1:2, tz = "UTC")),
    h = matrix(1:4, 2)
  )

  expect_snapshot(error = TRUE, {
    as_duckdb_tibble(df)
  })
})

test_that("duckdb_rel_from_df() abbreviates a long list of refused columns", {
  df <- as.data.frame(set_names(rep(list(ordered("x")), 7), letters[1:7]))

  expect_snapshot(error = TRUE, {
    as_duckdb_tibble(df)
  })
})

test_that("duckdb_rel_from_df() signals a classed error with fields", {
  df <- tibble(a = 1:2, b = ordered(c("x", "y")), c = c(u = 1, v = 2))

  cnd <- expect_error(
    as_duckdb_tibble(df),
    class = "duckplyr_error_rel_from_df"
  )

  expect_identical(cnd$cols, c("b", "c"))
  expect_identical(cnd$classes, list(b = c("ordered", "factor"), c = NULL))
  expect_identical(cnd$reasons, c("an ordered factor", "a named vector"))
  expect_identical(
    conditionMessage(cnd$duckdb_error),
    "Can't convert column `b` to relational."
  )
})

test_that("duckdb_rel_from_df() reports the caller in a join", {
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")

  x <- data.frame(a = 1:2)
  y <- data.frame(a = 1:2, o = ordered(1:2))

  cnd <- expect_error(
    duckplyr_left_join(x, y, by = "a"),
    class = "duckplyr_error_rel_from_df"
  )
  expect_false(identical(as_label(cnd$call[[1]]), "rel_join_impl"))
})

test_that("duckdb_rel_from_df() passes on errors that are not about a column", {
  expect_snapshot(error = TRUE, {
    as_duckdb_tibble(data.frame())
  })

  # A complex column fails inside duckdb, with an error of its own.
  # tryCatch(), because duckdb signals two errors for it.
  cnd <- tryCatch(
    as_duckdb_tibble(data.frame(x = 1:2, y = 1:2 + 2i)),
    error = identity
  )
  expect_s3_class(cnd, "error")
  expect_false(inherits(cnd, "duckplyr_error_rel_from_df"))
})

test_that("duckdb_rel_from_df() passes on the error of a closed connection", {
  drv <- duckdb::duckdb()
  con <- DBI::dbConnect(drv)
  DBI::dbDisconnect(con)
  withr::defer(duckdb::duckdb_shutdown(drv))

  local_mocked_bindings(get_default_duckdb_connection = function() con)

  # The column would be refused, but that is not what failed
  cnd <- expect_error(duckdb_rel_from_df(data.frame(a = 1:2, o = ordered(1:2))))
  expect_false(inherits(cnd, "duckplyr_error_rel_from_df"))
  expect_match(conditionMessage(cnd), "Invalid connection", fixed = TRUE)
})

test_that("rel_from_df_refusal() agrees with duckdb", {
  con <- get_default_duckdb_connection()
  tzone <- con@convert_opts$timezone_out

  cols <- list(
    lgl = TRUE,
    int = 1L,
    dbl = 1,
    chr = "a",
    lst = list(1),
    fct = factor("a"),
    ord = ordered("a"),
    date = as.Date("2024-03-08"),
    difftime = as.difftime(1, units = "secs"),
    hms = hms::hms(1),
    posixct_utc = as.POSIXct(1, tz = "UTC"),
    posixct_local = as.POSIXct(1),
    posixct_other = as.POSIXct(1, tz = "Europe/Zurich"),
    posixlt = as.POSIXlt(as.POSIXct(1, tz = "UTC")),
    df = data.frame(u = 1),
    tbl = tibble(u = 1),
    asis = I(1),
    classed = structure(1, class = "foo"),
    classed_two = structure(1, class = c("foo", "difftime")),
    vctr = vctrs::new_vctr(1),
    list_of = vctrs::list_of(1),
    version = numeric_version("1"),
    named = c(u = 1),
    named_fct = set_names(factor("a"), "u"),
    matrix = matrix(1),
    array = array(1, c(1, 1, 1)),
    attr = structure(1, label = "u")
  )

  refused_by_duckdb <- map_lgl(cols, function(col) {
    df <- vctrs::new_data_frame(list(x = col), n = 1L)
    tryCatch(
      {
        duckdb$rel_from_df(con, df)
        FALSE
      },
      error = function(cnd) {
        grepl("^Can't convert .* to relational[.]", conditionMessage(cnd))
      }
    )
  })
  refused <- !map_lgl(cols, function(col) {
    is.null(rel_from_df_refusal(col, tzone))
  })

  expect_identical(refused, refused_by_duckdb)
  # Guards the test itself: both outcomes occur
  expect_true(any(refused))
  expect_false(all(refused))
})

test_that("the fallback log has duckdb's error for a refused column", {
  dir <- withr::local_tempdir()
  withr::local_envvar(c(
    "DUCKPLYR_FALLBACK_COLLECT" = "1",
    "DUCKPLYR_FALLBACK_AUTOUPLOAD" = "0",
    "DUCKPLYR_FALLBACK_LOG_DIR" = dir
  ))
  withr::local_options(cli.width = 40)

  names <- c(
    "plain",
    "a long name with spaces that is wrapped at the width of the console, the_secret",
    "back`tick the_secret",
    "new\nline the_secret",
    "tab\tthe_secret",
    "brace{the_secret}"
  )

  for (name in names) {
    df <- vctrs::new_data_frame(
      set_names(list(1:2, ordered(c("x", "y"))), c("id", name))
    )
    duckplyr_filter(df, id > 1)
  }

  log <- unlist(map(list.files(dir, full.names = TRUE), readLines))
  messages <- map_chr(log, function(line) jsonlite::fromJSON(line)$message)

  expect_length(log, length(names))
  expect_false(any(grepl("the_secret", log, fixed = TRUE)))
  expect_identical(
    unname(messages),
    rep("Can't convert column `...2` to relational.", length(names))
  )
})

test_that("the remedy named for ordered factors works", {
  x <- factor(c("b", "a", "c", NA), levels = c("c", "a", "b"), ordered = TRUE)
  df <- data.frame(a = factor(x, ordered = FALSE))

  out <- as_duckdb_tibble(df) %>% arrange(a) %>% collect()

  expect_identical(out$a, sort(df$a, na.last = TRUE))
  expect_identical(levels(out$a), levels(x))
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
