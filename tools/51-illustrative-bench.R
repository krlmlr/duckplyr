# Illustrative benchmarks: dplyr on data frames vs. duckplyr, on synthetic data.
#
# Run from the package root with `Rscript tools/51-illustrative-bench.R`.
# Linux only: the peak memory and the label are read from `/proc`.
# Runs offline and writes data only below `tempdir()`.
# Two exceptions: `reset_peak_rss()` writes to `/proc/self/clear_refs` of its own process,
# and loading duckplyr creates the empty directory `~/.cache/R/duckplyr/telemetry` if it is missing.
# The script's own duckdb connections use `shared_home = FALSE`; duckplyr's default connection is not covered.
# Each measurement runs in a fresh R process, so that the peak resident set size is its own.
# The dplyr processes never load duckplyr.
# Prints a label for the machine and the versions, then one bullet per measurement.
#
# Environment variables:
# - `DUCKPLYR_BENCH_WORKLOADS`: comma-separated subset of `agg`, `join`, `parquet` (default: all).
# - `DUCKPLYR_BENCH_AGG_ROWS`: comma-separated row counts for `agg` (default: `1e6,1e7`).
# - `DUCKPLYR_BENCH_JOIN_ROWS`: row count of the fact table for `join` (default: `1e7`).
# - `DUCKPLYR_BENCH_PARQUET_FILES`: number of Parquet files of 5e6 rows each for `parquet` (default: `10`).

# Helpers that run in the child processes ------------------------------------------

# Peak resident set size of this process in bytes, from the kernel.
peak_rss <- function() {
  status <- readLines("/proc/self/status")
  kb <- as.numeric(gsub("[^0-9]", "", grep("^VmHWM:", status, value = TRUE)))
  kb * 1024
}

# Resets the peak, so that it covers only what follows; returns `FALSE` if the kernel refuses.
reset_peak_rss <- function() {
  tryCatch(
    {
      writeLines("5", "/proc/self/clear_refs")
      TRUE
    },
    error = function(e) FALSE,
    warning = function(w) FALSE
  )
}

measure <- function(expr, iterations, env = parent.frame()) {
  expr <- substitute(expr)
  gc()
  peak_is_reset <- reset_peak_rss()
  start_rss <- peak_rss()
  # `bench::mark()` runs one extra, profiled iteration for `mem_alloc`, which doubles as a warm-up.
  bm <- eval(
    bquote(bench::mark(
      .(expr),
      iterations = .(iterations),
      check = FALSE,
      filter_gc = FALSE
    )),
    env
  )
  list(
    median = as.numeric(bm$median),
    min = as.numeric(bm$min),
    mem_alloc = as.numeric(bm$mem_alloc),
    start_rss = start_rss,
    peak_rss = peak_rss(),
    peak_is_reset = peak_is_reset,
    iterations = iterations
  )
}

# Workload `agg`: the shape of the pipeline in tidyverse/duckplyr#61 ------------------
# `filter()`, `summarise(.by = )` with `sum(na.rm = TRUE)`, `mutate()`, as in the report there.

agg_data <- function(n) {
  set.seed(20261228)
  dplyr::tibble(
    year = sample(2012:2021, n, replace = TRUE),
    passenger_count = sample(c(NA, 0:6), n, replace = TRUE)
  )
}

agg_pipeline <- function(x) {
  x |>
    filter(passenger_count > 1) |>
    summarise(
      all_trips = n(),
      shared_trips = sum(passenger_count, na.rm = TRUE),
      .by = year
    ) |>
    mutate(pct_shared = shared_trips / all_trips * 100)
}

# Workload `join`: join written before the filter, then a grouped aggregation ---------

join_data <- function(n) {
  set.seed(20261228)
  n_dim <- 1e5
  list(
    fact = dplyr::tibble(
      id = sample.int(n_dim, n, replace = TRUE),
      value = runif(n),
      quantity = sample.int(50L, n, replace = TRUE),
      day = sample.int(365L, n, replace = TRUE),
      discount = runif(n)
    ),
    dim = dplyr::tibble(
      id = seq_len(n_dim),
      category = sprintf(
        "category %03d",
        sample.int(100L, n_dim, replace = TRUE)
      ),
      region = sample(
        c("north", "east", "south", "west"),
        n_dim,
        replace = TRUE
      ),
      weight = runif(n_dim)
    )
  )
}

join_pipeline <- function(fact, dim) {
  fact |>
    inner_join(dim, by = "id") |>
    filter(region == "north", day <= 30) |>
    summarise(
      .by = category,
      n = n(),
      total = sum(value),
      mean_quantity = mean(quantity)
    )
}

# The same result with the filters and the column selection moved before the join by hand.
join_pipeline_by_hand <- function(fact, dim) {
  fact |>
    filter(day <= 30) |>
    select(id, value, quantity) |>
    inner_join(
      dim |> filter(region == "north") |> select(id, category),
      by = "id"
    ) |>
    summarise(
      .by = category,
      n = n(),
      total = sum(value),
      mean_quantity = mean(quantity)
    )
}

# Workload `parquet`: aggregate Parquet files without reading them into R -------------

parquet_write <- function(dir, n_files, rows_per_file = 5e6) {
  dir.create(dir, recursive = TRUE)
  con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  for (i in seq_len(n_files)) {
    # Deterministic pseudo-random columns derived from the row number, no data in R.
    sql <- sprintf(
      "COPY (
        SELECT
          (2012 + hash(i) %% 10)::INTEGER AS year,
          (hash(i + 1) %% 1000)::INTEGER AS station,
          (hash(i + 2) %% 100000) / 1000.0 AS distance,
          (hash(i + 3) %% 100000) / 100.0 AS amount
        FROM range(%.0f, %.0f) t(i)
      ) TO '%s' (FORMAT parquet)",
      (i - 1) * rows_per_file,
      i * rows_per_file,
      file.path(dir, sprintf("part-%03d.parquet", i))
    )
    DBI::dbExecute(con, sql)
  }
  files <- list.files(dir, full.names = TRUE)
  list(
    files = files,
    bytes = sum(file.size(files)),
    rows = n_files * rows_per_file
  )
}

parquet_pipeline <- function(x) {
  x |>
    filter(distance > 50) |>
    summarise(
      .by = c(year, station),
      n = n(),
      amount = sum(amount),
      distance = mean(distance)
    )
}

# Entry point of a child process ------------------------------------------------------

run_child <- function(workload, engine, size, iterations, dir = NULL) {
  if (engine == "dplyr" || engine == "dplyr_by_hand") {
    suppressPackageStartupMessages(library(dplyr))
  } else {
    Sys.setenv(DUCKPLYR_FALLBACK_INFO = TRUE)
    suppressMessages(pkgload::load_all(quiet = TRUE))
  }

  if (workload == "agg") {
    df <- agg_data(size)
    if (engine == "dplyr") {
      measure(agg_pipeline(df), iterations)
    } else {
      # A stingy frame errors instead of falling back to dplyr.
      measure(
        collect(agg_pipeline(as_duckdb_tibble(df, prudence = "stingy"))),
        iterations
      )
    }
  } else if (workload == "join") {
    data <- join_data(size)
    fact <- data$fact
    dim <- data$dim
    if (engine == "dplyr") {
      measure(join_pipeline(fact, dim), iterations)
    } else if (engine == "dplyr_by_hand") {
      measure(join_pipeline_by_hand(fact, dim), iterations)
    } else {
      measure(
        collect(join_pipeline(
          as_duckdb_tibble(fact, prudence = "stingy"),
          as_duckdb_tibble(dim, prudence = "stingy")
        )),
        iterations
      )
    }
  } else if (workload == "parquet") {
    files <- list.files(dir, full.names = TRUE)
    out <- tempfile(fileext = ".parquet")
    if (engine == "dplyr") {
      # Reads all files into a data frame first, which is what dplyr needs.
      # The reader is the duckdb package, without duckplyr.
      con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
      sql <- sprintf(
        "FROM read_parquet([%s])",
        paste0("'", files, "'", collapse = ", ")
      )
      measure(
        nrow(parquet_pipeline(dplyr::as_tibble(DBI::dbGetQuery(con, sql)))),
        iterations
      )
    } else {
      measure(
        compute_parquet(
          parquet_pipeline(read_parquet_duckdb(files, prudence = "stingy")),
          out
        ),
        iterations
      )
    }
  }
}

# Parent process ----------------------------------------------------------------------

fmt_bytes <- function(x) {
  if (x >= 1024^3) {
    sprintf("%.2f GB", x / 1024^3)
  } else {
    sprintf("%.0f MB", x / 1024^2)
  }
}

fmt_time <- function(x) {
  if (x >= 1) sprintf("%.2f s", x) else sprintf("%.0f ms", x * 1000)
}

report <- function(label, res) {
  cat(sprintf(
    "    - %s: median %s, min %s, %d iterations, R allocations %s, peak RSS %s%s\n",
    label,
    fmt_time(res$median),
    fmt_time(res$min),
    res$iterations,
    fmt_bytes(res$mem_alloc),
    fmt_bytes(res$peak_rss),
    if (res$peak_is_reset) {
      sprintf(" (%s before the first iteration)", fmt_bytes(res$start_rss))
    } else {
      " (of the whole process, including the setup)"
    }
  ))
}

child <- function(...) {
  script <- normalizePath("tools/51-illustrative-bench.R")
  callr::r(
    function(script, ...) {
      Sys.setenv(DUCKPLYR_BENCH_CHILD = "true")
      source(script)
      run_child(...)
    },
    list(script = script, ...),
    stderr = "2>&1",
    show = FALSE
  )
}

print_label <- function() {
  cpu <- sub(
    ".*: ",
    "",
    grep("^model name", readLines("/proc/cpuinfo"), value = TRUE)[[1]]
  )
  mem_kb <- as.numeric(gsub(
    "[^0-9]",
    "",
    grep("^MemTotal:", readLines("/proc/meminfo"), value = TRUE)
  ))
  duckplyr_version <- read.dcf("DESCRIPTION", "Version")[[1]]
  sha <- tryCatch(
    system2("git", c("rev-parse", "--short", "HEAD"), stdout = TRUE),
    error = function(e) NA
  )
  threads <- callr::r(function() {
    con <- DBI::dbConnect(duckdb::duckdb(shared_home = FALSE))
    DBI::dbGetQuery(con, "SELECT current_setting('threads') AS threads")$threads
  })
  cat("- Label\n")
  cat(sprintf("    - Date: %s\n", format(Sys.Date())))
  cat(sprintf("    - CPU: %s, %d cores\n", cpu, parallel::detectCores()))
  cat(sprintf("    - RAM: %.1f GiB\n", mem_kb / 1024^2))
  cat(sprintf(
    "    - OS: %s %s\n",
    Sys.info()[["sysname"]],
    Sys.info()[["release"]]
  ))
  cat(sprintf("    - %s\n", R.version.string))
  cat(sprintf(
    "    - duckplyr %s (%s, loaded with `pkgload::load_all()`)\n",
    duckplyr_version,
    sha
  ))
  for (pkg in c("duckdb", "dplyr", "bench")) {
    cat(sprintf("    - %s %s\n", pkg, utils::packageVersion(pkg)))
  }
  cat(sprintf("    - DuckDB threads: %s\n", threads))
}

main <- function() {
  workloads <- strsplit(
    Sys.getenv("DUCKPLYR_BENCH_WORKLOADS", "agg,join,parquet"),
    ","
  )[[1]]
  agg_rows <- as.numeric(strsplit(
    Sys.getenv("DUCKPLYR_BENCH_AGG_ROWS", "1e6,1e7"),
    ","
  )[[1]])
  join_rows <- as.numeric(Sys.getenv("DUCKPLYR_BENCH_JOIN_ROWS", "1e7"))
  parquet_files <- as.integer(Sys.getenv("DUCKPLYR_BENCH_PARQUET_FILES", "10"))

  print_label()

  if ("agg" %in% workloads) {
    cat(
      "- `agg`: `filter()`, `summarise(.by = )` with `sum(na.rm = TRUE)`, `mutate()`, data frame in, data frame out\n"
    )
    for (n in agg_rows) {
      iterations <- if (n >= 1e8) 3 else 10
      report(
        sprintf("dplyr, %.0e rows", n),
        child("agg", "dplyr", n, iterations)
      )
      report(
        sprintf("duckplyr, %.0e rows", n),
        child("agg", "duckplyr", n, iterations)
      )
    }
  }

  if ("join" %in% workloads) {
    cat(sprintf(
      "- `join`: %.0e rows joined to 1e5 rows, `filter()` written after the join, `summarise(.by = )`\n",
      join_rows
    ))
    report("dplyr, as written", child("join", "dplyr", join_rows, 5))
    report(
      "dplyr, filters and column selection moved before the join by hand",
      child("join", "dplyr_by_hand", join_rows, 5)
    )
    report("duckplyr, as written", child("join", "duckplyr", join_rows, 5))
  }

  if ("parquet" %in% workloads) {
    dir <- tempfile("duckplyr-bench-parquet-")
    on.exit(unlink(dir, recursive = TRUE))
    info <- callr::r(
      function(script, dir, n_files) {
        Sys.setenv(DUCKPLYR_BENCH_CHILD = "true")
        source(script)
        parquet_write(dir, n_files)
      },
      list(
        script = normalizePath("tools/51-illustrative-bench.R"),
        dir = dir,
        n_files = parquet_files
      )
    )
    cat(sprintf(
      "- `parquet`: %d Parquet files, %.0e rows, %s on disk, `filter()` and `summarise(.by = )`\n",
      parquet_files,
      info$rows,
      fmt_bytes(info$bytes)
    ))
    report(
      "dplyr, after reading all files into a data frame",
      child("parquet", "dplyr", NA, 3, dir = dir)
    )
    report(
      "duckplyr, `read_parquet_duckdb()` to `compute_parquet()`",
      child("parquet", "duckplyr", NA, 3, dir = dir)
    )
  }
}

if (!identical(Sys.getenv("DUCKPLYR_BENCH_CHILD"), "true")) {
  main()
}
