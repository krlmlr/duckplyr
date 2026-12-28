# https://github.com/tidyverse/duckplyr/issues/697

test_that("read_sql_duckdb() reads the MAP(BLOB, BLOB) column of parquet_metadata()", {
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (SELECT 42 AS i, 84 AS j) TO '", path, "'"))
  sql <- paste0("SELECT * FROM parquet_metadata('", path, "')")

  con <- DBI::dbConnect(duckdb::duckdb())
  withr::defer(DBI::dbDisconnect(con))
  ref <- DBI::dbGetQuery(con, sql)

  for (prudence in c("lavish", "thrifty", "stingy")) {
    out <- collect(read_sql_duckdb(sql, prudence = prudence))
    expect_equal(as.data.frame(out), ref)

    # An empty MAP(BLOB, BLOB) per row
    expect_equal(
      out$key_value_metadata,
      rep(list(data.frame(key = I(list()), value = I(list()))), 2),
      ignore_attr = "class"
    )
  }
})

test_that("read_sql_duckdb() converts MAP values", {
  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, MAP {'a': 1, 'b': NULL}), ",
    "(2, NULL), ",
    "(3, MAP([]::VARCHAR[], []::INTEGER[]))",
    ") t(id, m)"
  )
  m <- list(
    data.frame(key = c("a", "b"), value = c(1L, NA)),
    NULL,
    data.frame(key = character(), value = integer())
  )

  for (prudence in c("lavish", "thrifty", "stingy")) {
    out <- collect(read_sql_duckdb(sql, prudence = prudence))
    expect_identical(out$id, 1:3)
    expect_equal(out$m, m)
  }
})

test_that("read_sql_duckdb() converts MAP with other key and value types", {
  out <- collect(read_sql_duckdb(paste0(
    "SELECT ",
    "MAP {1: 'x', 2: NULL} AS int_chr, ",
    "MAP {'a'::BLOB: 'b'::BLOB} AS blob_blob, ",
    "MAP {DATE '2020-01-01': {'x': 1, 'y': 'a'}} AS date_struct, ",
    "MAP {'a': MAP {1: [1, 2]}} AS nested"
  )))

  expect_equal(
    out$int_chr,
    list(data.frame(key = 1:2, value = c("x", NA)))
  )

  blob_blob <- data.frame(key = NA, value = NA)
  blob_blob$key <- list(charToRaw("a"))
  blob_blob$value <- list(charToRaw("b"))
  expect_equal(out$blob_blob, list(blob_blob))

  date_struct <- data.frame(key = as.Date("2020-01-01"))
  date_struct$value <- data.frame(x = 1L, y = "a")
  expect_equal(out$date_struct, list(date_struct))

  inner <- data.frame(key = 1L)
  inner$value <- list(1:2)
  nested <- data.frame(key = "a")
  nested$value <- list(inner)
  expect_equal(out$nested, list(nested))
})

test_that("verbs carry a MAP column like dplyr on the collected data", {
  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, 'x', MAP {'a': 1}), ",
    "(2, 'y', NULL), ",
    "(3, 'x', MAP([]::VARCHAR[], []::INTEGER[])), ",
    "(4, 'y', MAP {'b': 2, 'c': NULL}), ",
    "(1, 'x', MAP {'a': 1})",
    ") t(id, g, m)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))

  ref <- collect(read_parquet_duckdb(path))
  expect_equal(
    ref$m,
    list(
      data.frame(key = "a", value = 1L),
      NULL,
      data.frame(key = character(), value = integer()),
      data.frame(key = c("b", "c"), value = c(2L, NA)),
      data.frame(key = "a", value = 1L)
    )
  )

  other_ref <- tibble(id = c(1, 2, 5), z = c("a", "b", "c"))

  # The row order of distinct() and of joins is only guaranteed
  # with DUCKPLYR_OUTPUT_ORDER
  by_id <- function(x) {
    x <- collect(x)
    x[order(x$id), ]
  }

  for (prudence in c("lavish", "thrifty", "stingy")) {
    other <- duckdb_tibble(!!!other_ref, .prudence = prudence)

    for (source in c("parquet", "sql")) {
      df <- switch(
        source,
        parquet = read_parquet_duckdb(path, prudence = prudence),
        sql = read_sql_duckdb(sql, prudence = prudence)
      )

      expect_equal(collect(df), ref)
      expect_equal(collect(compute(df)), ref)
      expect_equal(collect(select(df, m, id)), select(ref, m, id))
      expect_equal(collect(filter(df, id > 1)), filter(ref, id > 1))
      expect_equal(
        collect(mutate(df, id2 = id + 1)),
        mutate(ref, id2 = id + 1)
      )
      expect_equal(
        collect(arrange(df, desc(id), g)),
        arrange(ref, desc(id), g)
      )
      expect_equal(collect(head(df, 2)), head(ref, 2))
      expect_equal(by_id(distinct(df)), by_id(distinct(ref)))
      expect_equal(
        by_id(distinct(df, id, .keep_all = TRUE)),
        by_id(distinct(ref, id, .keep_all = TRUE))
      )
      expect_equal(
        by_id(left_join(df, other, by = "id")),
        by_id(left_join(ref, other_ref, by = "id"))
      )
      expect_equal(
        by_id(inner_join(other, df, by = "id")),
        by_id(inner_join(other_ref, ref, by = "id"))
      )
      expect_equal(
        by_id(full_join(df, other, by = "id")),
        by_id(full_join(ref, other_ref, by = "id"))
      )
      expect_equal(
        by_id(semi_join(df, other, by = "id")),
        by_id(semi_join(ref, other_ref, by = "id"))
      )
      expect_equal(
        by_id(right_join(df, other, by = "id")),
        by_id(right_join(ref, other_ref, by = "id"))
      )
      expect_equal(
        by_id(anti_join(df, other, by = "id")),
        by_id(anti_join(ref, other_ref, by = "id"))
      )
      expect_equal(collect(count(df, g)), count(ref, g))
      expect_equal(
        collect(arrange(summarise(df, n = n(), .by = g), g)),
        arrange(summarise(ref, n = n(), .by = g), g)
      )
      expect_equal(
        collect(mutate(df, prev = lag(m))),
        mutate(ref, prev = lag(m))
      )
      # Set operations on a stingy frame with a list column
      # fail when the column types are compared
      if (prudence != "stingy") {
        expect_equal(collect(union_all(df, df)), union_all(ref, ref))
      }
    }
  }
})

test_that("a MAP column as a key gives the same rows as dplyr", {
  # The row order of these verbs is only guaranteed with this setting
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = TRUE)

  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, 'x', MAP {'b': 1}), ",
    "(2, 'y', NULL), ",
    "(3, 'x', MAP([]::VARCHAR[], []::INTEGER[])), ",
    "(4, 'y', MAP {'a': 2, 'c': NULL}), ",
    "(5, 'x', MAP {'b': 1}), ",
    "(6, 'y', NULL)",
    ") t(id, g, m)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))
  ref <- collect(read_parquet_duckdb(path))

  for (prudence in c("lavish", "thrifty", "stingy")) {
    for (source in c("parquet", "sql")) {
      df <- switch(
        source,
        parquet = read_parquet_duckdb(path, prudence = prudence),
        sql = read_sql_duckdb(sql, prudence = prudence)
      )

      expect_equal(collect(distinct(df, m)), distinct(ref, m))
      expect_equal(
        collect(distinct(df, m, .keep_all = TRUE)),
        distinct(ref, m, .keep_all = TRUE)
      )
      expect_equal(
        collect(summarise(df, n = n(), .by = m)),
        summarise(ref, n = n(), .by = m)
      )
      expect_equal(
        collect(inner_join(
          df,
          distinct(select(df, m, g2 = g)),
          by = "m",
          relationship = "many-to-many"
        )),
        inner_join(
          ref,
          distinct(select(ref, m, g2 = g)),
          by = "m",
          relationship = "many-to-many"
        )
      )
    }
  }
})

test_that("arrange() by a list column falls back to dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, MAP {'b': 1}, [2], 'b'::BLOB), ",
    "(2, NULL, NULL, NULL), ",
    "(3, MAP([]::VARCHAR[], []::INTEGER[]), []::INTEGER[], ''::BLOB), ",
    "(4, MAP {'a': 2}, [1, NULL], 'a'::BLOB)",
    ") t(id, m, l, b)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))
  ref <- collect(read_parquet_duckdb(path))

  df <- read_parquet_duckdb(path, prudence = "lavish")
  expect_snapshot({
    out <- arrange(df, m)
  })
  expect_equal(collect(out), arrange(ref, m))

  # DuckDB would sort the empty map first
  suppressMessages(
    expect_equal(collect(arrange(df, desc(m), id))$id, c(4, 3, 1, 2))
  )

  expect_snapshot(error = TRUE, {
    arrange(read_parquet_duckdb(path, prudence = "stingy"), m)
  })

  for (source in c("parquet", "sql")) {
    df <- switch(
      source,
      parquet = read_parquet_duckdb(path, prudence = "lavish"),
      sql = read_sql_duckdb(sql, prudence = "lavish")
    )

    expect_message(out <- arrange(df, m), "sort by list column `m`")
    expect_equal(collect(out), arrange(ref, m))
    expect_message(out <- arrange(df, desc(m), id), "sort by list column `m`")
    expect_equal(collect(out), arrange(ref, desc(m), id))
    expect_message(
      out <- arrange(df, desc(.data$m)),
      "sort by list column `m`"
    )
    expect_equal(collect(out), arrange(ref, desc(.data$m)))
    expect_message(out <- arrange(df, l), "sort by list column `l`")
    expect_equal(collect(out), arrange(ref, l))
    expect_message(out <- arrange(df, b), "sort by list column `b`")
    expect_equal(collect(out), arrange(ref, b))

    # Other forms do not translate at all
    suppressMessages({
      expect_equal(collect(arrange(df, .data$m)), arrange(ref, .data$m))
      expect_equal(collect(arrange(df, (m))), arrange(ref, (m)))
      expect_equal(
        collect(arrange(df, .data[["m"]])),
        arrange(ref, .data[["m"]])
      )
    })
  }

  df_list <- duckdb_tibble(id = 1:3, l = list(2L, NULL, integer()))
  expect_message(out <- arrange(df_list, l), "sort by list column `l`")
  expect_equal(
    collect(out),
    arrange(tibble(id = 1:3, l = list(2L, NULL, integer())), l)
  )
})

test_that("count() by a list column falls back to dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, 'x', MAP {'b': 1}, [2], 'b'::BLOB), ",
    "(2, 'y', NULL, NULL, NULL), ",
    "(3, 'x', MAP([]::VARCHAR[], []::INTEGER[]), []::INTEGER[], ''::BLOB), ",
    "(4, 'y', MAP {'a': 2}, [1, NULL], 'a'::BLOB), ",
    "(5, 'x', MAP {'b': 1}, [2], 'b'::BLOB)",
    ") t(id, g, m, l, b)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))
  ref <- collect(read_parquet_duckdb(path))

  df <- read_parquet_duckdb(path, prudence = "lavish")
  expect_snapshot({
    out <- count(df, m)
  })
  expect_equal(collect(out), count(ref, m))

  # DuckDB would put the empty map first
  expect_equal(collect(out)$n, c(2L, 1L, 1L, 1L))

  expect_snapshot(error = TRUE, {
    count(read_parquet_duckdb(path, prudence = "stingy"), m)
  })

  for (source in c("parquet", "sql")) {
    df <- switch(
      source,
      parquet = read_parquet_duckdb(path, prudence = "lavish"),
      sql = read_sql_duckdb(sql, prudence = "lavish")
    )

    # The fallback emits further messages from the verbs it calls
    suppressMessages({
      expect_message(out <- count(df, m), "count by list column `m`")
      expect_equal(collect(out), count(ref, m))
      expect_message(out <- count(df, g, m), "count by list column `m`")
      expect_equal(collect(out), count(ref, g, m))
      expect_message(out <- count(df, l), "count by list column `l`")
      expect_equal(collect(out), count(ref, l))
      # A BLOB column is a list of raw vectors
      expect_message(out <- count(df, b), "count by list column `b`")
      expect_equal(collect(out), count(ref, b))
    })
  }
})

test_that("is.na() on a list column falls back to dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, MAP {'b': 1}, [2]), ",
    "(2, NULL, NULL), ",
    "(3, MAP([]::VARCHAR[], []::INTEGER[]), []::INTEGER[])",
    ") t(id, m, l)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))
  ref <- collect(read_parquet_duckdb(path))

  df <- read_parquet_duckdb(path, prudence = "lavish")
  expect_snapshot({
    out <- mutate(df, na = is.na(m))
  })
  expect_equal(collect(out), mutate(ref, na = is.na(m)))

  # DuckDB would treat the NULL map as missing
  expect_equal(collect(out)$na, c(FALSE, FALSE, FALSE))

  expect_snapshot(error = TRUE, {
    mutate(read_parquet_duckdb(path, prudence = "stingy"), na = is.na(m))
  })

  # filter() on a stingy frame fails too.
  # It reports "Materialization is disabled" as the cause for every failed translation,
  # so only the error is checked, without the fallback message.
  withr::with_envvar(c(DUCKPLYR_FALLBACK_INFO = FALSE), {
    expect_error(
      filter(read_parquet_duckdb(path, prudence = "stingy"), is.na(m)),
      "stingy"
    )
  })

  msg <- "translate `is.na\\(\\)` for list column"
  for (source in c("parquet", "sql")) {
    df <- switch(
      source,
      parquet = read_parquet_duckdb(path, prudence = "lavish"),
      sql = read_sql_duckdb(sql, prudence = "lavish")
    )

    expect_message(out <- filter(df, is.na(m)), msg)
    expect_equal(collect(out), filter(ref, is.na(m)))
    expect_equal(nrow(out), 0)
    expect_message(out <- filter(df, !is.na(m)), msg)
    expect_equal(collect(out), filter(ref, !is.na(m)))
    expect_message(out <- filter(df, is.na(.data$m)), msg)
    expect_equal(collect(out), filter(ref, is.na(.data$m)))
    expect_message(out <- filter(df, is.na((m))), msg)
    expect_equal(collect(out), filter(ref, is.na((m))))
    expect_message(out <- mutate(df, na = is.na((.data$m))), msg)
    expect_equal(collect(out), mutate(ref, na = is.na((.data$m))))
    expect_message(out <- filter(df, is.na(l)), msg)
    expect_equal(collect(out), filter(ref, is.na(l)))

    # This form does not translate at all
    suppressMessages(
      expect_equal(
        collect(filter(df, is.na(.data[["m"]]))),
        filter(ref, is.na(.data[["m"]]))
      )
    )
  }

  df_list <- duckdb_tibble(id = 1:3, l = list(2L, NULL, NA_integer_))
  expect_message(out <- mutate(df_list, na = is.na(l)), msg)
  expect_equal(collect(out)$na, c(FALSE, FALSE, TRUE))
})

test_that("a STRUCT column as a key falls back to dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  # A NULL struct and a struct with only NULL fields
  # are the same row of a data frame column in R
  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, {'a': 2, 'b': 'u'}), ",
    "(2, NULL), ",
    "(3, {'a': NULL, 'b': NULL}), ",
    "(4, {'a': 1, 'b': NULL}), ",
    "(5, {'a': NULL, 'b': NULL}), ",
    "(6, {'a': 1, 'b': 'a'}), ",
    "(7, {'a': NULL, 'b': 'a'}), ",
    "(8, NULL)",
    ") t(id, s)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))
  ref <- collect(read_parquet_duckdb(path))

  df <- read_parquet_duckdb(path, prudence = "lavish")
  expect_snapshot({
    out <- arrange(df, s)
  })
  expect_equal(collect(out), arrange(ref, s))

  # DuckDB would sort the structs with only NULL fields before the NULL structs
  expect_equal(collect(out)$id, c(6, 4, 1, 7, 2, 3, 5, 8))

  expect_snapshot({
    out <- count(df, s)
  })
  expect_equal(collect(out), count(ref, s))

  # DuckDB would count the NULL structs on their own
  expect_equal(collect(out)$n, c(1L, 1L, 1L, 1L, 4L))

  expect_snapshot({
    out <- distinct(df, s)
  })
  expect_equal(collect(out), distinct(ref, s))
  expect_equal(nrow(out), 5)

  expect_snapshot(error = TRUE, {
    arrange(read_parquet_duckdb(path, prudence = "stingy"), s)
  })

  for (source in c("parquet", "sql")) {
    df <- switch(
      source,
      parquet = read_parquet_duckdb(path, prudence = "lavish"),
      sql = read_sql_duckdb(sql, prudence = "lavish")
    )

    msg <- "data frame column `s`"
    # The fallback emits further messages from the verbs it calls
    suppressMessages({
      expect_message(out <- arrange(df, s), msg)
      expect_equal(collect(out), arrange(ref, s))
      expect_message(out <- arrange(df, desc(s)), msg)
      expect_equal(collect(out), arrange(ref, desc(s)))
      expect_message(out <- count(df, s), msg)
      expect_equal(collect(out), count(ref, s))
      expect_message(out <- distinct(df, s), msg)
      expect_equal(collect(out), distinct(ref, s))
      expect_message(out <- distinct(df, s, .keep_all = TRUE), msg)
      expect_equal(collect(out), distinct(ref, s, .keep_all = TRUE))
      expect_message(out <- distinct(select(df, s)), msg)
      expect_equal(collect(out), distinct(select(ref, s)))
    })
  }
})
