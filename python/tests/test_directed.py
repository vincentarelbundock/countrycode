import csv
from datetime import date, datetime

import pytest
from fixture_data import read_fixture

from countrycode import countrycode, countryname
from countrycode._directed import Interval, window, winner

cases = read_fixture("directed-mappings.yaml")


@pytest.mark.parametrize("source,origin,destination,legacy,strict", cases["static"])
def test_static(source, origin, destination, legacy, strict):
    for mode, expected in [("legacy", legacy), ("strict", strict)]:
        assert (
            countrycode(source, origin, destination, mode=mode, warn=False) == expected
        )


@pytest.mark.parametrize("year,source,origin,destination,expected", cases["annual"])
def test_annual(year, source, origin, destination, expected):
    for mode in ("legacy", "strict"):
        assert (
            countrycode(source, origin, destination, mode=mode, date=year, warn=False)
            == expected
        )


def test_identity():
    assert countryname("USSR", "p4c") == "USR"
    with pytest.raises(ValueError):
        countrycode("CAN", "ccid", "iso3c")
    with pytest.raises(KeyError):
        countrycode("CAN", "iso3c", "ccid")
    with pytest.raises(ValueError):
        countrycode("CAN", "iso3c", "p4c", mode="bad")
    with pytest.raises(ValueError):
        countrycode("CAN", "iso3c", "p4c", origin_regex=True, date=1980)
    with pytest.raises(ValueError):
        countrycode(
            "CAN",
            "iso3c",
            "p4c",
            custom_dict={"iso3c": ["CAN"], "p4c": ["CAN"]},
            mode="strict",
        )


@pytest.mark.parametrize(
    "invalid",
    [True, 1980.5, float("inf"), 0, 10000, "1980", [1980, 1981]],
)
def test_validation(invalid):
    with pytest.raises((ValueError, TypeError)):
        countrycode("RUS", "cowc", "p4c", date=invalid)


def test_precision_and_order():
    assert countrycode(
        ("RUS",) * 4, "cowc", "p4c", date=[1980, 2000, 1980, None], warn=False
    ) == ("USR", "RUS", "USR", None)
    assert countrycode(
        ["GDR", "GDR"],
        "gwc",
        "gwn",
        date=[date(1990, 10, 2), date(1990, 10, 3)],
        warn=False,
    ) == [265, None]
    assert countrycode("RUS", "cowc", "p4c", date=date(1980, 1, 1), warn=False) is None
    with pytest.raises(ValueError):
        countrycode(["RUS"] * 2, "cowc", "p4c", date=[1990, date(1990, 10, 2)])


def test_distinct_days():
    w = window(1980)

    def span(code, start, end):
        return Interval(
            code,
            "period",
            w.start + start - 1,
            w.start + start - 1,
            w.start + end - 1,
            w.start + end - 1,
        )

    def best(*spans):
        return winner(spans, w, (w.days, w.days))

    assert best(span("A", 1, 182), span("B", 183, 366))[0] == "B"
    assert best(span("A", 1, 183), span("B", 184, 366)) == (None, None)
    assert (
        best(
            span("A", 1, 70),
            span("B", 71, 190),
            span("B", 71, 190),
            span("C", 191, 290),
            span("A", 291, 360),
        )[0]
        == "A"
    )
    partial = Interval("A", "period", 0, 0, w.start + 60, w.start + 90)
    assert winner([partial], w, (1 << 74, 1 << 74)) == (None, None)
    assert winner([partial], w, (1 << 32, 1 << 32))[0] == "A"
    assert winner([partial], w, (1 << 91, 1 << 91)) == (None, (0, 0))


@pytest.mark.parametrize("destinations", [["iso3c", "p4c"], ["p4c", "iso3c"]])
def test_only_unresolved_ambiguities_warn(destinations):
    # Bermuda has an ISO code but no Polity IV code.
    with pytest.warns(UserWarning, match="matched more than once") as caught:
        result = countrycode(
            ["Togo (Bermuda)", "Canada Germany"], "country.name", destinations
        )
    assert result == ["TOG", None]
    assert len(caught) == 1
    assert "Canada Germany" in str(caught[0].message)
    assert "Togo (Bermuda)" not in str(caught[0].message)


def test_override_before_fallback(tmp_path):
    path = tmp_path / "decisions.csv"
    x = ["USSR", "Russia", "USSR", 'Unknown, "X"', "", None]
    dest = ["iso3c", "p4c"]
    expected = countrycode(x, "country.name", dest, warn=False, decisions=path)
    with path.open(encoding="utf8") as stream:
        rows = list(csv.DictReader(stream))
    assert len(rows) == 10
    assert "ccid" not in rows[0]
    assert rows[0]["method"] == "reconcile"
    assert rows[0]["lossy"] == "TRUE"
    assert (
        countrycode(x, "country.name", dest, warn=False, custom_match=path) == expected
    )
    rows[0]["override"] = "<NA>"
    rows[1]["output"] = "BAD"
    with path.open("w", encoding="utf8", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    assert countrycode(x, "country.name", dest, warn=False, custom_match=path)[:2] == [
        "USR",
        "RUS",
    ]
    with pytest.raises(ValueError):
        countrycode(x, "country.name", dest, custom_match=path, decisions=path)


def test_csv_date_keys(tmp_path):
    path = tmp_path / "decisions.csv"
    x = ["RUS", "RUS"]
    countrycode(x, "cowc", "p4c", date=[1980, 2000], decisions=path)
    lines = path.read_text().splitlines()
    lines[1] += "<NA>"
    path.write_text("\n".join(lines))
    with pytest.warns(UserWarning, match="not matched"):
        assert countrycode(x, "cowc", "p4c", date=[2000, 1980], custom_match=path) == [
            "RUS",
            None,
        ]
    with pytest.raises(ValueError, match="precision"):
        countrycode("RUS", "cowc", "p4c", date=date(1980, 1, 1), custom_match=path)
    path.write_text("\n".join([*lines, lines[1]]))
    with pytest.raises(ValueError, match="Duplicate"):
        countrycode("RUS", "cowc", "p4c", date=1980, custom_match=path)


def test_scoped_decisions():
    from countrycode import codelist
    from countrycode._directed import Index

    index = Index(codelist)
    w = window(1980)
    for row, code, first, last in [
        (1, "A", w.start, w.start + 181),
        (2, "B", w.start + 182, w.end),
    ]:
        index.encoders["iso3c", row] = [
            Interval(code, "timeless", None, None, None, None)
        ]
        index.policies["iso3c", 0].append(
            (Interval(row, "period", first, first, last, last), "share", "test")
        )

    def convert(count):
        days = (1 << count) - 1
        return index.timed(0, "iso3c", "strict", w, (days, days))

    assert convert(366).value == "B"
    assert convert(366).method == "share"
    assert convert(182).value == "A"
    assert convert(364).method == "ambiguous"


def test_lossy_at_same_precision(tmp_path):
    path = tmp_path / "decisions.csv"
    for year, lossy in [(None, "TRUE"), (1980, "FALSE")]:
        countrycode("USR", "p4c", "cowc", date=year, decisions=path)
        with path.open(encoding="utf8") as stream:
            record = next(csv.DictReader(stream))
        assert record["entity"] == "Soviet Union"
        assert record["lossy"] == lossy
    countrycode(["NA", "CA", None], "iso2c", "iso3c", warn=False, decisions=path)
    assert countrycode("NA", "iso2c", "iso3c", custom_match=path) == "NAM"


def test_historical_names_and_reverse_diagnostics(tmp_path):
    report = tmp_path / "names.csv"
    source = ["GCL", "GFR", "DRV", "RUS", "GFR", "DRV"]
    years = [1825, 1960, 1960, 1980, 2000, 2000]
    for mode in ("strict", "legacy"):
        names = countrycode(
            source, "gwc", "country.name", mode=mode, date=years, decisions=report
        )
        assert names == [
            "Gran Colombia",
            "West Germany",
            "North Vietnam",
            "Soviet Union",
            "Germany",
            "Vietnam",
        ]
        with report.open(encoding="utf8") as stream:
            assert [row["lossy"] for row in csv.DictReader(stream)] == ["FALSE"] * len(
                source
            )
        assert (
            countrycode(names, "country.name", "gwc", mode=mode, date=years) == source
        )
    assert countrycode(
        ["GFR", "GFR"],
        "gwc",
        "country.name",
        date=[date(1990, 10, 2), date(1990, 10, 3)],
    ) == ["West Germany", "Germany"]
    assert (
        countrycode("RUS", "gwc", "country.name", date=date(1991, 6, 1), warn=False)
        is None
    )
    assert countrycode("WRT", "gwc", "cowc", date=date(1871, 1, 18), warn=False) is None


def test_numeric_source_edits(tmp_path):
    path = tmp_path / "numeric.csv"
    x = [-1, 2.5, 2.5, 365]
    expected = countrycode(x, "cown", "iso3c", decisions=path, warn=False)
    assert countrycode(x, "cown", "iso3c", custom_match=path, warn=False) == expected
    data = path.read_text().splitlines()
    data[1] += "CAN"
    data[2] += "USA"
    path.write_text("\n".join(data))
    assert countrycode(x, "cown", "iso3c", custom_match=path) == [
        "CAN",
        "USA",
        "USA",
        "RUS",
    ]
    with pytest.raises(ValueError, match="text inputs"):
        countrycode(["100", 100], "genc3n", "iso3c", decisions=path)
    assert path.read_text() == "\n".join(data)
    countrycode("100", "genc3n", "iso3c", decisions=path)
    with pytest.raises(ValueError, match="text inputs"):
        countrycode(100, "genc3n", "iso3c", custom_match=path)


def test_sharing_keeps_direct_evidence_in_target_gaps():
    from countrycode import codelist
    from countrycode._directed import Index

    index = Index(codelist)
    w = window(1980)
    index.encoders["ioc", 0] = [Interval("TST", "annual", 1980, None, None, 1980)]
    index.encoders["ioc", 1] = [Interval("TST", "annual", 1981, None, None, 1982)]
    index.policies["ioc", 0] = [
        (Interval(1, "timeless", None, None, None, None), "share", "test")
    ]
    for mode in ("strict", "legacy"):
        r = index.timed(0, "ioc", mode, w, (w.days, w.days))
        assert (r.value, r.method) == ("TST", "direct")


def test_yemen_boundary():
    assert countrycode(
        ["YEM"] * 2, "gwc", "country.name", date=[date(1990, 5, 21), date(1990, 5, 22)]
    ) == ["Yemen Arab Republic", "Yemen"]


def test_typed_reverse_and_embedded_carriage_return(tmp_path):
    path = tmp_path / "report.csv"
    assert countrycode("AFG", "iso3c", "genc3n", decisions=path) == 4
    with path.open(encoding="utf-8", newline="") as stream:
        row = next(csv.DictReader(stream))
    assert (row["output"], row["lossy"]) == ("004", "TRUE")
    x = ["a\rb", "a\nb", "a\r\nb", "CAN"]
    result = countrycode(x, "iso3c", "iso2c", decisions=path, warn=False)
    with path.open(encoding="utf-8", newline="") as stream:
        assert [r["input"] for r in csv.DictReader(stream)] == x
    assert countrycode(x, "iso3c", "iso2c", custom_match=path, warn=False) == result


def test_static_decoder_swap():
    from countrycode import codelist
    from countrycode._directed import Index

    idx = Index(codelist)
    idx.changes["ioc"] = [
        ("decode", "b", 0),
        ("decode", "a", 1),
        ("remove", "a", 0),
        ("remove", "b", 1),
    ]
    assert idx.exact("ioc", {"a": [0], "b": [1]}) == {"a": [1], "b": [0]}


def test_numeric_years_and_datetimes():
    assert countrycode("RUS", "cowc", "p4c", date=1980.0) == "USR"
    assert countrycode(
        ["RUS"] * 3, "cowc", "p4c", date=[1980, float("nan"), 2000.0], warn=False
    ) == ["USR", None, "RUS"]
    assert countrycode("GDR", "gwc", "gwn", date=datetime(1990, 10, 2, 15)) == 265


def test_dataframe_dates():
    pd = pytest.importorskip("pandas")
    np = pytest.importorskip("numpy")
    assert countrycode("RUS", "cowc", "p4c", date=np.int64(1980)) == "USR"
    assert countrycode(
        ["RUS"] * 2, "cowc", "p4c", date=pd.Series([1980, None]), warn=False
    ) == ["USR", None]
    assert countrycode(
        ["RUS"] * 2,
        "cowc",
        "p4c",
        date=pd.Series([1980, pd.NA], dtype="Int64"),
        warn=False,
    ) == ["USR", None]
    assert countrycode(
        ["GDR"] * 2, "gwc", "gwn", date=pd.to_datetime(["1990-10-02", None]), warn=False
    ) == [265, None]


def test_static_fallback_with_dates(tmp_path):
    path = tmp_path / "matches.csv"
    codes = ["RUS"] * 3
    years = [1980, 2000, None]
    assert countrycode(
        codes, "cowc", "iso3c", date=years, decisions=path, warn=False
    ) == ["RUS", "RUS", None]
    with path.open() as stream:
        rows = list(csv.DictReader(stream))
    assert [r["lossy"] for r in rows[:2]] == ["TRUE", "FALSE"]
    assert countrycode(
        codes, "cowc", "iso3c", date=years, mode="strict", warn=False
    ) == [None, "RUS", None]
    assert (
        countrycode(
            "USR", "p4c", ["iso3c", "p5c"], date=1980, mode="strict", warn=False
        )
        == "USR"
    )
    assert countrycode(
        ["CA", "CA"], "iso2c", "iso3c", date=[date(2000, 1, 1), None], warn=False
    ) == ["CAN", None]
