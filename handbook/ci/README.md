---
status: draft
---

# Continuous integration

What the GitHub Actions workflows under [`.github/workflows/`](/.github/workflows/) check for this repository,
grouped by the question each answers, and what none of them checks.
How each workflow works is its own file's, whose header comment says why it is shaped as it is;
running the same tests locally is [`testing/`](/handbook/testing/README.md)'s.

**Most workflows come from a shared template.**
Their steps call composite actions from [`cynkra/cynkratemplate`](https://github.com/cynkra/cynkratemplate) at `@main`,
so a change in how a check runs usually lands there and reaches this repository without a change here.
The steps that run `./.github/workflows/custom/` actions are this repository's own:
`before-install` turns off the installed-size check and the fallback upload,
and `after-install` makes `R CMD check` fail on errors only before R 4.3.

**Does the package pass `R CMD check`?**

* [`R-CMD-check.yaml`](/.github/workflows/R-CMD-check.yaml), named `rcc`, checks every pull request to the default branch and to a release branch,
  pushes to the default and release branches, the merge queue, and a nightly run,
  and skips its checks for a pull request that changes documentation only.
  Before the check it restyles the code, updates the snapshots, re-documents the package, and re-renders the README,
  and commits the result where it may push, so a commit may arrive on a branch after it is pushed.
  [`R-CMD-check-status.yaml`](/.github/workflows/R-CMD-check-status.yaml) reports its result as a commit status.
  [`commit-suggest.yaml`](/.github/workflows/commit-suggest.yaml) posts the formatting it would have committed on a pull request,
  and [`format-suggest.yaml`](/.github/workflows/format-suggest.yaml) suggests formatting on pull requests from forks.
  [`each.yaml`](/.github/workflows/each.yaml) starts `rcc` for each commit of a branch named `each-*`.
* [`R-CMD-check-dev.yaml`](/.github/workflows/R-CMD-check-dev.yaml), named `rcc dev`, checks daily, on version tags, and on demand, against the development version of each dependency in turn.
* [`rhub.yaml`](/.github/workflows/rhub.yaml) runs the CRAN check flavors `rcc` does not cover, on demand.

**Does a new duckplyr break the packages that depend on it?**
[`revdep.yaml`](/.github/workflows/revdep.yaml) runs on a push to a `revdep*` branch,
and [`revdep2.yaml`](/.github/workflows/revdep2.yaml) and [`revdep4.yaml`](/.github/workflows/revdep4.yaml) run on demand;
all three check duckplyr's CRAN reverse dependencies against the development version.
`pkg_review()` in [`R/revdep.R`](/R/revdep.R), which is not part of the built package,
clones one of them under `.sync/cran/` for a closer look.
dplyr's reverse dependencies run against duckplyr through the rigged dplyr instead,
which no workflow here checks ([`dplyr-alignment/rigged-dplyr/`](/handbook/dplyr-alignment/rigged-dplyr/README.md)).

**Is the generated code current?**
No workflow runs the sync pipeline or compares its output with the committed files,
so generated code drifts from its generators silently until the next manual sync.

**Is a release ready, and is it submitted and published?**
[`release-gate.yaml`](/.github/workflows/release-gate.yaml) runs the mechanical release checks on a release branch,
and [`builders.yaml`](/.github/workflows/builders.yaml) uploads the checked tarball to win-builder and macbuilder; both run on demand.
[`cran-submission.yaml`](/.github/workflows/cran-submission.yaml), also run on demand, submits the tarball to CRAN
and drafts a GitHub release in the repository it runs in;
[`release-status.yaml`](/.github/workflows/release-status.yaml) tags the commit and publishes that draft,
nightly, once Posit's package manager serves the version.
All four call the reusable workflows of [`krlmlr/r-release-actions`](https://github.com/krlmlr/r-release-actions),
and the header of `cran-submission.yaml` holds the release process.
How their predecessors were used for 1.2.2 is [`releases/`](/handbook/releases/README.md)'s.

**Does a change make the package slower?**
[`touchstone-receive.yaml`](/.github/workflows/touchstone-receive.yaml) runs the TPC-H benchmark
on a pull request that changes `R/`, `DESCRIPTION`, `touchstone/`, or the touchstone workflows,
and [`touchstone-comment.yaml`](/.github/workflows/touchstone-comment.yaml) posts the result on the pull request
([`benchmarks/`](/handbook/benchmarks/README.md)).

**Everything else.**
[`pkgdown.yaml`](/.github/workflows/pkgdown.yaml) builds the website from `docs*` branches,
from release branches named `release-X.Y.Z`, also under `claude/`, and on demand,
as `rcc` does from the default branch;
[`delete-branch.yaml`](/.github/workflows/delete-branch.yaml) deletes the head branch of a closed pull request on demand;
[`lock.yaml`](/.github/workflows/lock.yaml) locks stale issue threads;
and [`handbook.yaml`](/.github/workflows/handbook.yaml) checks this handbook ([`meta/local/`](/handbook/meta/local/README.md)).
No workflow bumps the development version or `NEWS.md`: the fledge workflow that did so daily is removed.

*To deepen: verify the triggers against recent runs, and say which `rcc` jobs a pull request from a fork skips.*
