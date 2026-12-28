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
    }
  }
})

test_that("arrange() by a MAP or list column falls back to dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, MAP {'b': 1}), (2, NULL), (3, MAP([]::VARCHAR[], []::INTEGER[])), (4, MAP {'a': 2})",
    ") t(id, m)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))

  df <- read_parquet_duckdb(path, prudence = "lavish")
  ref <- collect(df)

  expect_snapshot({
    out <- arrange(df, m)
  })
  expect_equal(collect(out), arrange(ref, m))

  expect_snapshot({
    out <- arrange(df, desc(m), id)
  })
  expect_equal(collect(out), arrange(ref, desc(m), id))

  # DuckDB would sort the empty map first
  expect_equal(out$id, c(4, 3, 1, 2))

  expect_snapshot(error = TRUE, {
    arrange(read_parquet_duckdb(path, prudence = "stingy"), m)
  })

  df_list <- duckdb_tibble(id = 1:3, l = list(2L, NULL, integer()))
  expect_snapshot({
    out <- arrange(df_list, l)
  })
  expect_equal(
    collect(out),
    arrange(tibble(id = 1:3, l = list(2L, NULL, integer())), l)
  )
})

test_that("is.na() on a MAP or list column falls back to dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, MAP {'b': 1}), (2, NULL), (3, MAP([]::VARCHAR[], []::INTEGER[]))",
    ") t(id, m)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))

  df <- read_parquet_duckdb(path, prudence = "lavish")
  ref <- collect(df)

  expect_snapshot({
    out <- mutate(df, na = is.na(m))
  })
  expect_equal(collect(out), mutate(ref, na = is.na(m)))

  # DuckDB would treat the NULL map as missing
  expect_equal(out$na, c(FALSE, FALSE, FALSE))

  expect_snapshot({
    out <- filter(df, !is.na(m))
  })
  expect_equal(collect(out), filter(ref, !is.na(m)))

  expect_snapshot(error = TRUE, {
    mutate(read_parquet_duckdb(path, prudence = "stingy"), na = is.na(m))
  })
  expect_error(
    filter(read_parquet_duckdb(path, prudence = "stingy"), is.na(m)),
    "stingy"
  )

  df_list <- duckdb_tibble(id = 1:3, l = list(2L, NULL, NA_integer_))
  expect_snapshot({
    out <- mutate(df_list, na = is.na(l))
  })
  expect_equal(out$na, c(FALSE, FALSE, TRUE))
})
