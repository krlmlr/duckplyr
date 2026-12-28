# Garbage collection for tests of objects that are released in layers:
# a frame releases its relation, which releases its parent frame, and so on.
# Each layer takes a garbage collection to unravel.

# Collects several times, for the assertion that an object is still alive
gc_repeat <- function(n = 5) {
  for (i in seq_len(n)) {
    gc()
  }
  invisible()
}

# Collects until `done()` returns `TRUE`, at most `n` times,
# for the assertion that an object is eventually released.
# Returns the last value of `done()`.
gc_until <- function(done, n = 20) {
  for (i in seq_len(n)) {
    gc()
    if (isTRUE(done())) {
      return(TRUE)
    }
  }
  FALSE
}
