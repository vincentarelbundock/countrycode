"""Country-code conversion functions."""

from __future__ import annotations

import csv
import importlib
import os
import re
import sys
import warnings
from collections.abc import Mapping, Sequence
from functools import cache
from pathlib import Path
from typing import Any

from ._directed import Index, write_decisions
from ._directed import coerce_numeric as _coerce_numeric
from ._directed import missing as _is_missing

pkg_dir = Path(__file__).resolve().parent

_DEFAULT_NOMATCH = object()
_REGEX_ORIGINS = {
    "country.name.de.regex",
    "country.name.en.regex",
    "country.name.es.regex",
    "country.name.fr.regex",
    "country.name.it.regex",
}
_NAME_ALIASES = {
    "country.name.de",
    "country.name.en",
    "country.name.es",
    "country.name.fr",
    "country.name.it",
}
_DEFAULT_EXACT_INDEXES: dict[tuple[str, bool], dict[Any, list[int]]] = {}
_DEFAULT_REGEX_PATTERNS: dict[str, list[tuple[re.Pattern, int]]] = {}


def _import_optional(name: str):
    """Import an optional dataframe library only when it is needed."""
    try:
        return importlib.import_module(name)
    except ImportError:
        return None


def _is_module_type(value: Any, module: str, type_name: str) -> bool:
    value_type = type(value)
    return value_type.__name__ == type_name and (
        value_type.__module__ == module
        or value_type.__module__.startswith(f"{module}.")
    )


_VALID_DEFAULT_ORIGINS = {
    "cctld",
    "country.name",
    "country.name.de",
    "country.name.fr",
    "country.name.it",
    "country.name.es",
    "cowc",
    "cown",
    "dhs",
    "ecb",
    "eurostat",
    "fao",
    "fips",
    "gaul",
    "genc2c",
    "genc3c",
    "genc3n",
    "gwc",
    "gwn",
    "imf",
    "ioc",
    "iso2c",
    "iso3c",
    "iso3n",
    "p5c",
    "p5n",
    "p4c",
    "p4n",
    "un",
    "un_m49",
    "unicode.symbol",
    "unhcr",
    "unpd",
    "vdem",
    "wb",
    "wb_api2c",
    "wb_api3c",
    "wvs",
    *_REGEX_ORIGINS,
}


def _read_csv(path: Path) -> dict[str, list[Any]]:
    opener = __import__("gzip").open if path.suffix == ".gz" else open
    with opener(path, "rt", encoding="utf-8", newline="") as stream:
        reader = csv.DictReader(stream)
        result = {name: [] for name in (reader.fieldnames or [])}
        for row in reader:
            for name, value in row.items():
                result[name].append(None if value == "" else value)
    for name, values in result.items():
        present = [value for value in values if value is not None]
        if present and all(
            re.fullmatch(r"-?(0|[1-9]\d*)", value) is not None for value in present
        ):
            result[name] = [None if value is None else int(value) for value in values]
    return result


def _prepare_codelist(
    custom_dict: Any = None,
    origin: str | None = None,
    destinations: Sequence[str] | None = None,
) -> dict[str, list[Any]]:
    """Load and validate a conversion dictionary."""
    source = "built-in codelist"
    if custom_dict is None:
        result = _read_csv(pkg_dir / "data" / "codelist.csv.gz")
    elif isinstance(custom_dict, (str, os.PathLike)):
        path = Path(custom_dict)
        source = f"file '{path}'"
        if not path.exists():
            raise FileNotFoundError(f"Could not find {source}.")
        if path.suffix == ".csv" or path.name.endswith(".csv.gz"):
            result = _read_csv(path)
        else:
            raise NotImplementedError(
                f"Custom dictionaries with '{path.suffix}' are not supported; "
                "use .csv or .csv.gz."
            )
    elif isinstance(custom_dict, Mapping):
        source = "provided mapping"
        result = dict(custom_dict)
    elif _is_module_type(custom_dict, "polars", "DataFrame"):
        source = "provided Polars DataFrame"
        result = custom_dict.to_dict(as_series=False)
    elif _is_module_type(custom_dict, "pandas", "DataFrame"):
        source = "provided Pandas DataFrame"
        result = custom_dict.to_dict(orient="list")
    else:
        raise NotImplementedError(
            "custom_dict must be one of: None, a mapping, a Pandas or Polars "
            "DataFrame, or a path to a .csv or .csv.gz file."
        )

    if not isinstance(result, Mapping):
        raise TypeError(f"{source} must contain a mapping of columns.")
    if not result:
        raise ValueError(f"{source} cannot be empty.")

    normalized: dict[str, list[Any]] = {}
    for name, values in result.items():
        if not isinstance(values, (list, tuple)):
            raise TypeError(
                f"Column '{name}' in {source} must be a list or tuple, "
                f"got {type(values).__name__}."
            )
        normalized[str(name)] = list(values)

    lengths = {name: len(values) for name, values in normalized.items()}
    if len(set(lengths.values())) != 1:
        raise ValueError(
            f"All columns in {source} must have the same length: {lengths}"
        )

    if origin and origin not in normalized:
        raise ValueError(
            f"{source} must contain the origin column '{origin}'. "
            f"Available columns: {', '.join(normalized)}"
        )
    missing_destinations = [
        name for name in (destinations or []) if name not in normalized
    ]
    if missing_destinations:
        raise ValueError(
            f"{source} must contain the destination column(s) "
            f"{', '.join(missing_destinations)}. "
            f"Available columns: {', '.join(normalized)}"
        )
    return normalized


def _normalize_input(sourcevar: Any) -> tuple[list[Any], str]:
    if _is_module_type(sourcevar, "polars", "Series"):
        return sourcevar.to_list(), "polars"
    if _is_module_type(sourcevar, "pandas", "Series"):
        return sourcevar.tolist(), "pandas"
    if isinstance(sourcevar, (str, int, float)) or sourcevar is None:
        return [sourcevar], "scalar"
    if isinstance(sourcevar, Sequence):
        return list(sourcevar), "tuple" if isinstance(sourcevar, tuple) else "list"
    try:
        return list(sourcevar), "list"
    except TypeError as error:
        raise TypeError("sourcevar must be a scalar or iterable of codes.") from error


def _restore_type(values: list[Any], original: Any, input_type: str) -> Any:
    if input_type == "scalar":
        return values[0]
    if input_type == "tuple":
        return tuple(values)
    if input_type == "polars":
        pl = sys.modules["polars"]
        return pl.Series(original.name, values)
    if input_type == "pandas":
        pd = sys.modules["pandas"]
        return pd.Series(values, index=original.index, name=original.name)
    return values


def _warn_unmatched(values: list[Any]) -> None:
    unmatched = list(dict.fromkeys(repr(value) for value in values))
    if unmatched:
        warnings.warn(
            f"Some values were not matched: {', '.join(unmatched)}",
            UserWarning,
            stacklevel=3,
        )


def _exact_index(
    origin: str,
    dictionary: dict[str, list[Any]],
    *,
    ignore_case: bool,
) -> dict[Any, list[int]]:
    lookup: dict[Any, list[int]] = {}
    for index, key in enumerate(dictionary[origin]):
        if _is_missing(key):
            continue
        normalized = key.casefold() if ignore_case and isinstance(key, str) else key
        lookup.setdefault(normalized, []).append(index)
    return lookup


def _exact_convert(
    source: list[Any],
    destination: str,
    dictionary: dict[str, list[Any]],
    lookup: dict[Any, list[int]],
    *,
    ignore_case: bool,
) -> tuple[list[Any], dict[int, list[Any]]]:
    output = []
    ambiguous = {}
    for index, value in enumerate(source):
        normalized = (
            value.casefold() if ignore_case and isinstance(value, str) else value
        )
        matches = [
            dictionary[destination][row]
            for row in lookup.get(normalized, [])
            if not _is_missing(dictionary[destination][row])
        ]
        if len(matches) == 1:
            output.append(_coerce_numeric(matches[0]))
        else:
            output.append(None)
            if len(matches) > 1:
                ambiguous[index] = matches
    return output, ambiguous


def _regex_match_rows(
    source: list[Any],
    origin: str,
    dictionary: dict[str, list[Any]],
    patterns: list[tuple[re.Pattern, int]] | None = None,
) -> list[list[int]]:
    if patterns is None:
        patterns = [
            (re.compile(str(pattern), re.IGNORECASE), row)
            for row, pattern in enumerate(dictionary[origin])
            if not _is_missing(pattern)
        ]
    cache: dict[str, list[int]] = {}
    matches_by_source = []
    for value in source:
        if _is_missing(value):
            matches_by_source.append([])
            continue
        normalized = str(value).strip()
        if normalized not in cache:
            cache[normalized] = [
                row for pattern, row in patterns if pattern.search(normalized)
            ]
        matches_by_source.append(cache[normalized])
    return matches_by_source


def _regex_convert(
    matches_by_source: list[list[int]],
    destination: str,
    dictionary: dict[str, list[Any]],
) -> tuple[list[Any], dict[int, list[Any]]]:
    output = []
    ambiguous = {}
    for index, rows in enumerate(matches_by_source):
        matches = [
            dictionary[destination][row]
            for row in rows
            if not _is_missing(dictionary[destination][row])
        ]
        if len(matches) == 1:
            output.append(_coerce_numeric(matches[0]))
        else:
            output.append(None)
            if len(matches) > 1:
                ambiguous[index] = matches
    return output, ambiguous


def countrycode(
    sourcevar: Any,
    origin: str,
    destination: str | Sequence[str],
    custom_dict: Any = None,
    *,
    warn: bool = True,
    nomatch: Any = _DEFAULT_NOMATCH,
    custom_match: Mapping[Any, Any] | str | os.PathLike | None = None,
    origin_regex: bool | None = None,
    mode: str = "legacy",
    decisions: str | os.PathLike | None = None,
    date: Any = None,
) -> Any:
    """Convert country codes or names from one format to another.

    Converts long country names into coding schemes, translates between
    schemes, standardizes country names, and identifies continents or regions.
    The built-in conversion dictionary supports ISO, Correlates of War,
    Gleditsch-Ward, World Bank, Unicode flag, and many other fields.

    Multiple destinations are tried from left to right. Each destination fills
    values not covered by an earlier one. Country-name origins use regular
    expressions; other built-in origins use case-insensitive exact matching.

    Args:
        sourcevar: Country codes or names to convert. Accepts a scalar, list,
            tuple, Pandas Series, Polars Series, or another iterable.
        origin: Name of the source coding scheme, such as ``"iso3c"`` or
            ``"country.name"``.
        destination: Destination coding scheme, or a sequence of schemes to
            try in order, such as ``["cowc", "iso3c"]``.
        custom_dict: Optional replacement dictionary. Accepts a mapping of
            column names to equal-length sequences, a Pandas or Polars
            DataFrame, or a path to a ``.csv`` or ``.csv.gz`` file.
        warn: Emit warnings listing unmatched or ambiguous input values.
        nomatch: Replacement for unmatched values. By default they become
            ``None``. Pass ``None`` to preserve the original inputs, a scalar
            to use one replacement, or a sequence matching ``sourcevar``.
        mode: "legacy" allows reviewed reconciliations. "strict" disables them.
        date: Whole year or datetime.date, scalar or one per input. Datetimes
            use their calendar date. None and NaN mark missing dates. A year
            selects the unique longest-covered entity and then code.
        decisions: UTF-8 CSV path to record dictionary decisions before replacement.
        custom_match: Decision CSV path or mapping of inputs to destinations. These
            overrides supersede normal or ambiguous matches.
        origin_regex: Whether the origin column contains regular expressions.
            The default selects regex matching for built-in country-name
            origins and exact matching otherwise.

    Returns:
        Converted values. A scalar input returns a scalar; lists and tuples
        retain their container kind; Pandas and Polars Series retain their
        respective type and metadata where applicable.

    Raises:
        TypeError: If ``origin``, ``destination``, or ``sourcevar`` has an
            unsupported shape or type, or a custom dictionary column is not
            a list or tuple.
        ValueError: If a code field is invalid, a numeric origin receives
            non-numeric input, the custom dictionary is malformed, or
            ``nomatch`` has an incompatible length.
        FileNotFoundError: If a custom dictionary path does not exist.
        NotImplementedError: If a custom dictionary type or file format is
            unsupported.

    Examples:
        Convert ISO codes to Correlates of War numeric codes:

        >>> countrycode(["USA", "DZA"], "iso3c", "cown")
        [2, 615]

        Convert an English country name to ISO:

        >>> countrycode("Albania", "country.name", "iso3c")
        'ALB'

        Try a historical code first, then fall back to ISO:

        >>> countrycode("Serbia", "country.name", ["cowc", "iso3c"], warn=False)
        'SRB'

    Note:
        Use date for documented CoW, Polity IV/V, V-Dem and Gleditsch-Ward
        coverage. Schemes without dated assignments use static codes, which
        do not establish historical validity. Ties, gaps in dated coverage
        and missing dates give missing results. Annual records cannot
        resolve an exact day. The dated, strict and CSV options require
        the built-in matcher. Edit only
        the override column of a decisions CSV. Blank accepts the result
        and <NA> clears it before the next destination is tried.
    """
    if not isinstance(origin, str):
        raise TypeError("origin must be a string.")
    destinations = [destination] if isinstance(destination, str) else list(destination)
    if not destinations or not all(isinstance(value, str) for value in destinations):
        raise TypeError(
            "destination must be a string or non-empty sequence of strings."
        )

    using_default = custom_dict is None
    if using_default:
        if origin == "country.name":
            origin = "country.name.en.regex"
        elif origin in _NAME_ALIASES:
            origin = f"{origin}.regex"
        destinations = [
            "country.name.en" if value == "country.name" else value
            for value in destinations
        ]
        if origin not in _VALID_DEFAULT_ORIGINS:
            raise ValueError(
                "origin must be one of: " + ", ".join(sorted(_VALID_DEFAULT_ORIGINS))
            )

    dictionary = (
        _BUILTIN_CODELIST
        if using_default
        else _prepare_codelist(custom_dict, origin, destinations)
    )
    if origin_regex is None:
        use_regex = using_default and origin in _REGEX_ORIGINS
    else:
        use_regex = origin_regex

    if not isinstance(mode, str) or mode not in ("strict", "legacy"):
        raise ValueError("mode must be 'legacy' or 'strict'")
    directed = using_default and use_regex == (origin in _REGEX_ORIGINS)
    csv_path = custom_match if isinstance(custom_match, (str, os.PathLike)) else None
    for path in (csv_path, decisions):
        if path is not None and (
            not isinstance(path, (str, os.PathLike)) or not os.fspath(path)
        ):
            raise ValueError("Expected a nonempty file path")
    if csv_path is not None:
        custom_match = None
    if (
        decisions is not None
        and csv_path is not None
        and Path(csv_path).resolve() == Path(decisions).resolve()
    ):
        raise ValueError("Cannot overwrite the input decisions file")
    if not directed and (
        mode == "strict"
        or date is not None
        or csv_path is not None
        or decisions is not None
    ):
        raise ValueError("Directed options require the default built-in matcher")
    if not use_regex and not directed:
        seen = set()
        duplicates = set()
        for value in dictionary[origin]:
            if _is_missing(value):
                continue
            normalized = (
                value.casefold()
                if using_default
                and isinstance(value, str)
                and "country" not in origin
                and origin != "unicode.symbol"
                else value
            )
            if normalized in seen:
                duplicates.add(value)
            seen.add(normalized)
        if duplicates:
            raise ValueError(
                "Countrycode cannot accept dictionaries with duplicated origin "
                f"codes: {sorted(map(str, duplicates))}"
            )

    source, input_type = _normalize_input(sourcevar)
    if not use_regex:
        dictionary_origin = [
            value for value in dictionary[origin] if not _is_missing(value)
        ]
        if (
            dictionary_origin
            and all(
                isinstance(value, (int, float)) and not isinstance(value, bool)
                for value in dictionary_origin
            )
            and any(isinstance(value, str) for value in source)
        ):
            raise ValueError(
                f"To convert a '{origin}' code, sourcevar must be numeric."
            )

    result = [None] * len(source)
    all_ambiguous: dict[int, list[Any]] = {}
    exact_lookup = None
    if use_regex and not directed:
        if using_default:
            patterns = _DEFAULT_REGEX_PATTERNS.get(origin)
            if patterns is None:
                patterns = [
                    (re.compile(str(pattern), re.IGNORECASE), row)
                    for row, pattern in enumerate(dictionary[origin])
                    if not _is_missing(pattern)
                ]
                _DEFAULT_REGEX_PATTERNS[origin] = patterns
        else:
            patterns = None
        regex_matches = _regex_match_rows(source, origin, dictionary, patterns)
    elif not use_regex:
        ignore_case = (
            using_default and "country" not in origin and origin != "unicode.symbol"
        )
        cache_key = (origin, ignore_case)
        exact_lookup = _DEFAULT_EXACT_INDEXES.get(cache_key) if using_default else None
        if exact_lookup is None:
            exact_lookup = _exact_index(origin, dictionary, ignore_case=ignore_case)
            if using_default:
                _DEFAULT_EXACT_INDEXES[cache_key] = exact_lookup
    if directed:
        index = _index()
        result, all_ambiguous, records = index.convert(
            source,
            origin,
            destinations,
            exact_lookup,
            use_regex,
            mode,
            date,
            csv_path,
            decisions,
            _VALID_DEFAULT_ORIGINS,
        )
    else:
        for dest in destinations:
            if use_regex:
                converted, ambiguous = _regex_convert(regex_matches, dest, dictionary)
            else:
                converted, ambiguous = _exact_convert(
                    source, dest, dictionary, exact_lookup, ignore_case=ignore_case
                )
            all_ambiguous.update(ambiguous)
            result = [
                new if _is_missing(old) and not _is_missing(new) else old
                for old, new in zip(result, converted)
            ]

    if custom_match:
        result = [
            custom_match.get(value, converted)
            for value, converted in zip(source, result)
        ]
        all_ambiguous = {
            index: matches
            for index, matches in all_ambiguous.items()
            if source[index] not in custom_match
        }

    if all_ambiguous and warn:
        values = [source[index] for index in all_ambiguous]
        warnings.warn(
            "Some values matched more than once and were set to None: "
            + ", ".join(map(repr, values)),
            UserWarning,
            stacklevel=2,
        )

    unmatched_indexes = [
        index for index, value in enumerate(result) if _is_missing(value)
    ]
    if unmatched_indexes:
        if nomatch is None:
            replacements = source
        elif nomatch is _DEFAULT_NOMATCH:
            replacements = [None] * len(source)
        elif isinstance(nomatch, Sequence) and not isinstance(nomatch, str):
            replacements = list(nomatch)
            if len(replacements) != len(source):
                raise ValueError(
                    "nomatch must be a scalar or have the same length as sourcevar."
                )
        else:
            replacements = [nomatch] * len(source)
        for index in unmatched_indexes:
            result[index] = replacements[index]
        if warn:
            _warn_unmatched(
                [
                    source[index]
                    for index in unmatched_indexes
                    if index not in all_ambiguous
                ]
            )

    restored = _restore_type(result, sourcevar, input_type)
    if decisions is not None:
        write_decisions(decisions, records)
    return restored


# Backwards-compatible helpers. These deliberately use exact/regex semantics
# without warnings or fallback handling.
def replace_exact(sourcevar, origin, destination, codelist):
    lookup = _exact_index(origin, codelist, ignore_case=False)
    return _exact_convert(
        list(sourcevar), destination, codelist, lookup, ignore_case=False
    )[0]


def replace_regex(sourcevar, origin, destination, codelist):
    matches = _regex_match_rows(list(sourcevar), origin, codelist)
    return _regex_convert(matches, destination, codelist)[0]


_BUILTIN_CODELIST = _prepare_codelist()
codelist = {name: list(values) for name, values in _BUILTIN_CODELIST.items()}


@cache
def _index():
    return Index(_BUILTIN_CODELIST)
