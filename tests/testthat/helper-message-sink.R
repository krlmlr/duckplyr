# Runs `code` and returns the lines it wrote to standard error.
#
# Unlike a condition handler, this shows where a message ends:
# a notice that lacks its final newline runs into the next line.
stderr_lines <- function(code) {
  path <- withr::local_tempfile()
  con <- file(path, open = "w")
  sink(con, type = "message")
  withr::defer({
    sink(type = "message")
    close(con)
  })

  force(code)
  flush(con)

  readLines(path)
}
