# Bump to 4.0.0 "long enough" before releasing duckdb 3.0.0
on_load({
  if (
    getNamespaceInfo("duckdb", "spec")[["version"]] >=
      as.package_version("3.0.0")
  ) {
    cli::cli_abort(c(
      "This version of {.pkg duckplyr} does not support {.pkg duckdb} >= 3.0.0.",
      i = "Please upgrade to a more recent version of {.pkg duckplyr}."
    ))
  }
})

.onLoad <- function(lib, pkg) {
  run_on_load()
}

.onUnload <- function(libpath) {
  # Without this, dplyr keeps methods that point into the unloaded namespace.
  # Only after an overwrite, because each restore adds load hooks to dplyr.
  if (isTRUE(duckplyr_the$methods_overwritten) && isNamespaceLoaded("dplyr")) {
    methods_restore_impl()
    duckplyr_the$methods_overwritten <- FALSE
  }
}

# Avoid R CMD check warning
dummy <- function() {
  memoise::memoise()
}
