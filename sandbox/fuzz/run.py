"""Differential fuzzing of undated countrycode calls against GitHub main."""

import argparse
import csv
import gzip
import json
import random
import subprocess
import sys
import tempfile
import unicodedata
import warnings
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
EDGE = [
    "",
    " ",
    "NA",
    "N/A",
    "NULL",
    "0",
    "Atlantis",
    "?",
    "Côte d’Ivoire",
    "Congo",
    "Korea",
    "Guinea",
    "China Taiwan",
    "Canada Germany",
    "Russia (USSR)",
    "Belarus (USSR)",
    "U.S.S.R.",
    "España",
    "中国",
    "🇨🇦",
]
COMMON = [
    "iso3c",
    "iso2c",
    "iso3n",
    "country.name",
    "cowc",
    "cown",
    "gwc",
    "gwn",
    "p4c",
    "p4n",
    "p5c",
    "vdem",
    "continent",
    "genc3n",
    "unicode.symbol",
]


def save(path, obj):
    path.write_text(
        json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf8"
    )


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def corpus(base, count, seed):
    rng = random.Random(seed)
    with gzip.open(
        base / "python/countrycode/data/codelist.csv.gz",
        "rt",
        encoding="utf8",
        newline="",
    ) as f:
        rows = list(csv.DictReader(f))
    with (ROOT / "dictionary/mappings/schemes.csv").open(encoding="utf8") as f:
        schemes = list(csv.DictReader(f))
    numeric = {s["scheme"] for s in schemes if s["type"] == "numeric"}
    origins = [s["scheme"] for s in schemes if s["origin_kind"] != "disabled"]
    names = [k for k in origins if k.endswith(".regex")]
    fields = list(rows[0])
    rng.shuffle(fields)
    pools = {}
    for k in origins:
        col = k.removesuffix(".regex")
        pools[k] = [int(r[col]) if k in numeric else r[col] for r in rows if r[col]]

    def mutate(k):
        v = rng.choice(pools[k])
        if rng.random() < 0.10:
            return None
        if rng.random() < 0.45:
            return v
        if k in numeric:
            return rng.choice([v - 1, v + 1, v + 0.5, 0, -1, rng.randrange(-500, 5000)])
        op = rng.randrange(10)
        if op == 0:
            return v.lower()
        if op == 1:
            return v.upper()
        if op == 2:
            return rng.choice([" ", "\t", "\u00a0"]) + v + " "
        if op == 3:
            return unicodedata.normalize("NFD", v)
        if op == 4:
            return rng.choice(EDGE)
        if op == 5:
            return v + " (" + rng.choice(pools[k]) + ")"
        if op == 6:
            return v.lstrip("0") if v.isdigit() else v.zfill(len(v) + 1)
        i = rng.randrange(len(v))
        return (
            v[:i]
            + rng.choice(["", ".", "-", "é", "'", "/", " ", "ß", "中"])
            + v[i + 1 :]
        )

    # Explicit controls keep the intentional pilot changes separate from the
    # fuzz results. Only count a control as expected if both values match.
    cases = []
    for src, origin, dest, old, new in [
        ("USSR", "country.name", "p4c", "RUS", "USR"),
        ("Soviet Union", "country.name", "country.name", "Russia", "Soviet Union"),
        ("USR", "p4c", "iso3c", None, "RUS"),
        (364, "p5n", "country.name", None, "Soviet Union"),
        ("CAN", "iso3c", "iso2c", "CA", "CA"),
    ]:
        cases.append(
            {
                "origin": origin,
                "values": [src],
                "numeric": origin in numeric,
                "shape": "scalar",
                "dest": [dest],
                "nomatch": "default",
                "warn": False,
                "control": [old, new],
            }
        )
    for i in range(count):
        k = (
            origins[i % len(origins)]
            if i < len(origins) or i % 4
            else rng.choice(names)
        )
        origin = k
        if k in names and rng.random() < 0.65:
            origin = k.removesuffix(".regex")
            if origin == "country.name.en" and rng.random() < 0.5:
                origin = "country.name"
        dest = [
            fields[i % len(fields)]
            if i < len(fields) or rng.random() < 0.35
            else rng.choice(COMMON)
        ]
        if rng.random() < 0.25:
            dest += rng.sample([d for d in COMMON if d != dest[0]], rng.randint(1, 2))
        n = rng.choice([1, 1, 2, 5, 10, 25, 50, 100])
        values = [mutate(k) for _ in range(n)]
        if n > 2 and rng.random() < 0.65:
            values[-1] = values[0]
        shape = rng.choice(
            ["list", "tuple", "factor"] if k not in numeric else ["list", "tuple"]
        )
        if n == 1 and rng.random() < 0.75:
            shape = "scalar"
        replacement = 9999 if dest[0] in numeric else "unmatched"
        case = {
            "origin": origin,
            "values": values,
            "numeric": k in numeric,
            "dest": dest,
            "shape": shape,
            "warn": rng.choice([True, False]),
            "nomatch": rng.choice(["default"] * 6 + ["keep", "replace"]),
            "replacement": replacement,
        }
        if rng.random() < 0.12 and values[0] not in (None, ""):
            case["override"] = {str(values[0]): replacement}
        if rng.random() < 0.12:
            case["regex"] = k in names
        cases.append(case)
    # Invalid inputs check the exceptions too, independently of random draws.
    for origin, dest, values in [
        ("iso3n", "iso3c", ["004"]),
        ("unknown", "iso2c", ["CAN"]),
        ("iso3c", "unknown", ["CAN"]),
        ("un_m49", "iso3c", ["004"]),
        ("country.name", "iso3c", []),
        ("iso3c", "iso2c", []),
    ]:
        cases.append(
            {
                "origin": origin,
                "dest": [dest],
                "values": values,
                "numeric": False,
                "shape": "list",
                "nomatch": "default",
                "warn": True,
            }
        )
    return cases


def python_worker(root, mode, src, out):
    sys.path.insert(0, str(Path(root) / "python"))
    from countrycode import countrycode

    def run(c):
        args = {"warn": c["warn"]}
        if mode == "legacy":
            args["mode"] = "legacy"
        if c["nomatch"] != "default":
            args["nomatch"] = None if c["nomatch"] == "keep" else c["replacement"]
        if "override" in c:
            args["custom_match"] = {
                (float(k) if c["numeric"] else k): v for k, v in c["override"].items()
            }
        if "regex" in c:
            args["origin_regex"] = c["regex"]
        x = c["values"]
        if c["shape"] == "scalar":
            x = x[0]
        elif c["shape"] == "tuple":
            x = tuple(x)
        with warnings.catch_warnings(record=True) as caught:
            warnings.simplefilter("always")
            try:
                y = countrycode(
                    x,
                    c["origin"],
                    c["dest"][0] if len(c["dest"]) == 1 else c["dest"],
                    **args,
                )
                v = y if isinstance(y, (tuple, list)) else [y]
                result = {
                    "type": type(y).__name__,
                    "values": v,
                    "types": [type(t).__name__ for t in v],
                }
            except Exception as e:  # noqa: BLE001 - exceptions are comparison data
                result = {"error": type(e).__name__, "message": str(e)}
        result["warnings"] = [[w.category.__name__, str(w.message)] for w in caught]
        return result

    with open(out, "w", encoding="utf8") as f:
        json.dump(
            [run(c) for c in json.loads(Path(src).read_text(encoding="utf8"))],
            f,
            ensure_ascii=False,
        )


def evaluate(root, mode, src, tmp):
    lib = tmp / mode
    lib.mkdir()
    # Installation keeps namespace-qualified data lookups isolated in R.
    subprocess.run(
        ["R", "CMD", "INSTALL", "--no-docs", "--no-help", "-l", lib, root / "r"],
        check=True,
    )
    for lang, cmd in [
        ("r", ["Rscript", "--vanilla", HERE / "run.R", lib]),
        ("python", [sys.executable, "-I", HERE / "run.py", "worker", root]),
    ]:
        print(f"Running {lang} {mode}", flush=True)
        subprocess.run([*cmd, mode, src, tmp / f"{lang}-{mode}.json"], check=True)


def compare(cases, tmp, out, offset=0):
    summary = {}
    total = Counter()
    with (
        (out / "differences.jsonl").open("w", encoding="utf8") as report,
        (out / "values.csv").open("w", encoding="utf8", newline="") as table,
    ):
        writer = csv.writer(table)
        writer.writerow(
            [
                "language",
                "id",
                "position",
                "category",
                "origin",
                "destinations",
                "input",
                "main",
                "legacy",
            ]
        )
        for lang in ("r", "python"):
            old, new = [
                json.loads((tmp / f"{lang}-{m}.json").read_text(encoding="utf8"))
                for m in ("main", "legacy")
            ]
            stats = Counter()
            changed = Counter()
            by_origin = Counter()
            matched_errors = 0
            changed_values = 0
            for i, (case, a, b) in enumerate(zip(cases, old, new, strict=True)):
                fields = sorted(k for k in a.keys() | b.keys() if a.get(k) != b.get(k))
                if "control" in case:
                    if any(
                        r.get("values") != [v] or r["warnings"]
                        for r, v in zip((a, b), case["control"])
                    ):
                        fields.append("failed_control")
                    elif case["control"][0] != case["control"][1]:
                        fields = ["expected"]
                if not fields:
                    matched_errors += "error" in a
                    stats["identical"] += 1
                    continue
                category = (
                    "expected"
                    if fields == ["expected"]
                    else "warnings"
                    if fields == ["warnings"]
                    else "unexpected"
                )
                stats[category] += 1
                if category != "expected":
                    changed.update(fields)
                    by_origin[case["origin"]] += 1
                if "values" in a and "values" in b:
                    for pos, (v, m, l) in enumerate(
                        zip(case["values"], a["values"], b["values"])
                    ):
                        if m != l or type(m) != type(l):
                            writer.writerow(
                                [
                                    lang,
                                    i + offset,
                                    pos,
                                    category,
                                    case["origin"],
                                    " ".join(case["dest"]),
                                    *(
                                        json.dumps(z, ensure_ascii=False)
                                        for z in (v, m, l)
                                    ),
                                ]
                            )
                            changed_values += category != "expected"
                record = {
                    "language": lang,
                    "id": i + offset,
                    "category": category,
                    "fields": fields,
                    "case": case,
                    "main": a,
                    "legacy": b,
                }
                print(json.dumps(record, ensure_ascii=False), file=report)
            print(lang, dict(stats))
            summary[lang] = {
                "calls": stats,
                "identical_errors": matched_errors,
                "changed_fields": changed,
                "changed_values": changed_values,
                "differences_by_origin": dict(by_origin.most_common()),
            }
            total.update(stats)
    save(out / "summary.json", summary)
    print(f"Reports in {out}")
    return bool(total["unexpected"] or total["warnings"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cases", type=int, default=10000)
    parser.add_argument("--seed", type=int, default=394)
    parser.add_argument(
        "--baseline", help="Local Git revision instead of fetching origin/main"
    )
    parser.add_argument(
        "--out",
        type=Path,
        help="Report directory (default build/fuzz or build/fuzz-replay)",
    )
    parser.add_argument("--replay", type=Path, help="Read an existing cases.json")
    parser.add_argument("--case", type=int, help="Replay one zero-based case ID")
    args = parser.parse_args()
    if args.cases < 1:
        parser.error("--cases must be positive")
    single = args.case is not None
    default = ROOT / "build" / ("fuzz-replay" if args.replay or single else "fuzz")
    out = (args.out or default).resolve()
    if args.replay and args.replay.resolve() == out / "cases.json":
        parser.error("Choose a separate --out directory to preserve your original run")
    out.mkdir(parents=True, exist_ok=True)
    if not args.baseline:
        subprocess.run(
            ["git", "fetch", "--no-tags", "origin", "refs/heads/main"],
            cwd=ROOT,
            check=True,
        )
    base = git("rev-parse", "--verify", f"{args.baseline or 'FETCH_HEAD'}^{{commit}}")
    with tempfile.TemporaryDirectory() as temp:
        tmp = Path(temp)
        before = tmp / "baseline"
        before.mkdir()
        archive = tmp / "main.tar"
        subprocess.run(
            ["git", "archive", base, "r", "python/countrycode", "-o", archive],
            cwd=ROOT,
            check=True,
        )
        subprocess.run(["tar", "xf", archive, "-C", before], check=True)
        cases = (
            json.loads(args.replay.read_text(encoding="utf8"))
            if args.replay
            else corpus(before, args.cases, args.seed)
        )
        if single:
            if not 0 <= args.case < len(cases):
                parser.error("Case ID outside corpus")
            cases = [cases[args.case]]
        meta = {
            "baseline": base,
            "head": git("rev-parse", "HEAD"),
            "dirty": bool(
                git("status", "--porcelain", "--", "r", "python/countrycode")
            ),
            "seed": None if args.replay else args.seed,
            "calls": len(cases),
            "replay_id": args.case,
            "origins": len({c["origin"] for c in cases}),
            "destinations": len({d for c in cases for d in c["dest"]}),
            "inputs": sum(len(c["values"]) for c in cases),
        }
        print(meta, flush=True)
        save(out / "metadata.json", meta)
        src = out / "cases.json"
        save(src, cases)
        evaluate(before, "main", src, tmp)
        evaluate(ROOT, "legacy", src, tmp)
        return compare(cases, tmp, out, args.case or 0)


if __name__ == "__main__":
    if sys.argv[1:2] == ["worker"]:
        python_worker(*sys.argv[2:])
    else:
        sys.exit(main())
