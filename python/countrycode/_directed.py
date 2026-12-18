"""Private directional indexes compiled from the same snapshots as the R data."""

from __future__ import annotations

import csv
import datetime as dt
import gzip
import math
import re
import sys
from collections import defaultdict
from numbers import Integral, Real
from pathlib import Path
from typing import NamedTuple

_EPOCH = dt.date(1970, 1, 1).toordinal()
_FIELDS = [
    "origin",
    "destination",
    "date",
    "input",
    "entity",
    "output",
    "method",
    "lossy",
    "reason",
    "override",
]


class Result(NamedTuple):
    row: int | None
    value: object = None
    method: str = "direct"
    reason: str = ""


class Window(NamedTuple):
    year: int
    start: int
    end: int
    key: str

    @property
    def days(self):
        return (1 << (self.end - self.start + 1)) - 1


def _pandas_missing(value):
    pd = sys.modules.get("pandas")
    return pd is not None and (value is pd.NaT or value is pd.NA)


def window(value):
    if value is None or _pandas_missing(value):
        return None
    if (
        isinstance(value, Real)
        and not isinstance(value, Integral)
        and math.isnan(value)
    ):
        return None
    if (
        isinstance(value, Real)
        and not isinstance(value, bool)
        and 1 <= value <= 9999
        and value == int(value)
    ):
        value = int(value)
        return Window(
            value,
            dt.date(value, 1, 1).toordinal() - _EPOCH,
            dt.date(value, 12, 31).toordinal() - _EPOCH,
            f"{value:04d}",
        )
    if isinstance(value, dt.datetime):
        value = value.date()
    if isinstance(value, dt.date):
        day = value.toordinal() - _EPOCH
        return Window(value.year, day, day, value.isoformat())
    raise ValueError("date must contain calendar years or datetime.date values")


def dates(date, size):
    if date is None or _pandas_missing(date):
        return [None] * size
    if isinstance(date, (dt.date, Real)):
        return [window(date)] * size
    if isinstance(date, (str, bytes, dict)):
        raise TypeError("Invalid date")
    try:
        values = list(date)
    except TypeError as exc:
        raise TypeError("Invalid date") from exc
    periods = [window(d) for d in values]
    if len(periods) != size or len({len(w.key) for w in periods if w}) > 1:
        raise ValueError("date requires one value per input with consistent precision")
    return periods


def _mask(w, start, end):
    left, right = max(w.start, start), min(w.end, end)
    return 0 if right < left else ((1 << (right - left + 1)) - 1) << (left - w.start)


class Interval(NamedTuple):
    key: object
    kind: str
    first: int | None
    late: int | None
    early: int | None
    last: int | None

    def coverage(self, w):
        if self.kind == "annual":
            return (
                None
                if w.start != w.end and self.first <= w.year <= self.last
                else (0, 0)
            )
        if self.first is None:
            return w.days, w.days
        return _mask(w, self.late, self.early), _mask(w, self.first, self.last)


def winner(intervals, w, allowed, bounds=None):
    """Union day sets per candidate. Annual evidence never votes against days."""
    return _choose(
        (
            (span, bounds.get(span.key, allowed) if bounds else allowed)
            for span in intervals
        ),
        w,
    )


def _choose(evidence, w):
    certain, possible = defaultdict(int), defaultdict(int)
    annual = {}
    for span, limits in evidence:
        pair = span.coverage(w)
        if pair is None and limits[1]:
            lo, hi = annual.get(span.key, (0, 0))
            annual[span.key] = lo | limits[0], hi | limits[1]
        elif pair and pair[1] & limits[1]:
            certain[span.key] |= pair[0] & limits[0]
            possible[span.key] |= pair[1] & limits[1]
    if not possible:
        if len(annual) == 1:
            key = next(iter(annual))
            limits = annual[key]
            return (key, limits) if limits[0] else (None, None)
        return None, None if annual else (0, 0)
    best = max(certain, key=lambda k: certain[k].bit_count())
    second = max((v.bit_count() for k, v in possible.items() if k != best), default=0)
    if certain[best].bit_count() <= second:
        return None, None
    return best, (certain[best], possible[best])


def missing(value):
    return value is None or (isinstance(value, float) and math.isnan(value))


def normalize(value):
    return value.casefold() if isinstance(value, str) else value


def numeric(column):
    return isinstance(next((x for x in column if x is not None), None), (float, int))


def typed(value, column):
    if not value:
        return None
    if numeric(column):
        if not re.fullmatch(r"0|[1-9][0-9]*", value):
            raise ValueError(f"Invalid numeric code {value!r}")
        return int(value)
    return value


def coerce_numeric(value):
    if isinstance(value, str) and value.isdigit():
        return int(value)
    return value


class Index:
    def __init__(self, table):
        self.table = table
        self.extra = {}
        self.patterns = defaultdict(dict)
        self.compiled = {}
        self.parents = {}
        self.changes = defaultdict(list)
        self.timed_fields = set()
        self.decoders = defaultdict(list)
        self.encoders = defaultdict(list)
        self.bounds = defaultdict(list)
        self.policies = defaultdict(list)
        self.disputed = defaultdict(list)
        with gzip.open(
            Path(__file__).with_name("data") / "_directed.csv.gz",
            "rt",
            encoding="utf8",
            newline="",
        ) as stream:
            records = csv.DictReader(stream)
            marker = next(records)
            if (
                marker["kind"] != "version"
                or marker["code"] != "1"
                or int(marker["id"]) != len(table["country.name.en"])
            ):
                raise ValueError("Incompatible countrycode lookup index")
            for entry in records:
                row = int(entry["id"]) - 1
                kind, field, text, action, reason = (
                    entry[k] for k in ("kind", "scheme", "code", "method", "reason")
                )
                limits = [
                    int(entry[k]) if entry[k] else None
                    for k in ("first", "late", "early", "last")
                ]
                if kind == "parent":
                    self.parents[row] = int(text) - 1
                elif kind == "pattern":
                    self.patterns[field].setdefault(row, []).append(
                        (text, Interval(row, action, *limits))
                    )
                elif kind == "bounds":
                    self.bounds[row].append(Interval(row, kind, *limits))
                elif kind == "policy":
                    self.policies[field, row].append(
                        (
                            Interval(int(text) - 1 if text else None, kind, *limits),
                            action,
                            reason,
                        )
                    )
                else:
                    value = typed(text, table[field])
                    key = (field, normalize(value))
                    if kind == "encode":
                        self.extra[field, row] = Result(row, value, action, reason)
                    elif kind in ("decode", "remove"):
                        self.changes[field].append((kind, normalize(value), row))
                    elif kind == "ambiguous":
                        self.disputed[key].append(Interval(row, action, *limits))
                    elif kind in ("annual", "period", "timeless"):
                        self.timed_fields.add(field)
                        if action != "encode":
                            self.decoders[key].append(Interval(row, kind, *limits))
                        if action != "decode":
                            self.encoders[field, row].append(
                                Interval(value, kind, *limits)
                            )
                    else:
                        raise ValueError("Unknown index record")

    def exact(self, field, base):
        lookup = base.copy()
        for kind, key, _ in self.changes[field]:
            if kind == "remove":
                lookup.pop(key, None)
        for kind, key, row in self.changes[field]:
            if kind == "decode":
                lookup[key] = [row]
        return lookup

    def regex(self, field):
        if field in self.compiled:
            return self.compiled[field]
        replacements = self.patterns[field]
        patterns = [
            (re.compile(p, re.IGNORECASE), row, None)
            for row, p in enumerate(self.table[field])
            if p
            and not any(span.kind != "dated" for _, span in replacements.get(row, ()))
        ]
        for row, entries in replacements.items():
            for pattern, span in entries:
                patterns.append((re.compile(pattern, re.IGNORECASE), row, span))
        self.compiled[field] = patterns
        return patterns

    def cell(self, row, dest, mode):
        patch = self.extra.get((dest, row))
        if patch:
            if patch.method == "reconcile" and mode == "strict":
                return Result(row, None, "missing", "No direct assignment")
            return patch
        col = self.table[dest]
        value = col[row] if row < len(col) else None
        return (
            Result(row, value)
            if value is not None
            else Result(row, None, "missing", "No destination code")
        )

    def name(self, row):
        return (
            self.cell(row, "country.name.en", "strict").value
            if row is not None
            else None
        )

    def candidates(self, value, origin, patterns, lookup, w, mode):
        key = origin, normalize(value)
        static = not w or origin not in self.timed_fields
        if any(
            span.kind == "timeless"
            or (static and span.kind == "static")
            or (w is not None and span.kind == "period" and span.coverage(w)[1])
            for span in self.disputed.get(key, ())
        ):
            return None, None
        if patterns is None:
            if static:
                # A static origin leaves the whole window for the destination.
                return lookup.get(key[1], []), (w.days, w.days) if w else None
            spans = self.decoders.get(key, ())
        else:
            spans = []
            specific = []
            text = str(value).strip()
            for pattern, row, span in patterns:
                if pattern.search(text):
                    if span is not None and span.kind == "dated":
                        if w and span.coverage(w)[1]:
                            specific.append(span)
                    elif span is None or span.kind != "period":
                        spans.append(Interval(row, "timeless", None, None, None, None))
                    elif w:
                        spans.append(span)
            if specific:
                spans = specific
            if not w:
                rows = list(dict.fromkeys(s.key for s in spans))
                if mode == "legacy" and len(rows) > 1:
                    rows = [r for r in rows if self.parents.get(r) not in rows]
                return rows, None
        full = w.days, w.days
        limits = {
            span.key: self.entity_days(span.key, w)
            for span in spans
            if span.key in self.bounds
        }
        row, days = winner(spans, w, full, limits)
        if days is None:
            return None, None
        return ([] if row is None else [row]), days

    def entity_days(self, row, w):
        if row not in self.bounds:
            return w.days, w.days
        lo = hi = 0
        for bound in self.bounds[row]:
            minimum, maximum = bound.coverage(w)
            lo |= minimum
            hi |= maximum
        return lo, hi

    def timed(self, row, dest, mode, w, days):
        direct = self.encoders.get((dest, row), ())
        available = days
        evidence = []
        methods = {}
        blocked = None
        for policy, action, why in self.policies.get((dest, row), ()):
            if action == "reconcile" and mode == "strict":
                continue
            lo, hi = policy.coverage(w)
            if not hi & days[1]:
                continue
            # Only an explicit block can remove direct evidence.
            if action == "missing":
                available = available[0] & ~hi, available[1] & ~lo
                blocked = why
                continue
            certain, possible = self.entity_days(policy.key, w)
            allowed = days[0] & lo & certain, days[1] & hi & possible
            if not allowed[1]:
                continue
            for span in self.encoders.get((dest, policy.key), ()):
                coverage = span.coverage(w)
                if coverage is not None and not coverage[1] & allowed[1]:
                    continue
                evidence.append((span, allowed))
                methods[span.key] = action, why
        if blocked and not available[1] and not evidence:
            return Result(row, None, "blocked", blocked)
        evidence.extend((span, available) for span in direct)
        code, covered = _choose(evidence, w)
        method, reason = methods.get(code, ("direct", ""))
        if covered is None:
            return Result(row, None, "ambiguous", "No unique daily winner")
        if code is None:
            return Result(row, None, "missing", "No dated destination code")
        return Result(row, code, method, reason)

    def loss(self, r, dest, w, mode, origins):
        if r.value is None or r.row is None:
            return ""
        if r.method == "reconcile":
            return "TRUE"
        if dest == "country.name.en":
            field = "country.name.en.regex"
            rows, _ = self.candidates(r.value, field, self.regex(field), {}, w, mode)
            return "FALSE" if rows == [r.row] else "TRUE"
        if (
            dest not in origins
            or dest.endswith(".regex")
            or dest.startswith("country.")
        ):
            return ""
        # Reverse the public result, preserving the source spelling only in the CSV.
        value = coerce_numeric(r.value)
        key = normalize(value)
        if w and dest in self.timed_fields:
            rows, _ = self.candidates(value, dest, None, {}, w, mode)
        else:
            rows = self.exact(
                dest,
                {
                    normalize(v): [i]
                    for i, v in enumerate(self.table[dest])
                    if v is not None
                },
            ).get(key)
        return "FALSE" if rows == [r.row] else "TRUE"

    def resolve(self, candidates, dest, mode, w):
        rows, days = candidates
        if rows is None or (len(rows) > 1 and mode == "strict"):
            return Result(None, None, "ambiguous", "Multiple possible entities")
        if not rows:
            return Result(
                None,
                None,
                "unmatched",
                "Unknown input" if not w else "No dated origin code",
            )
        if w and dest in self.timed_fields:
            return self.timed(rows[0], dest, mode, w, days)
        if len(rows) == 1:
            return self.cell(rows[0], dest, mode)
        matches = [
            v for row in rows if (v := self.cell(row, dest, mode)).value is not None
        ]
        if len(matches) == 1:
            return matches[0]
        if matches:
            return Result(None, None, "ambiguous", "Multiple possible entities")
        return Result(None, None, "missing", "No destination code")

    def convert(
        self,
        source,
        origin,
        destinations,
        exact_lookup,
        use_regex,
        mode,
        date,
        csv_path,
        decisions,
        origins,
    ):
        dictionary = self.table
        result = [None] * len(source)
        all_ambiguous = {}
        unknown = (object(), None)
        # The interoperable CSV format has no type column. Never silently
        # collapse a character code and a numeric value with the same text.
        if (
            (csv_path is not None or decisions is not None)
            and not numeric(dictionary[origin])
            and any(not missing(v) and not isinstance(v, str) for v in source)
        ):
            raise ValueError("Decision CSVs require text inputs for character origins")
        periods = dates(date, len(source))
        patterns = self.regex(origin) if use_regex else None
        if not use_regex:
            exact_lookup = self.exact(origin, exact_lookup)
        precision = next(
            (len(w.key) for w in periods if w), None if date is not None else 0
        )
        edits = (
            read_overrides(csv_path, origin, destinations, dictionary, precision)
            if csv_path
            else {}
        )
        records = {}
        decoded = {}
        # Cache only inside this call. Two equal codes in different periods
        # need independent matches, even when using fallback destinations.
        keys = []
        for value, w in zip(source, periods):
            if missing(value) or (date is not None and not w):
                key = (None, w)
                decoded[key] = None
            else:
                normalized = str(value).strip() if use_regex else normalize(value)
                # An unknown static exact key has no candidates. Share that
                # result even across millions of distinct invalid inputs.
                if (
                    not use_regex
                    and w is None
                    and normalized not in exact_lookup
                    and (origin, normalized) not in self.disputed
                ):
                    key = unknown
                    decoded[key] = ([], None)
                else:
                    key = (normalized, w)
                    if key not in decoded:
                        decoded[key] = self.candidates(
                            value, origin, patterns, exact_lookup, w, mode
                        )
            keys.append(key)
        for dest in destinations:
            if dest not in dictionary:
                raise KeyError(dest)
            answers = {}
            for key, candidates in decoded.items():
                if candidates is None:
                    answers[key] = Result(
                        None,
                        None,
                        "missing_input",
                        "Missing date"
                        if date is not None and key[1] is None
                        else "Missing input",
                    )
                else:
                    answers[key] = self.resolve(candidates, dest, mode, key[1])
            for i, key in enumerate(keys):
                r = answers[key]
                output = coerce_numeric(r.value)
                if csv_path or decisions is not None:
                    w = key[1]
                    day = date_key(w, date is not None)
                    value = input_key(
                        None if missing(source[i]) else source[i],
                        dictionary[origin],
                    )
                    csv_key = dest, day, value
                    edit = edits.get(csv_key, "")
                    if (
                        decisions is not None
                        and (csv_key, r.method == "missing_input") not in records
                    ):
                        loss = self.loss(r, dest, w, mode, origins)
                        records[csv_key, r.method == "missing_input"] = (
                            origin,
                            dest,
                            day,
                            value,
                            self.name(r.row),
                            r.value,
                            r.method,
                            loss,
                            r.reason,
                            edit,
                        )
                    if edit and r.method != "missing_input":
                        output = (
                            None if edit == "<NA>" else typed(edit, dictionary[dest])
                        )
                if result[i] is None:
                    if output is not None:
                        result[i] = output
                        all_ambiguous.pop(i, None)
                    elif r.method == "ambiguous":
                        all_ambiguous[i] = []
        return result, all_ambiguous, records


def date_key(w, dated):
    return w.key if w else "<NA>" if dated else ""


def input_key(value, column):
    if value is None:
        return ""
    if numeric(column):
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            raise ValueError("Invalid numeric input")
        if isinstance(value, float):
            if math.isinf(value):
                return "Inf" if value > 0 else "-Inf"
            if value.is_integer():
                return str(int(value))
    return str(value)


def read_overrides(path, origin, destinations, table, precision):
    result = {}
    with open(path, encoding="utf-8-sig", newline="") as stream:
        reader = csv.DictReader(stream)
        if sorted(reader.fieldnames or []) != sorted(_FIELDS):
            raise ValueError("Invalid decision CSV columns")
        for record in reader:
            if None in record.values() or None in record:
                raise ValueError("Invalid decision CSV row")
            dest = record["destination"]
            if record["origin"] != origin or dest not in destinations:
                raise ValueError("Incompatible decision CSV schemes")
            day = record["date"]
            if day == "<NA>" or record["method"] == "missing_input":
                continue
            if precision is not None and len(day) != precision:
                raise ValueError("Incompatible date precision")
            if (
                day
                and not (
                    len(day) == 4 and day.isascii() and day.isdecimal() and int(day) > 0
                )
                and (len(day) != 10 or dt.date.fromisoformat(day).isoformat() != day)
            ):
                raise ValueError("Invalid decision date")
            value = record["input"]
            if numeric(table[origin]):
                if not re.fullmatch(
                    r"[+-]?(?:[0-9]+(?:[.][0-9]*)?|[.][0-9]+)(?:[eE][+-]?[0-9]+)?|-?Inf",
                    value,
                ):
                    raise ValueError("Invalid numeric input")
                number = (
                    int(value) if re.fullmatch(r"[+-]?[0-9]+", value) else float(value)
                )
                value = input_key(number, table[origin])
            key = dest, day, value
            if key in result:
                raise ValueError("Duplicate decision CSV key")
            override = record["override"]
            if override and override != "<NA>":
                typed(override, table[dest])
            result[key] = override
    return result


def write_decisions(path, records):
    with open(path, "w", encoding="utf8", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(_FIELDS)
        writer.writerows(records.values())
