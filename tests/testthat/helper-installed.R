# For tests that attach duckplyr in a fresh process.
# Under `load_all()`, the package is loaded but not necessarily installed,
# and an installed copy may be an unrelated version.
skip_if_duckplyr_not_installed <- function() {
  skip_if_not_installed("callr")
  path <- find.package("duckplyr", lib.loc = .libPaths(), quiet = TRUE)
  if (length(path) == 0) {
    skip("duckplyr is not installed in a library")
  }
  installed <- read.dcf(
    file.path(path[[1]], "DESCRIPTION"),
    fields = "Version"
  )[[1]]
  if (installed != as.character(utils::packageVersion("duckplyr"))) {
    skip("The installed duckplyr is not the version under test")
  }
}
