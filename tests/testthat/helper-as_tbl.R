# For tests that mock the clock of as_tbl_drop_pending() or make a drop fail:
# at the end of the test, forgets the time of the last refusal and drops the views that are still pending.
# Call it first, so that it runs after the test's own clean-up, such as a rollback.
local_as_tbl_views <- function(frame = parent.frame()) {
  withr::defer(
    {
      as_tbl_views$retry_after <- -Inf
      as_tbl_drop_pending()
    },
    envir = frame
  )
}
