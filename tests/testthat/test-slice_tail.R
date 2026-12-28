test_that("slice_tail() returns the last rows in their original order", {
  df <- tibble(
    int = c(3L, NA, 1L, 1L, 2L, NA, 1L),
    dbl = c(1.5, NA, -Inf, -Inf, 0, NaN, 2),
    chr = c("b", NA, "a", "a", "", "c", "a"),
    lgl = c(TRUE, NA, FALSE, FALSE, TRUE, NA, FALSE),
    date = as.Date("2024-01-01") + c(6L, NA, 0L, 0L, 3L, 1L, 2L),
    time = as.POSIXct("2024-01-01", tz = "UTC") + c(60, NA, 0, 0, 30, 10, 20),
    fct = factor(c("y", NA, "x", "x", "z", "y", "x"), levels = c("z", "y", "x"))
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  # Default `n`
  expect_identical(collect(slice_tail(duck)), dplyr::slice_tail(df))

  for (n in c(0, 1, 2, 3, 6, 7, 8, 100)) {
    expect_identical(
      collect(slice_tail(duck, n = !!n)),
      dplyr::slice_tail(df, n = !!n)
    )
  }

  expect_identical(
    collect(slice_tail(duck, n = 3L)),
    dplyr::slice_tail(df, n = 3L)
  )
  expect_identical(
    collect(slice_tail(duck, n = .Machine$integer.max)),
    dplyr::slice_tail(df, n = .Machine$integer.max)
  )
})

test_that("slice_tail() remains lazy and keeps the class", {
  duck <- duckdb_tibble(a = 1:5, .prudence = "stingy")

  out <- slice_tail(duck, n = 2)

  expect_s3_class(out, class(duck), exact = TRUE)
  expect_error(nrow(out), "Materialization is disabled")
  expect_identical(collect(out), tibble(a = 4:5))
})

test_that("slice_tail() works with empty input", {
  df <- tibble(a = integer(), b = character(), c = as.Date(character()))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(collect(slice_tail(duck)), dplyr::slice_tail(df))
  expect_identical(
    collect(slice_tail(duck, n = 0)),
    dplyr::slice_tail(df, n = 0)
  )
  expect_identical(
    collect(slice_tail(duck, n = 3)),
    dplyr::slice_tail(df, n = 3)
  )
})

test_that("slice_tail() works with duplicated rows", {
  df <- tibble(a = c(1L, 1L, NA, NA, 1L, 1L), b = c("x", "x", NA, NA, "x", "x"))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  for (n in 0:7) {
    expect_identical(
      collect(slice_tail(duck, n = !!n)),
      dplyr::slice_tail(df, n = !!n)
    )
  }
})

test_that("slice_tail() works with data frames", {
  df <- data.frame(a = c(2, 1, NA, 3), b = c("b", NA, "a", "a"))
  duck <- as_duckdb_tibble(df, prudence = "stingy")

  expect_identical(
    collect(slice_tail(duck, n = 3)),
    as_tibble(dplyr::slice_tail(df, n = 3))
  )
})

test_that("slice_tail() works on a larger input after filter()", {
  n_rows <- 10000L
  df <- tibble(
    id = seq_len(n_rows),
    key = rep_len(c(3L, 1L, NA, 2L, 1L, 7L, 1L), n_rows),
    chr = rep_len(c("b", "a", NA), n_rows)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  for (n in c(0, 1, 17, 2500, 5000, 20000)) {
    expect_identical(
      duck %>% filter(key == 1L) %>% slice_tail(n = !!n) %>% collect(),
      df %>% dplyr::filter(key == 1L) %>% dplyr::slice_tail(n = !!n)
    )
  }
})

test_that("slice_tail() works on a larger input after arrange()", {
  # Ties in arrange() and verbs such as distinct() need the opt-in output order
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  n_rows <- 10000L
  df <- tibble(
    id = seq_len(n_rows),
    key = rep_len(c(3L, 1L, NA, 2L, 1L, 7L, 1L), n_rows),
    chr = rep_len(c("b", "a", NA), n_rows)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  for (n in c(0, 1, 17, 2500, 5000, 20000)) {
    # With ties and missing values in the sort keys
    expect_identical(
      duck %>% arrange(key, chr) %>% slice_tail(n = !!n) %>% collect(),
      df %>% dplyr::arrange(key, chr) %>% dplyr::slice_tail(n = !!n)
    )
    expect_identical(
      duck %>% arrange(desc(id)) %>% slice_tail(n = !!n) %>% collect(),
      df %>% dplyr::arrange(desc(id)) %>% dplyr::slice_tail(n = !!n)
    )
  }
})

test_that("slice_tail() works in a pipeline of lazy verbs", {
  # Ties in arrange() and verbs such as distinct() need the opt-in output order
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble(
    a = c(5L, 3L, NA, 3L, 1L, 4L, 2L, 3L, NA, 6L),
    b = c("x", "y", "x", NA, "y", "x", "y", "x", "y", NA)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(
    duck %>%
      filter(a > 1L) %>%
      mutate(c = a * 2L) %>%
      select(c, b, a) %>%
      slice_tail(n = 4) %>%
      mutate(d = c + 1L) %>%
      filter(d > 5L) %>%
      collect(),
    df %>%
      dplyr::filter(a > 1L) %>%
      dplyr::mutate(c = a * 2L) %>%
      dplyr::select(c, b, a) %>%
      dplyr::slice_tail(n = 4) %>%
      dplyr::mutate(d = c + 1L) %>%
      dplyr::filter(d > 5L)
  )

  expect_identical(
    duck %>%
      slice_tail(n = 6) %>%
      slice_tail(n = 4) %>%
      slice_head(n = 3) %>%
      collect(),
    df %>%
      dplyr::slice_tail(n = 6) %>%
      dplyr::slice_tail(n = 4) %>%
      dplyr::slice_head(n = 3)
  )

  expect_identical(
    duck %>% distinct(a, .keep_all = TRUE) %>% slice_tail(n = 3) %>% collect(),
    df %>% dplyr::distinct(a, .keep_all = TRUE) %>% dplyr::slice_tail(n = 3)
  )

  expect_identical(
    duck %>%
      slice_tail(n = 5) %>%
      summarise(n = n(), m = max(a, na.rm = TRUE)) %>%
      collect(),
    df %>%
      dplyr::slice_tail(n = 5) %>%
      dplyr::summarise(n = dplyr::n(), m = max(a, na.rm = TRUE))
  )
})

test_that("slice_tail() works if the output order is enforced", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  df <- tibble(a = c(3L, NA, 1L, 1L, 2L), b = c("b", NA, "a", "a", "c"))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  expect_identical(
    duck %>% filter(b != "c") %>% slice_tail(n = 2) %>% collect(),
    df %>% dplyr::filter(b != "c") %>% dplyr::slice_tail(n = 2)
  )
})

test_that("slice_tail() falls back with a negative n", {
  df <- tibble(a = c(3L, NA, 1L, 1L, 2L), b = c("b", NA, "a", "a", "c"))

  expect_error(
    slice_tail(duckdb_tibble(!!!df, .prudence = "stingy"), n = -2),
    "negative values not supported"
  )
  expect_identical(
    collect(slice_tail(duckdb_tibble(!!!df), n = -2)),
    dplyr::slice_tail(df, n = -2)
  )
  expect_identical(
    collect(slice_tail(duckdb_tibble(!!!df), n = -Inf)),
    dplyr::slice_tail(df, n = -Inf)
  )
})

test_that("slice_tail() falls back with prop", {
  df <- tibble(a = c(3L, NA, 1L, 1L, 2L), b = c("b", NA, "a", "a", "c"))

  expect_error(
    slice_tail(duckdb_tibble(!!!df, .prudence = "stingy"), prop = 0.5),
    "prop = ...[)]. not supported"
  )
  expect_identical(
    collect(slice_tail(duckdb_tibble(!!!df), prop = 0.5)),
    dplyr::slice_tail(df, prop = 0.5)
  )
  # Same error as dplyr
  expect_error(slice_tail(duckdb_tibble(!!!df), n = 1, prop = 0.5), "not both")
})

test_that("slice_tail() falls back with by", {
  df <- tibble(a = c(3L, NA, 1L, 1L, 2L), b = c("b", NA, "a", "a", "c"))

  expect_error(
    slice_tail(duckdb_tibble(!!!df, .prudence = "stingy"), n = 1, by = b),
    "by = ...[)]. not supported"
  )
  expect_identical(
    collect(slice_tail(duckdb_tibble(!!!df), n = 1, by = b)),
    dplyr::slice_tail(df, n = 1, by = b)
  )
  expect_identical(
    collect(slice_tail(duckdb_tibble(!!!df), by = b)),
    dplyr::slice_tail(df, by = b)
  )
})

test_that("slice_tail() falls back if n is not a whole number that fits into an integer", {
  df <- tibble(a = c(3L, NA, 1L, 1L, 2L), b = c("b", NA, "a", "a", "c"))

  expect_error(
    slice_tail(duckdb_tibble(!!!df, .prudence = "stingy"), n = Inf),
    "whole number"
  )
  expect_error(
    slice_tail(duckdb_tibble(!!!df, .prudence = "stingy"), n = 2^31),
    "whole number"
  )
  expect_identical(
    collect(slice_tail(duckdb_tibble(!!!df), n = Inf)),
    dplyr::slice_tail(df, n = Inf)
  )
  expect_identical(
    collect(slice_tail(duckdb_tibble(!!!df), n = 2^31)),
    dplyr::slice_tail(df, n = 2^31)
  )

  # Same errors as dplyr
  expect_error(slice_tail(duckdb_tibble(!!!df), n = 2.5), "round number")
  expect_error(slice_tail(duckdb_tibble(!!!df), n = NA), "round number")
  expect_error(slice_tail(duckdb_tibble(!!!df), n = "a"), "round number")
  expect_error(slice_tail(duckdb_tibble(!!!df), n = c(1, 2)), "round number")
})

test_that("slice_tail() falls back with arguments in ...", {
  df <- tibble(a = c(3L, NA, 1L, 1L, 2L), b = c("b", NA, "a", "a", "c"))

  expect_error(
    slice_tail(duckdb_tibble(!!!df, .prudence = "stingy"), n = 2, foo = 1),
    "arguments in .* not supported"
  )

  # Same error as dplyr
  duck_cnd <- rlang::catch_cnd(slice_tail(duckdb_tibble(!!!df), n = 2, foo = 1))
  dplyr_cnd <- rlang::catch_cnd(dplyr::slice_tail(df, n = 2, foo = 1))
  expect_s3_class(duck_cnd, "rlib_error_dots_nonempty")
  expect_identical(class(duck_cnd), class(dplyr_cnd))
  expect_identical(conditionMessage(duck_cnd), conditionMessage(dplyr_cnd))

  # Rejected by the generic
  expect_error(slice_tail(duckdb_tibble(!!!df), 2), "explicitly named")
})

test_that("slice_tail() raises the same error as dplyr if n can't be evaluated", {
  df <- tibble(a = c(3L, NA, 1L, 1L, 2L), b = c("b", NA, "a", "a", "c"))

  expect_same_cnd <- function(duck_cnd, dplyr_cnd) {
    expect_s3_class(duck_cnd, "rlang_error")
    expect_identical(class(duck_cnd), class(dplyr_cnd))
    expect_identical(duck_cnd$message, dplyr_cnd$message)
    expect_identical(class(duck_cnd$parent), class(dplyr_cnd$parent))
    expect_identical(duck_cnd$parent$message, dplyr_cnd$parent$message)
  }

  expect_same_cnd(
    rlang::catch_cnd(slice_tail(duckdb_tibble(!!!df), n = stop("boom"))),
    rlang::catch_cnd(dplyr::slice_tail(df, n = stop("boom")))
  )
  expect_same_cnd(
    rlang::catch_cnd(slice_tail(duckdb_tibble(!!!df), n = n())),
    rlang::catch_cnd(dplyr::slice_tail(df, n = n()))
  )
  expect_same_cnd(
    rlang::catch_cnd(slice_tail(duckdb_tibble(!!!df), n = undefined_variable)),
    rlang::catch_cnd(dplyr::slice_tail(df, n = undefined_variable))
  )

  expect_error(
    slice_tail(duckdb_tibble(!!!df, .prudence = "stingy"), n = stop("boom")),
    "whole number"
  )
})

test_that("slice_tail() evaluates n in the caller's environment", {
  duck <- duckdb_tibble(a = 1:5, n = 5:1, .prudence = "stingy")

  f <- function(data, size) {
    offset <- 1
    slice_tail(data, n = size + offset)
  }

  expect_identical(collect(f(duck, 2)), tibble(a = 3:5, n = 3:1))
})

test_that("slice_tail() agrees with dplyr without enforced output order where the order is defined", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = NA)

  n_rows <- 10000L
  df <- tibble(
    id = seq_len(n_rows),
    key = rep_len(c(3L, 1L, NA, 2L, 1L, 7L, 1L), n_rows),
    chr = rep_len(c("b", "a", NA), n_rows)
  )
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")

  for (n in c(0, 1, 17, 2500, 20000)) {
    expect_identical(
      duck %>% slice_tail(n = !!n) %>% collect(),
      df %>% dplyr::slice_tail(n = !!n)
    )
    expect_identical(
      duck %>% filter(key == 1L) %>% slice_tail(n = !!n) %>% collect(),
      df %>% dplyr::filter(key == 1L) %>% dplyr::slice_tail(n = !!n)
    )
    expect_identical(
      duck %>%
        mutate(twice = id * 2L) %>%
        select(twice, chr) %>%
        slice_tail(n = !!n) %>%
        collect(),
      df %>%
        dplyr::mutate(twice = id * 2L) %>%
        dplyr::select(twice, chr) %>%
        dplyr::slice_tail(n = !!n)
    )
    # No ties
    expect_identical(
      duck %>% arrange(desc(id)) %>% slice_tail(n = !!n) %>% collect(),
      df %>% dplyr::arrange(desc(id)) %>% dplyr::slice_tail(n = !!n)
    )
    expect_identical(
      duck %>% arrange(key, chr, id) %>% slice_tail(n = !!n) %>% collect(),
      df %>% dplyr::arrange(key, chr, id) %>% dplyr::slice_tail(n = !!n)
    )
  }
})

test_that("slice_tail() returns rows of the input without enforced output order after verbs that don't keep the order", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = NA)

  n_rows <- 10000L
  df <- tibble(
    id = seq_len(n_rows),
    key = rep_len(c(3L, 1L, NA, 2L, 1L, 7L, 1L), n_rows)
  )
  lookup <- tibble(key = c(1L, 2L, 3L, NA), value = c("a", "b", "c", NA))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")
  duck_lookup <- duckdb_tibble(!!!lookup, .prudence = "stingy")

  # Only the number of rows and their membership in the input are guaranteed here
  expect_tail_of <- function(out, full, n) {
    expect_identical(names(out), names(full))
    expect_identical(nrow(out), min(as.integer(n), nrow(full)))
    expect_identical(anyDuplicated(out), 0L)
    expect_identical(nrow(dplyr::anti_join(out, full, by = names(full))), 0L)
  }

  for (n in c(0, 1, 17, 2500, 20000)) {
    expect_tail_of(
      duck %>%
        left_join(duck_lookup, by = "key") %>%
        slice_tail(n = !!n) %>%
        collect(),
      df %>% dplyr::left_join(lookup, by = "key"),
      n
    )
    expect_tail_of(
      duck %>%
        inner_join(duck_lookup, by = "key") %>%
        slice_tail(n = !!n) %>%
        collect(),
      df %>% dplyr::inner_join(lookup, by = "key"),
      n
    )
  }

  for (n in c(0, 1, 3, 20)) {
    expect_tail_of(
      duck %>%
        summarise(n = n(), .by = key) %>%
        slice_tail(n = !!n) %>%
        collect(),
      df %>% dplyr::summarise(n = dplyr::n(), .by = key),
      n
    )
  }

  # All rows if `n` is at least the number of rows
  expect_identical(
    duck %>%
      left_join(duck_lookup, by = "key") %>%
      slice_tail(n = 20000) %>%
      collect() %>%
      dplyr::arrange(id),
    df %>% dplyr::left_join(lookup, by = "key")
  )
})

test_that("slice_tail() agrees with dplyr with enforced output order after verbs that don't keep the order", {
  withr::local_envvar(DUCKPLYR_OUTPUT_ORDER = "TRUE")

  n_rows <- 10000L
  df <- tibble(
    id = seq_len(n_rows),
    key = rep_len(c(3L, 1L, NA, 2L, 1L, 7L, 1L), n_rows)
  )
  lookup <- tibble(key = c(1L, 2L, 3L, NA), value = c("a", "b", "c", NA))
  duck <- duckdb_tibble(!!!df, .prudence = "stingy")
  duck_lookup <- duckdb_tibble(!!!lookup, .prudence = "stingy")

  for (n in c(0, 1, 17, 2500, 20000)) {
    expect_identical(
      duck %>%
        left_join(duck_lookup, by = "key") %>%
        slice_tail(n = !!n) %>%
        collect(),
      df %>% dplyr::left_join(lookup, by = "key") %>% dplyr::slice_tail(n = !!n)
    )
    expect_identical(
      duck %>%
        inner_join(duck_lookup, by = "key") %>%
        slice_tail(n = !!n) %>%
        collect(),
      df %>%
        dplyr::inner_join(lookup, by = "key") %>%
        dplyr::slice_tail(n = !!n)
    )
  }

  for (n in c(0, 1, 3, 20)) {
    expect_identical(
      duck %>%
        summarise(n = n(), .by = key) %>%
        slice_tail(n = !!n) %>%
        collect(),
      df %>%
        dplyr::summarise(n = dplyr::n(), .by = key) %>%
        dplyr::slice_tail(n = !!n)
    )
  }
})

test_that("slice_tail() behaves like dplyr for grouped and rowwise input", {
  df <- tibble(a = c(3L, NA, 1L, 1L, 2L), b = c("b", NA, "a", "a", "c"))

  expect_error(group_by(duckdb_tibble(!!!df, .prudence = "stingy"), b))

  expect_identical(
    duckdb_tibble(!!!df) %>% group_by(b) %>% slice_tail(n = 1),
    df %>% dplyr::group_by(b) %>% dplyr::slice_tail(n = 1)
  )
  expect_identical(
    duckdb_tibble(!!!df) %>% rowwise() %>% slice_tail(n = 1),
    df %>% dplyr::rowwise() %>% dplyr::slice_tail(n = 1)
  )
})

test_that("slice_tail() falls back if the helper column name is taken", {
  df <- tibble(`___row_number` = c(3L, 1L, 2L), b = c("b", NA, "a"))

  expect_error(slice_tail(duckdb_tibble(!!!df, .prudence = "stingy"), n = 2))
  expect_identical(
    collect(slice_tail(duckdb_tibble(!!!df), n = 2)),
    dplyr::slice_tail(df, n = 2)
  )
})
