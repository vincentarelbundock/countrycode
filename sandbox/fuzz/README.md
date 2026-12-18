# Compare legacy conversions with GitHub main

Run from the repository root with Python 3.11+, R, the R package
`jsonlite`, Git and tar. The harness installs R packages in temporary
libraries. Python needs only its standard library.

```sh
make fuzz-legacy
python3 sandbox/fuzz/run.py --cases 20000 --seed 91 --out build/fuzz-91
```

Each run fetches `origin/main` and records its commit. The candidate is
the current working tree, including local edits under `r/` and
`python/countrycode/`. Rebuild the dictionaries first if testing source
changes. Each version runs in a fresh process with its own data. The harness
calls the baseline with its default arguments and the candidate with
`mode="legacy"`. It compares R with R and Python with Python. It omits dates,
strict mode and decision files because the baseline predates those features.

The default seed is 394. The 10,000 random calls sample the baseline's
codes and five languages, with repeated and missing inputs, alternate case,
padding, punctuation, Unicode normalization, malformed numbers, combined
names, ordered destinations, explicit matcher defaults, overrides and
replacement options. The same inputs exercise R vectors and factors and
Python scalars, lists and tuples. Five fixed controls and six error or
empty-input cases run alongside the random calls.

## Inspect a difference

Reports go to `build/fuzz/`. Use a different `--out` to retain several runs.

- `metadata.json` records both Git revisions, the seed and coverage counts.
- `cases.json` contains the generated calls in order.
- `summary.json` counts calls and changed fields by language. Counts for
  fields overlap. Identical exceptions are included in identical calls.
- `values.csv` lists individual changes using zero-based case IDs and input
  positions. Input and output cells use JSON literals to distinguish
  strings, numbers and nulls.
- `differences.jsonl` records the full call and both outcomes, including
  warnings, errors, result types and length changes.

Only four explicit Soviet mapping controls are allowed to differ, and only
when both outputs match the specified pair. All other differences are
reported for review, including Soviet inputs found by random generation.
A difference does not by itself establish a regression. The Python command
returns 1 for unexpected changes or warning-only changes and 0 for agreement
apart from the expected controls. Check that the run completed and printed
the report location before reading the results.

## Replay

Use the baseline hash from `metadata.json` for offline replay. Keep the
same candidate checkout to reproduce the original comparison.

```sh
python3 sandbox/fuzz/run.py --baseline 5c70db1 --replay build/fuzz/cases.json --case 1385
```

Omit `--case` to replay the entire corpus. Omit `--baseline` to compare
against the latest GitHub main. Replay writes to `build/fuzz-replay/` by
default. Saved cases give exact inputs even if the generator changes.
