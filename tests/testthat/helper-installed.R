# For tests that attach duckplyr in a fresh process.
# They need the installed package to be the code under test,
# which is not the case when the package is loaded with `load_all()`.
# Returns the library to pass to `callr::r(libpath = )`,
# so that the fresh process attaches the same build.
skip_if_duckplyr_not_installed <- function() {
  skip_on_cran()
  skip_if_not_installed("callr")
  if (!is.null(asNamespace("duckplyr")[[".__DEVTOOLS__"]])) {
    skip("duckplyr is loaded with `load_all()`, not installed")
  }
  c(dirname(getNamespaceInfo("duckplyr", "path")), .libPaths())
}
