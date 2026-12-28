# Deterministic printer for relational expressions in snapshots.
#
# `print.relational_relexpr()` shows the object with `utils::str()`,
# and the format of `str()` for lists differs between R versions.
# `show_relexpr()` writes the same structure in a format of its own:
# every element of every list with its name, the classes in angle brackets,
# other attributes with an `@` prefix (for atomic vectors including the names),
# and atomic values without their attributes as `deparse()` gives them.
# A classed atomic value shows its class and then the bare value, as in `<Date> 19723`.
# Strings are shown independently of the locale, with non-ASCII characters as `<U+00E4>`.
show_relexpr <- function(x) {
  writeLines(format_relexpr(x))
  invisible(x)
}

format_relexpr <- function(x, prefix = "", indent = "") {
  attrs <- attributes(x)
  attrs <- attrs[setdiff(names(attrs), c(if (is.list(x)) "names", "class"))]

  if (is.list(x)) {
    header <- paste0("list(", length(x), ")")
  } else if (is.null(x) || is.atomic(x)) {
    header <- deparse_bare(x)
  } else {
    header <- paste0("<", typeof(x), ">")
  }
  if (is.object(x)) {
    class <- paste0("<", paste(class(x), collapse = "/"), ">")
    header <- if (is.list(x)) class else paste(class, header)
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

# `x` without attributes, they are shown separately
deparse_bare <- function(x) {
  attributes(x) <- NULL
  if (!is.character(x)) {
    return(paste(deparse(x, width.cutoff = 500L), collapse = " "))
  }
  if (length(x) == 0) {
    return("character(0)")
  }
  # ASCII only before quoting, so that the result does not depend on the locale
  out <- iconv(enc2utf8(x), "UTF-8", "ASCII", sub = "Unicode")
  out <- encodeString(out, quote = "\"", na.encode = FALSE)
  out[is.na(x)] <- "NA"
  if (length(out) > 1) {
    out <- paste0("c(", paste(out, collapse = ", "), ")")
  }
  out
}
