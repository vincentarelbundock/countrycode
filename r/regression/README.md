# Legacy conversion regression check

Run `make check-legacy` from the repository root with R, Python 3.11+,
Git and tar. The comparison uses the working tree and the local Git
commit `5c70db1` (`pre-directed-mappings`). A shallow clone must contain
that commit. Rebuild the dictionaries first if you changed their sources.

The check compares all ten public data files, then runs each version
in separate processes with temporary R libraries. For each of the 32
exact origins it converts all populated codes plus one missing input
to each of 764 destinations using default arguments. It exits nonzero
on a difference in values, types or warning messages, or a runtime error.

The fixed baseline covers 5,389,256 comparisons per language. Review any
intentional dictionary changes before updating the baseline and coverage.
For randomized names, overrides and fallback behavior, see the separate
[fuzz harness](../../sandbox/fuzz/README.md).
