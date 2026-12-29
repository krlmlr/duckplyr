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
  # Code that catches the error reads the field or calls conditionMessage()
  expect_identical(cnd$message, "Can't convert these columns to relational:")
  expect_match(
    conditionMessage(cnd),
    "Can't convert these columns to relational:\n.*`b` <ordered/factor>, an ordered factor\n.*`c`, a named vector\n"
  )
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

test_that("duckdb_rel_from_df() does not blame columns duckdb accepts", {
  # duckdb ignores the names of the class and tzone attributes
  df <- vctrs::new_data_frame(list(
    a = structure(
      c(1, 2),
      class = c("POSIXct", "POSIXt"),
      tzone = c(u = "UTC")
    ),
    b = structure(1:2, class = c(u = "Date")),
    c = ordered(c("x", "y"))
  ))

  cnd <- expect_error(
    as_duckdb_tibble(df),
    class = "duckplyr_error_rel_from_df"
  )
  expect_identical(cnd$cols, "c")

  expect_no_error(as_duckdb_tibble(df[c("a", "b")]))
})

test_that("duckdb_rel_from_df() passes on duckdb's error if the columns differ", {
  # As if duckdb had relaxed a rule that rel_from_df_refusal() still has:
  # the first column found here is not the one duckdb names
  local_mocked_bindings(
    rel_from_df_refusal = function(col, tzone) "of an unsupported class"
  )

  df <- data.frame(a = as.Date("2024-03-08"), b = ordered("x"))

  cnd <- expect_error(duckdb_rel_from_df(df))
  expect_false(inherits(cnd, "duckplyr_error_rel_from_df"))
  expect_identical(
    conditionMessage(cnd),
    "Can't convert column `b` to relational."
  )
})

test_that("duckdb_rel_from_df() gives a reason that fits the class", {
  cols <- list(
    ordered = ordered("a"),
    named = c(u = 1),
    named_date = structure(c(u = 1), class = "Date"),
    named_list = list(u = 1),
    posixlt = as.POSIXlt(as.POSIXct(1, tz = "UTC")),
    rcrd = vctrs::new_rcrd(list(u = 1)),
    matrix = matrix(1),
    posixct = as.POSIXct(1, tz = "Europe/Zurich"),
    classed = structure(1, class = "foo")
  )

  expect_snapshot({
    tzone <- get_default_duckdb_connection()@convert_opts$timezone_out
    map_chr(cols, rel_from_df_refusal, tzone = tzone)
  })
})

test_that("rel_from_df_refusal() agrees with duckdb", {
  con <- get_default_duckdb_connection()
  tzone <- con@convert_opts$timezone_out

  posixct <- function(...) {
    structure(1, class = c("POSIXct", "POSIXt"), ...)
  }

  cols <- list(
    lgl = TRUE,
    int = 1L,
    dbl = 1,
    chr = "a",
    lst = list(1),
    fct = factor("a"),
    ord = ordered("a"),
    ord_only = structure(1L, levels = "a", class = "ordered"),
    ord_reversed = structure(1L, levels = "a", class = c("factor", "ordered")),
    date = as.Date("2024-03-08"),
    difftime = as.difftime(1, units = "secs"),
    hms = hms::hms(1),
    posixct_utc = as.POSIXct(1, tz = "UTC"),
    posixct_local = as.POSIXct(1),
    posixct_other = as.POSIXct(1, tz = "Europe/Zurich"),
    posixct_gmt = as.POSIXct(1, tz = "GMT"),
    posixct_etc = as.POSIXct(1, tz = "Etc/UTC"),
    posixct_null = posixct(),
    posixct_empty = posixct(tzone = ""),
    posixct_three = posixct(tzone = c("Europe/Zurich", "CET", "CEST")),
    posixct_na = posixct(tzone = NA_character_),
    posixct_number = posixct(tzone = 1),
    posixct_named = posixct(tzone = c(u = "UTC")),
    posixct_reversed = structure(
      1,
      class = c("POSIXt", "POSIXct"),
      tzone = "UTC"
    ),
    posixlt = as.POSIXlt(as.POSIXct(1, tz = "UTC")),
    df = data.frame(u = 1),
    tbl = tibble(u = 1),
    data_table = structure(
      list(u = 1),
      class = c("data.table", "data.frame"),
      row.names = c(NA, -1L)
    ),
    asis = I(1),
    classed = structure(1, class = "foo"),
    classed_two = structure(1, class = c("foo", "difftime")),
    class_named = structure(1L, class = c(u = "Date")),
    vctr = vctrs::new_vctr(1),
    rcrd = vctrs::new_rcrd(list(u = 1)),
    list_of = vctrs::list_of(1),
    labelled = structure(
      1L,
      labels = c(u = 1L),
      class = c("haven_labelled", "vctrs_vctr", "integer")
    ),
    version = numeric_version("1"),
    named = c(u = 1),
    named_fct = set_names(factor("a"), "u"),
    named_date = structure(c(u = 1), class = "Date"),
    named_list = list(u = 1),
    matrix = matrix(1),
    array = array(1, c(1, 1, 1)),
    array_1d = array(1, 1),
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

test_that("rel_from_df_refusal() agrees with duckdb for integer64", {
  skip_if_not_installed("bit64")

  con <- get_default_duckdb_connection()
  col <- bit64::as.integer64(1)
  df <- vctrs::new_data_frame(list(x = col))

  expect_error(
    duckdb$rel_from_df(con, df),
    "^Can't convert .* to relational[.]"
  )
  expect_false(is.null(rel_from_df_refusal(col, "UTC")))
})

test_that("rel_from_df_refusal() agrees with duckdb for blob", {
  skip_if_not_installed("blob")

  con <- get_default_duckdb_connection()
  col <- blob::blob(as.raw(1))
  df <- vctrs::new_data_frame(list(x = col))

  expect_error(
    duckdb$rel_from_df(con, df),
    "^Can't convert .* to relational[.]"
  )
  expect_false(is.null(rel_from_df_refusal(col, "UTC")))
})

test_that("rel_from_df_refusal() agrees with duckdb for S4", {
  # Not setClass(), which would leave a class definition behind.
  # A bare S4 object has no attributes and is.object() is FALSE for it.
  col <- asS4(1:2)
  con <- get_default_duckdb_connection()
  df <- vctrs::new_data_frame(list(x = col))

  expect_error(
    duckdb$rel_from_df(con, df),
    "^Can't convert .* to relational[.]"
  )
  expect_false(is.null(rel_from_df_refusal(col, "UTC")))

  cnd <- expect_error(
    duckdb_rel_from_df(df),
    class = "duckplyr_error_rel_from_df"
  )
  expect_identical(cnd$reasons, "an S4 object")
})

test_that("duckdb_rel_from_df() finds a non-ASCII name in the C locale", {
  withr::local_locale(c(LC_CTYPE = "C"))

  df <- vctrs::new_data_frame(
    set_names(list(1:2, ordered(c("x", "y"))), c("a", "\u00e4\u00f6"))
  )

  expect_no_warning(
    cnd <- tryCatch(duckdb_rel_from_df(df), error = identity)
  )
  expect_s3_class(cnd, "duckplyr_error_rel_from_df")
  expect_identical(cnd$cols, "\u00e4\u00f6")
})

test_that("the fallback log has duckdb's error for a refused column", {
  dir <- withr::local_tempdir()
  withr::local_envvar(c(
    "DUCKPLYR_FALLBACK_COLLECT" = "1",
    "DUCKPLYR_FALLBACK_AUTOUPLOAD" = "0",
    "DUCKPLYR_FALLBACK_LOG_DIR" = dir,
    # The verbs below must fall back to dplyr
    "DUCKPLYR_FORCE" = ""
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
