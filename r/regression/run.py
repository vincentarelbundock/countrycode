"""Run from the repository root with make check-legacy. No network required."""

import json
import subprocess
import sys
import tempfile
import warnings
from pathlib import Path

HERE = Path(__file__).resolve().parent
BASELINE = "5c70db1577dbe69ab3a69c372df02ccc8887052a"


def check_python(root, tmp, baseline):
    sys.path.insert(0, str(root / "python"))
    from countrycode.countrycode import _BUILTIN_CODELIST as data
    from countrycode.countrycode import countrycode

    # Freeze coverage from the old runtime, independent of candidate changes.
    origins = tmp / "origins.txt"
    if baseline:
        from countrycode.countrycode import _VALID_DEFAULT_ORIGINS

        exact = sorted(
            k
            for k in _VALID_DEFAULT_ORIGINS
            if not k.startswith("country.") and k != "un_m49"
        )
        origins.write_text("\n".join(exact) + "\n")

    count = 0
    for origin in origins.read_text().splitlines():
        inputs = [v for v in data[origin] if v is not None] + [None]
        path = tmp / f"{origin}.jsonl"
        with path.open("w" if baseline else "r") as stream:
            for dest in data:
                with warnings.catch_warnings(record=True) as caught:
                    warnings.simplefilter("always")
                    values = countrycode(inputs, origin, dest)
                messages = [(w.category.__name__, str(w.message)) for w in caught]
                # Compare serialized rows so 1, 1.0 and True remain distinct.
                row = json.dumps([dest, type(values).__name__, values, messages]) + "\n"
                if baseline:
                    stream.write(row)
                elif row != stream.readline():
                    raise SystemExit(f"Python regression: {origin} -> {dest}")
                count += len(inputs)
            if not baseline and stream.readline():
                raise SystemExit(f"Missing Python destinations for {origin}")
    print(f"Python: {count:,} comparisons", flush=True)


def run(tmp):
    before = tmp / "baseline"
    before.mkdir()
    archive = tmp / "baseline.tar"
    subprocess.run(
        [
            "git",
            "archive",
            "-o",
            archive,
            BASELINE,
            "r",
            "python/countrycode",
            "dictionary/codelist_without_cldr.csv",
            "dictionary/codelist_panel_without_cldr.csv",
        ],
        check=True,
    )
    subprocess.run(["tar", "xf", archive, "-C", before], check=True)
    subprocess.run(
        ["Rscript", "--vanilla", "scripts/check-dictionary.R", before], check=True
    )
    for stage, root in [("baseline", before), ("candidate", Path.cwd())]:
        print(f"Checking {stage}", flush=True)
        subprocess.run([sys.executable, "-I", __file__, root, tmp, stage], check=True)
        lib = tmp / f"lib-{stage}"
        lib.mkdir()
        subprocess.run(
            ["R", "CMD", "INSTALL", "--no-docs", "--no-help", "-l", lib, root / "r"],
            check=True,
        )
        subprocess.run(
            ["Rscript", "--vanilla", HERE / "check.R", lib, tmp, stage], check=True
        )


if __name__ == "__main__":
    if len(sys.argv) == 4:
        check_python(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3] == "baseline")
    else:
        with tempfile.TemporaryDirectory() as directory:
            run(Path(directory))
        print("All public data and exact conversions matched.")
