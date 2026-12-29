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

test_that("a list column as a key falls back to dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  # Under devtools::load_all(), the first translation of a function call
  # in a session fails for an unrelated reason, get it out of the way
  suppressMessages(summarise(duckdb_tibble(a = 1), n = n()))

  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, 'x', MAP {'b': 1}, [2]), ",
    "(2, 'y', NULL, NULL), ",
    "(3, 'x', MAP([]::VARCHAR[], []::INTEGER[]), []::INTEGER[]), ",
    "(4, 'y', MAP {'a': 2, 'c': NULL}, [1, NULL]), ",
    "(5, 'x', MAP {'b': 1}, [2]), ",
    "(6, 'y', NULL, NULL)",
    ") t(id, g, m, l)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))
  ref <- collect(read_parquet_duckdb(path))

  verbs <- list(
    function(d) distinct(d, m),
    function(d) distinct(d, m, .keep_all = TRUE),
    function(d) distinct(select(d, g, m)),
    function(d) summarise(d, n = n(), .by = m),
    function(d) summarise(d, n = n(), .by = c(g, l)),
    function(d) mutate(d, n = n(), .by = m),
    function(d) summarise(d, n = n_distinct(m)),
    function(d) union(select(d, m), select(d, m))
  )

  for (source in c("parquet", "sql")) {
    df <- switch(
      source,
      parquet = read_parquet_duckdb(path, prudence = "lavish"),
      sql = read_sql_duckdb(sql, prudence = "lavish")
    )
    stingy <- switch(
      source,
      parquet = read_parquet_duckdb(path, prudence = "stingy"),
      sql = read_sql_duckdb(sql, prudence = "stingy")
    )

    for (verb in verbs) {
      # The fallback emits further messages from the verbs it calls
      suppressMessages({
        expect_message(out <- verb(df), "list column `[ml]`")
        expect_equal(collect(out), verb(ref))
      })
      withr::with_envvar(c(DUCKPLYR_FALLBACK_INFO = FALSE), {
        # Set operations on a stingy frame already fail
        # when the column types are compared
        expect_error(verb(stingy), "stingy|Materialization is disabled")
      })
    }
  }

  expect_snapshot({
    out <- distinct(df, m)
    out <- summarise(df, n = n(), .by = m)
    out <- mutate(df, n = n(), .by = m)
    out <- summarise(df, n = n_distinct(m))
  })
  expect_snapshot(error = TRUE, {
    summarise(stingy, n = n(), .by = m)
  })
})

test_that("joins and set operations by a list column equal dplyr", {
  # Not guarded: dplyr on separately collected inputs is not reliable for these,
  # vctrs matches list elements including the order of their attributes.
  # The row order is only guaranteed with this setting.
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = TRUE)

  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, MAP {'b': 1}, [2]), ",
    "(2, NULL, NULL), ",
    "(3, MAP([]::VARCHAR[], []::INTEGER[]), []::INTEGER[]), ",
    "(4, MAP {'a': 2, 'c': NULL}, [1, NULL]), ",
    "(5, MAP {'b': 1}, [2])",
    ") t(id, m, l)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))
  ref <- collect(read_parquet_duckdb(path))

  verbs <- list(
    function(d) inner_join(d, select(filter(d, id <= 2), m), by = "m"),
    function(d) semi_join(d, select(filter(d, id <= 2), l), by = "l"),
    function(d) anti_join(d, select(filter(d, id <= 2), m), by = "m"),
    function(d) intersect(select(d, m), select(filter(d, id <= 2), m)),
    function(d) setdiff(select(d, l), select(filter(d, id <= 2), l)),
    function(d) symdiff(select(d, m), select(filter(d, id <= 2), m))
  )

  for (prudence in c("lavish", "thrifty")) {
    for (source in c("parquet", "sql")) {
      for (verb in verbs) {
        df <- switch(
          source,
          parquet = read_parquet_duckdb(path, prudence = prudence),
          sql = read_sql_duckdb(sql, prudence = prudence)
        )
        expect_equal(collect(verb(df)), verb(ref))
      }
    }
  }
})

test_that("arrange() by a list column falls back to dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  # Under devtools::load_all(), the first translation of a function call
  # in a session fails for an unrelated reason, get it out of the way
  suppressMessages(summarise(duckdb_tibble(a = 1), n = n()))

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

  # Under devtools::load_all(), the first translation of a function call
  # in a session fails for an unrelated reason, get it out of the way
  suppressMessages(summarise(duckdb_tibble(a = 1), n = n()))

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

  # Under devtools::load_all(), the first translation of a function call
  # in a session fails for an unrelated reason, get it out of the way
  suppressMessages(summarise(duckdb_tibble(a = 1), n = n()))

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

  # Under devtools::load_all(), the first translation of a function call
  # in a session fails for an unrelated reason, get it out of the way
  suppressMessages(summarise(duckdb_tibble(a = 1), n = n()))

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

    y <- select(filter(df, id == 2), s)
    y_ref <- select(filter(ref, id == 2), s)
    verbs <- list(
      function(d, y) summarise(d, n = n(), .by = s),
      function(d, y) mutate(d, n = n(), .by = s),
      function(d, y) summarise(d, n = n_distinct(s)),
      # A logical matrix in dplyr
      function(d, y) mutate(d, na = is.na(s)),
      function(d, y) inner_join(d, y, by = "s"),
      function(d, y) semi_join(d, y, by = "s"),
      function(d, y) union(select(d, s), y),
      function(d, y) intersect(select(d, s), y),
      function(d, y) setdiff(select(d, s), y),
      function(d, y) symdiff(select(d, s), y)
    )
    for (verb in verbs) {
      suppressMessages({
        expect_message(out <- verb(df, y), msg)
        expect_equal(collect(out), verb(ref, y_ref))
      })
    }

    # DuckDB would keep the structs with only NULL fields
    suppressMessages({
      expect_equal(nrow(setdiff(select(df, s), y)), 4)
      expect_equal(nrow(intersect(select(df, s), y)), 1)
      expect_equal(nrow(summarise(df, n = n(), .by = s)), 5)
      expect_equal(collect(summarise(df, n = n_distinct(s)))$n, 5L)
      expect_equal(nrow(semi_join(df, y, by = "s")), 4)
    })
  }
})

test_that("a STRUCT inside a list column as a key falls back to dplyr", {
  withr::local_envvar(DUCKPLYR_FALLBACK_INFO = TRUE, DUCKPLYR_FORCE = FALSE)

  # Under devtools::load_all(), the first translation of a function call
  # in a session fails for an unrelated reason, get it out of the way
  suppressMessages(summarise(duckdb_tibble(a = 1), n = n()))

  # A NULL struct and a struct with only NULL fields are the same in R
  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, [{'a': 1, 'b': 'x'}]), ",
    "(2, [NULL]), ",
    "(3, [{'a': NULL, 'b': NULL}])",
    ") t(id, l)"
  )
  path <- withr::local_tempfile(fileext = ".parquet")
  db_exec(paste0("COPY (", sql, ") TO '", path, "'"))
  ref <- collect(read_parquet_duckdb(path))

  for (source in c("parquet", "sql")) {
    df <- switch(
      source,
      parquet = read_parquet_duckdb(path, prudence = "lavish"),
      sql = read_sql_duckdb(sql, prudence = "lavish")
    )
    msg <- "list column `l`"
    suppressMessages({
      expect_message(out <- distinct(df, l), msg)
      expect_equal(collect(out), distinct(ref, l))
      expect_equal(nrow(out), 2)
      expect_message(out <- distinct(select(df, l)), msg)
      expect_equal(collect(out), distinct(select(ref, l)))
      expect_message(out <- count(df, l), msg)
      expect_equal(collect(out), count(ref, l))
      expect_message(out <- summarise(df, n = n(), .by = l), msg)
      expect_equal(collect(out), summarise(ref, n = n(), .by = l))
    })
  }
})

test_that("set operations by a STRUCT column with a list field raise an error", {
  # Neither DuckDB nor the dplyr fallback compares such rows reliably
  # once one input has been materialized
  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, {'a': 1, 'm': MAP {'b': 1}}), ",
    "(2, {'a': 2, 'm': MAP {'c': 2}}), ",
    "(3, {'a': 3, 'm': NULL})",
    ") t(id, s)"
  )

  for (prudence in c("lavish", "thrifty", "stingy")) {
    x <- select(read_sql_duckdb(sql, prudence = prudence), s)
    y <- select(filter(read_sql_duckdb(sql, prudence = prudence), id <= 2), s)

    msg <- "data frame column `s`, it contains a list column"
    expect_error(intersect(x, y), msg)
    expect_error(setdiff(x, y), msg)
    expect_error(symdiff(x, y), msg)
  }

  expect_snapshot(error = TRUE, {
    intersect(x, y)
  })
})

test_that("joins by a STRUCT column with a list field equal dplyr", {
  skip(paste0(
    "Known defect, also without duckplyr's guard: ",
    "the dplyr fallback does not match MAP values after one input is materialized"
  ))

  sql <- paste0(
    "SELECT * FROM (VALUES ",
    "(1, {'a': 1, 'm': MAP {'b': 1}}), ",
    "(2, {'a': 2, 'm': MAP {'c': 2}}), ",
    "(3, {'a': 3, 'm': NULL}), ",
    "(4, {'a': 1, 'm': MAP {'b': 1}})",
    ") t(id, s)"
  )
  ref <- collect(read_sql_duckdb(sql))
  y_ref <- select(filter(ref, id <= 2), s)

  x <- read_sql_duckdb(sql)
  nrow(x)
  y <- select(filter(x, id <= 2), s)

  expect_equal(
    collect(inner_join(x, y, by = "s")),
    inner_join(ref, y_ref, by = "s")
  )
  expect_equal(
    collect(semi_join(x, y, by = "s")),
    semi_join(ref, y_ref, by = "s")
  )
  expect_equal(
    collect(anti_join(x, y, by = "s")),
    anti_join(ref, y_ref, by = "s")
  )
})
