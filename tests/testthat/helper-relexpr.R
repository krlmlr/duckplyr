# Deterministic printer for relational expressions in snapshots.
#
# `print.relational_relexpr()` shows the object with `utils::str()`,
# and the format of `str()` for lists differs between R versions.
# `show_relexpr()` writes the same structure in a format of its own:
# every element of every list with its name, the classes in angle brackets,
# other attributes with an `@` prefix, and atomic values as `deparse()` gives them.
show_relexpr <- function(x) {
  writeLines(format_relexpr(x))
  invisible(x)
}

format_relexpr <- function(x, prefix = "", indent = "") {
  attrs <- attributes(x)
  attrs <- attrs[setdiff(names(attrs), c("names", "class"))]

  if (is.object(x)) {
    header <- paste0("<", paste(class(x), collapse = "/"), ">")
  } else if (is.list(x)) {
    header <- paste0("list(", length(x), ")")
  } else if (is.null(x) || is.atomic(x)) {
    # `x` without attributes, they are shown below
    header <- paste(deparse(as.vector(x), width.cutoff = 500L), collapse = " ")
  } else {
    header <- paste0("<", typeof(x), ">")
  }
  out <- paste0(indent, prefix, header)

  indent <- paste0(indent, "  ")
  if (is.list(x)) {
    names <- names2(x)
    names[names == ""] <- paste0("[[", which(names == ""), "]]")
    for (i in seq_along(x)) {
      out <- c(out, format_relexpr(x[[i]], paste0(names[[i]], ": "), indent))
    }
  }
  for (i in seq_along(attrs)) {
    prefix <- paste0("@", names(attrs)[[i]], ": ")
    out <- c(out, format_relexpr(attrs[[i]], prefix, indent))
  }
  out
}
