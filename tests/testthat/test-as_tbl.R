test_that("as_tbl()", {
  skip_if_not_installed("dbplyr")

  df <- duckdb_tibble(a = 1L)

  tbl <- as_tbl(df)
  expect_s3_class(tbl, "tbl_dbi")
  expect_equal(collect(tbl), tibble(a = 1L))

  sql <- dbplyr::sql_render(tbl)

  out <-
    tbl %>%
    mutate(b = sql("a + 1")) %>%
    as_duckdb_tibble()

  expect_s3_class(out, "duckplyr_df")
  expect_equal(head(out), duckdb_tibble(a = 1L, b = 2L))

  # Test destruction of underlying view
  expect_equal(
    DBI::dbGetQuery(get_default_duckdb_connection(), sql),
    data.frame(a = 1L)
  )

  rm(tbl)
  gc()

  # The duckplyr frame keeps the view alive
  expect_equal(
    DBI::dbGetQuery(get_default_duckdb_connection(), sql),
    data.frame(a = 1L)
  )
  expect_equal(collect(out), tibble(a = 1L, b = 2L))
})

test_that("as_tbl() drops the view when the table is gone", {
  skip_if_not_installed("dbplyr")

  con <- get_default_duckdb_connection()

  tbl <- as_tbl(duckdb_tibble(a = 1L))
  name <- as.character(dbplyr::remote_name(tbl))
  expect_true(DBI::dbExistsTable(con, name))

  rm(tbl)
  gc()

  expect_false(DBI::dbExistsTable(con, name))
})

test_that("as_tbl() drops the view when the last frame that reads it is gone", {
  skip_if_not_installed("dbplyr")

  con <- get_default_duckdb_connection()

  tbl <- as_tbl(duckdb_tibble(a = 1:3))
  name <- as.character(dbplyr::remote_name(tbl))

  df <- as_duckdb_tibble(tbl)
  rm(tbl)
  gc_repeat()
  expect_true(DBI::dbExistsTable(con, name))

  derived <- df %>% filter(a > 1L)
  rm(df)
  gc_repeat()
  expect_true(DBI::dbExistsTable(con, name))

  # Not materialized: duckdb holds on to the frame that it materialized last
  rm(derived)
  expect_true(gc_until(function() !DBI::dbExistsTable(con, name)))
})

test_that("as_duckdb_tibble() keeps the view of as_tbl() alive (#800)", {
  skip_if_not_installed("dbplyr")

  df <-
    as_duckdb_tibble(data.frame(x = 1)) %>%
    as_tbl() %>%
    mutate(y = 1) %>%
    as_duckdb_tibble()

  gc_repeat()

  expect_equal(collect(df), tibble(x = 1, y = 1))

  # Derived from a materialized frame
  out <- df %>% mutate(z = x + y)
  rm(df)
  gc_repeat()

  expect_equal(collect(out), tibble(x = 1, y = 1, z = 2))
})

test_that("duckplyr verbs keep the view of as_tbl() alive", {
  skip_if_not_installed("dbplyr")

  out <-
    duckdb_tibble(a = 1:3, b = c(1, 2, 2)) %>%
    as_tbl() %>%
    as_duckdb_tibble() %>%
    filter(a > 1L) %>%
    summarise(n = sum(a), .by = b) %>%
    arrange(b)

  gc_repeat()

  expect_equal(collect(out), tibble(b = 2, n = 5L))
})

test_that("compute() keeps the view of as_tbl() alive until it has run", {
  skip_if_not_installed("dbplyr")

  con <- get_default_duckdb_connection()

  tbl <- as_tbl(duckdb_tibble(a = 1:3))
  name <- as.character(dbplyr::remote_name(tbl))

  df <- tbl %>% mutate(b = a + 1L) %>% as_duckdb_tibble()
  rm(tbl)
  gc_repeat()

  out <- compute(df)
  rm(df)
  # The computed table does not read the view
  expect_true(gc_until(function() !DBI::dbExistsTable(con, name)))
  expect_equal(collect(out), tibble(a = 1:3, b = 2:4))
})

test_that("a join of two as_tbl() sources keeps both views alive", {
  skip_if_not_installed("dbplyr")

  con <- get_default_duckdb_connection()

  x <- as_tbl(duckdb_tibble(a = 1:3, b = 4:6))
  y <- as_tbl(duckdb_tibble(a = 2:4, c = 7:9))
  names <- as.character(c(dbplyr::remote_name(x), dbplyr::remote_name(y)))

  out <-
    inner_join(x, y, by = "a") %>%
    as_duckdb_tibble() %>%
    arrange(a)

  rm(x, y)
  gc_repeat()

  expect_true(all(map_lgl(names, DBI::dbExistsTable, conn = con)))
  expect_equal(collect(out), tibble(a = 2:3, b = 5:6, c = 7:8))
})

test_that("a join of two frames from as_tbl() keeps both views alive", {
  skip_if_not_installed("dbplyr")

  x <- duckdb_tibble(a = 1:3, b = 4:6) %>% as_tbl() %>% as_duckdb_tibble()
  y <- duckdb_tibble(a = 2:4, c = 7:9) %>% as_tbl() %>% as_duckdb_tibble()

  out <- inner_join(x, y, by = "a") %>% arrange(a)

  rm(x, y)
  gc_repeat()

  expect_equal(collect(out), tibble(a = 2:3, b = 5:6, c = 7:8))
})

test_that("nested lazy queries keep the views of as_tbl() alive", {
  skip_if_not_installed("dbplyr")

  con <- get_default_duckdb_connection()

  x <- as_tbl(duckdb_tibble(a = 1:3, b = c(1, 2, 2)))
  y <- as_tbl(duckdb_tibble(b = c(1, 2), c = c("x", "y")))
  z <- as_tbl(duckdb_tibble(a = 4L, b = 3, c = "z"))
  names <- as.character(c(
    dbplyr::remote_name(x),
    dbplyr::remote_name(y),
    dbplyr::remote_name(z)
  ))

  # The guards sit at different depths of the query tree
  tbl <-
    x %>%
    mutate(d = a + 1L) %>%
    filter(d > 2L) %>%
    left_join(y %>% distinct(), by = "b") %>%
    select(a, b, c) %>%
    union_all(z %>% filter(a > 0L))

  rm(x, y, z)
  gc_repeat()

  expect_true(all(map_lgl(names, DBI::dbExistsTable, conn = con)))
  expect_equal(
    tbl %>% arrange(a) %>% collect(),
    tibble(a = 2:4, b = c(2, 2, 3), c = c("y", "y", "z"))
  )

  out <- tbl %>% as_duckdb_tibble() %>% arrange(a)

  rm(tbl)
  gc_repeat()

  expect_true(all(map_lgl(names, DBI::dbExistsTable, conn = con)))
  expect_equal(
    collect(out),
    tibble(a = 2:4, b = c(2, 2, 3), c = c("y", "y", "z"))
  )
})

test_that("a frame keeps the view alive if the lazy query has lost its attributes", {
  skip_if_not_installed("dbplyr")

  tbl <- as_tbl(duckdb_tibble(a = 1:3))
  guard <- attr(tbl$lazy_query, "duckplyr_scope_guard")
  expect_true(is.environment(guard))

  # Simulates a dbplyr operation that rebuilds the lazy query
  attr(tbl$lazy_query, "duckplyr_scope_guard") <- NULL

  out <- as_duckdb_tibble(tbl)

  rm(guard)
  gc_repeat()

  expect_equal(collect(out), tibble(a = 1:3))
})

test_that("read_sql_duckdb() keeps the view of as_tbl() alive", {
  skip_if_not_installed("dbplyr")

  tbl <- as_tbl(duckdb_tibble(a = 1:3))
  name <- as.character(dbplyr::remote_name(tbl))

  out <- read_sql_duckdb(paste0("SELECT a + 1 AS b FROM ", name))

  rm(tbl)
  gc_repeat()

  expect_equal(collect(out), tibble(b = 2:4))
})

test_that("a refused drop of the view of as_tbl() is silent and tried again (#973)", {
  skip_if_not_installed("dbplyr")
  local_as_tbl_views()

  con <- get_default_duckdb_connection()

  tbl <- as_tbl(duckdb_tibble(a = 1L))
  name <- as.character(dbplyr::remote_name(tbl))
  rm(tbl)

  # Refused, like "Connection already working on another query"
  with_mocked_bindings(
    as_tbl_drop_view = function(view) FALSE,
    expect_silent(gc())
  )
  expect_true(DBI::dbExistsTable(con, name))

  # The next finalizer tries again
  tbl <- as_tbl(duckdb_tibble(a = 2L))
  rm(tbl)
  expect_silent(gc())
  expect_false(DBI::dbExistsTable(con, name))
})

test_that("a refused drop of the view of as_tbl() is tried again by as_tbl() (#973)", {
  skip_if_not_installed("dbplyr")
  local_as_tbl_views()

  con <- get_default_duckdb_connection()

  tbl <- as_tbl(duckdb_tibble(a = 1L))
  name <- as.character(dbplyr::remote_name(tbl))
  rm(tbl)

  with_mocked_bindings(
    as_tbl_drop_view = function(view) FALSE,
    gc()
  )
  expect_true(DBI::dbExistsTable(con, name))

  tbl <- as_tbl(duckdb_tibble(a = 2L))
  expect_false(DBI::dbExistsTable(con, name))
})

test_that("a refused drop of the view of as_tbl() is tried again by a later query (#973)", {
  skip_if_not_installed("dbplyr")
  local_as_tbl_views()

  con <- get_default_duckdb_connection()

  now <- 1000
  local_mocked_bindings(as_tbl_now = function() now)

  tbl <- as_tbl(duckdb_tibble(a = 1L))
  name <- as.character(dbplyr::remote_name(tbl))
  rm(tbl)

  with_mocked_bindings(
    as_tbl_drop_view = function(view) FALSE,
    gc_repeat()
  )
  expect_true(env_has(as_tbl_views$pending, tolower(name)))
  expect_true(DBI::dbExistsTable(con, name))

  # Queries back off after a refusal.
  # Not materialized
  now <- 1000.5
  out <- duckdb_tibble(a = 2L) %>% mutate(b = a + 1L)
  expect_true(DBI::dbExistsTable(con, name))

  now <- 1001
  out <- duckdb_tibble(a = 2L) %>% mutate(b = a + 1L)
  expect_false(DBI::dbExistsTable(con, name))
  expect_false(env_has(as_tbl_views$pending, tolower(name)))
})

test_that("the view of as_tbl() is not dropped inside a transaction", {
  skip_if_not_installed("dbplyr")
  local_as_tbl_views()

  con <- get_default_duckdb_connection()

  now <- 1000
  local_mocked_bindings(as_tbl_now = function() now)

  tbl <- as_tbl(duckdb_tibble(a = 1:3))
  name <- as.character(dbplyr::remote_name(tbl))

  DBI::dbBegin(con)
  withr::defer(try(DBI::dbRollback(con), silent = TRUE))

  rm(tbl)
  expect_silent(gc_repeat())
  expect_true(env_has(as_tbl_views$pending, tolower(name)))

  # Tries again, still in the transaction
  now <- 1010
  out <- duckdb_tibble(a = 2L) %>% mutate(b = a + 1L)
  expect_true(env_has(as_tbl_views$pending, tolower(name)))

  DBI::dbRollback(con)

  # A drop inside the transaction would have been undone, with the data gone
  expect_equal(
    DBI::dbGetQuery(con, paste0("SELECT * FROM ", name)),
    data.frame(a = 1:3)
  )

  # The back-off does not keep the view after the transaction has ended
  now <- 1010.5
  out <- duckdb_tibble(a = 2L) %>% mutate(b = a + 1L)
  expect_true(DBI::dbExistsTable(con, name))

  now <- 1020
  out <- duckdb_tibble(a = 2L) %>% mutate(b = a + 1L)
  expect_false(DBI::dbExistsTable(con, name))
})

test_that("queries in a transaction do not check a pending view each time", {
  skip_if_not_installed("dbplyr")
  local_as_tbl_views()

  con <- get_default_duckdb_connection()

  now <- 1000
  local_mocked_bindings(as_tbl_now = function() now)

  tbl <- as_tbl(duckdb_tibble(a = 1:3))
  name <- as.character(dbplyr::remote_name(tbl))

  DBI::dbBegin(con)
  withr::defer(try(DBI::dbRollback(con), silent = TRUE))

  rm(tbl)
  gc_repeat()
  expect_true(env_has(as_tbl_views$pending, tolower(name)))

  attempts <- 0
  drop_view <- as_tbl_drop_view
  local_mocked_bindings(as_tbl_drop_view = function(view) {
    attempts <<- attempts + 1
    drop_view(view)
  })

  for (i in 1:10) {
    out <- duckdb_tibble(a = 2L) %>% mutate(b = a + 1L)
  }
  expect_equal(attempts, 0)

  # as_tbl() always tries
  tbl <- as_tbl(duckdb_tibble(a = 1L))
  expect_gte(attempts, 1)
  expect_true(env_has(as_tbl_views$pending, tolower(name)))
})

test_that("a clock that goes backwards does not keep queries from dropping a view", {
  skip_if_not_installed("dbplyr")
  local_as_tbl_views()

  con <- get_default_duckdb_connection()

  now <- 1000
  local_mocked_bindings(as_tbl_now = function() now)

  tbl <- as_tbl(duckdb_tibble(a = 1L))
  name <- as.character(dbplyr::remote_name(tbl))
  rm(tbl)

  with_mocked_bindings(
    as_tbl_drop_view = function(view) FALSE,
    gc_repeat()
  )
  expect_true(env_has(as_tbl_views$pending, tolower(name)))
  expect_equal(as_tbl_views$retry_after, 1001)

  now <- 500
  out <- duckdb_tibble(a = 2L) %>% mutate(b = a + 1L)
  expect_false(DBI::dbExistsTable(con, name))
  expect_equal(as_tbl_views$retry_after, -Inf)
})

test_that("dropping the views of as_tbl() can be re-entered", {
  skip_if_not_installed("dbplyr")
  local_as_tbl_views()

  con <- get_default_duckdb_connection()

  tbl <- as_tbl(duckdb_tibble(a = 1L))
  name <- as.character(dbplyr::remote_name(tbl))
  rm(tbl)

  # Stands in for a finalizer that runs during the drop
  nested <- 0
  drop_view <- as_tbl_drop_view
  local_mocked_bindings(as_tbl_drop_view = function(view) {
    nested <<- nested + 1
    as_tbl_drop_pending()
    drop_view(view)
  })

  expect_silent(gc_repeat())

  # The nested call returns without dropping
  expect_gte(nested, 1)
  expect_false(as_tbl_views$dropping)
  expect_false(env_has(as_tbl_views$pending, tolower(name)))
  expect_false(DBI::dbExistsTable(con, name))
})

test_that("read_sql_duckdb() finds the view of as_tbl() in any case", {
  skip_if_not_installed("dbplyr")

  tbl <- as_tbl(duckdb_tibble(a = 1:3))
  name <- as.character(dbplyr::remote_name(tbl))

  out <- read_sql_duckdb(paste0("SELECT * FROM ", toupper(name)))

  rm(tbl)
  gc_repeat()

  expect_equal(collect(out), tibble(a = 1:3))
})

test_that("a garbage collection during a failing statement does not leak the view (#973)", {
  skip_if_not_installed("dbplyr")

  con <- get_default_duckdb_connection()
  other_con <- DBI::dbConnect(duckdb::duckdb())
  withr::defer(DBI::dbDisconnect(other_con))

  tbl <- as_tbl(duckdb_tibble(a = 1L))
  name <- as.character(dbplyr::remote_name(tbl))
  rm(tbl)

  # duckdb refuses all statements while it signals the error,
  # also those of the finalizer that this garbage collection runs
  expect_silent(
    try(
      withCallingHandlers(
        DBI::dbGetQuery(other_con, "SELECT * FROM no_such_table"),
        error = function(e) gc()
      ),
      silent = TRUE
    )
  )

  tbl <- as_tbl(duckdb_tibble(a = 2L))
  expect_false(DBI::dbExistsTable(con, name))
})

test_that("dropping the view of as_tbl() is silent if the connection is gone", {
  skip_if_not_installed("dbplyr")

  con <- DBI::dbConnect(duckdb::duckdb())
  DBI::dbDisconnect(con)

  expect_silent(
    expect_true(as_tbl_drop_view(list(
      con = con,
      name = "as_tbl_duckplyr_0123456789"
    )))
  )
})

test_that("as_tbl() with a foreign connection fails before creating a view", {
  skip_if_not_installed("dbplyr")

  con <- withr::local_db_connection(DBI::dbConnect(duckdb::duckdb()))
  DBI::dbWriteTable(con, "mt", data.frame(a = 1:3))

  df <- read_sql_duckdb("FROM mt", con = con)

  expect_snapshot(error = TRUE, {
    as_tbl(df)
  })
  expect_identical(
    DBI::dbGetQuery(
      con,
      "SELECT view_name FROM duckdb_views() WHERE NOT internal"
    )$view_name,
    character()
  )
})
