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

test_that("duckdb_rel_from_df() says why a datetime is refused", {
  expect_snapshot(error = TRUE, {
    as_duckdb_tibble(data.frame(
      a = structure(1738971445, class = c("POSIXct", "POSIXt"))
    ))
    as_duckdb_tibble(data.frame(
      a = structure(1738971445, class = c("POSIXct", "POSIXt"), tzone = "")
    ))
    duckdb_tibble(
      a = 1,
      b = as.POSIXct("2025-02-07 23:37:25", tz = "Europe/Zurich")
    )
  })

  # Equivalent names of UTC are refused by duckdb, too
  expect_snapshot(error = TRUE, {
    duckdb_tibble(a = as.POSIXct("2025-02-07 23:37:25", tz = "GMT"))
  })

  # If another column is refused first, the error of duckdb for that column is shown
  cnd <- catch_cnd(duckdb_tibble(
    a = ordered("a"),
    b = as.POSIXct("2025-02-07 23:37:25", tz = "Europe/Zurich")
  ))
  expect_s3_class(cnd, "error")
  expect_match(conditionMessage(cnd), "`a`", fixed = TRUE)
  expect_no_match(conditionMessage(cnd), "Datetimes", fixed = TRUE)
})

test_that("datetimes outside UTC fall back to dplyr and keep their time zone", {
  skip_if_not_installed("lubridate")
  withr::local_timezone("Europe/Zurich")

  utc <- as.POSIXct("2025-02-07 23:37:25", tz = "UTC") + c(0, 5 * 3600)
  df <- data.frame(
    local = structure(as.numeric(utc), class = c("POSIXct", "POSIXt")),
    empty = structure(
      as.numeric(utc),
      class = c("POSIXct", "POSIXt"),
      tzone = ""
    ),
    zurich = lubridate::with_tz(utc, "Europe/Zurich"),
    new_york = lubridate::with_tz(utc, "America/New_York")
  )

  out <- duckplyr_mutate(
    df,
    across(
      everything(),
      list(
        hour = ~ lubridate::hour(.x),
        wday = ~ lubridate::wday(.x),
        date = ~ as.Date(.x),
        format = ~ format(.x, "%H:%M"),
        strftime = ~ strftime(.x, "%H:%M")
      )
    )
  )
  exp <- dplyr::mutate(
    df,
    across(
      everything(),
      list(
        hour = ~ lubridate::hour(.x),
        wday = ~ lubridate::wday(.x),
        date = ~ as.Date(.x),
        format = ~ format(.x, "%H:%M"),
        strftime = ~ strftime(.x, "%H:%M")
      )
    )
  )

  expect_identical(out, exp)
  expect_identical(lapply(out[names(df)], attributes), lapply(df, attributes))
  # Different from the results in UTC, which DuckDB would compute
  expect_identical(out$local_hour, c(0L, 5L))
  expect_identical(out$new_york_hour, c(18L, 23L))

  # DuckDB is not involved
  withr::local_envvar(DUCKPLYR_FORCE = "TRUE")
  expect_error(duckplyr_mutate(df, a = 1), "Datetimes must be in the time zone")
})

test_that("datetimes in UTC give the dplyr result in another local time zone", {
  skip_if_not_installed("lubridate")
  withr::local_timezone("Europe/Zurich")

  # Friday and Saturday in UTC, both on Saturday in the local time zone
  utc <- as.POSIXct("2025-02-07 23:37:25", tz = "UTC") + c(0, 5 * 3600)
  df <- tibble(a = utc, d = as.Date(utc))
  duck <- duckdb_tibble(a = utc, d = as.Date(utc), .prudence = "stingy")

  expect_identical(collect(duck), df)

  out <- duck %>%
    mutate(wday = lubridate::wday(a), day = strftime(d, "%d %H:%M")) %>%
    collect()
  exp <- df %>%
    mutate(wday = lubridate::wday(a), day = strftime(d, "%d %H:%M"))

  # FIXME: wday() is an integer here and a double in lubridate
  expect_equal(out, exp)
  expect_identical(out[c("a", "d", "day")], exp[c("a", "d", "day")])
  expect_identical(out$wday, c(6L, 7L))

  # strftime() formats a datetime in the local time zone, DuckDB would use UTC
  expect_snapshot(error = TRUE, {
    duck %>% mutate(time = strftime(a, "%H:%M"))
  })

  lavish <- duckdb_tibble(a = utc)
  expect_identical(
    lavish %>% mutate(time = strftime(a, "%H:%M")) %>% collect(),
    df["a"] %>% mutate(time = strftime(a, "%H:%M"))
  )
  expect_identical(strftime(utc, "%H:%M"), c("00:37", "05:37"))
})

test_that("datetimes read from Parquet give the dplyr result in another local time zone", {
  skip_if_not_installed("lubridate")
  withr::local_timezone("Europe/Zurich")

  utc <- as.POSIXct("2025-02-07 23:37:25", tz = "UTC") + c(0, 5 * 3600)
  df <- tibble(a = utc, d = as.Date(utc))

  # Written as TIMESTAMP, without a time zone
  path_parquet <- withr::local_tempfile(fileext = ".parquet")
  compute_parquet(duckdb_tibble(a = utc, d = as.Date(utc)), path_parquet)
  duck <- read_parquet_duckdb(path_parquet, prudence = "stingy")

  expect_identical(collect(duck), df)

  out <- duck %>%
    mutate(wday = lubridate::wday(a), day = strftime(d, "%d %H:%M")) %>%
    collect()
  exp <- df %>%
    mutate(wday = lubridate::wday(a), day = strftime(d, "%d %H:%M"))

  # FIXME: wday() is an integer here and a double in lubridate
  expect_equal(out, exp)
  expect_identical(out[c("a", "d", "day")], exp[c("a", "d", "day")])

  expect_snapshot(error = TRUE, {
    duck %>% mutate(time = strftime(a, "%H:%M"))
  })

  lavish <- read_parquet_duckdb(path_parquet, prudence = "lavish")
  expect_identical(
    lavish %>% mutate(time = strftime(a, "%H:%M")) %>% collect(),
    df %>% mutate(time = strftime(a, "%H:%M"))
  )
})

test_that("datetimes with a time zone read from Parquet keep their points in time", {
  skip_if_not_installed("arrow")
  withr::local_timezone("Europe/Zurich")

  utc <- as.POSIXct("2025-02-07 23:37:25", tz = "UTC") + c(0, 5 * 3600)
  zurich <- utc
  attr(zurich, "tzone") <- "Europe/Zurich"

  # Written as TIMESTAMP WITH TIME ZONE
  path_parquet <- withr::local_tempfile(fileext = ".parquet")
  arrow::write_parquet(data.frame(a = zurich), path_parquet)
  duck <- read_parquet_duckdb(path_parquet, prudence = "lavish")

  # The duckdb package returns such a column with `tzone = "UTC"`
  # before the ICU extension is loaded into the connection,
  # and with the time zone of the DuckDB session, the local one, afterwards.
  # Only the points in time are the same in both cases.
  out <- collect(duck)
  expect_s3_class(out$a, "POSIXct")
  expect_identical(as.numeric(out$a), as.numeric(utc))

  expect_identical(
    duck %>% mutate(time = strftime(a, "%H:%M")) %>% pull(time),
    c("00:37", "05:37")
  )
})
