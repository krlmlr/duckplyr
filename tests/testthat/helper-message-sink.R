# Runs `code` and returns the lines it wrote to standard error.
#
# Unlike a condition handler, this shows where a message ends:
# a notice that lacks its final newline runs into the next line.
stderr_lines <- function(code) {
  path <- withr::local_tempfile()
  con <- withr::local_connection(file(path, "w"))
  # Restored before the connection is closed, also if `code` fails
  withr::local_message_sink(con)

  force(code)
  flush(con)

  readLines(path)
}
