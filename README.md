# countrycode for R and Python

<img src="https://user-images.githubusercontent.com/987058/167296405-e7798ac8-03e7-444e-acaf-d99fc42d1c9e.png" align="right" alt="" width="125" />

<!-- badges: start -->

[![DOI](http://joss.theoj.org/papers/10.21105/joss.00848/status.svg)](https://doi.org/10.21105/joss.00848)
<a href = "https://vincentarelbundock.github.io/countrycode" target = "_blank"><img src="https://img.shields.io/static/v1?label=Website&message=Visit&color=blue"></a>
[![R](https://img.shields.io/badge/R-CRAN-276DC3)](https://cran.r-project.org/package=countrycode)
[![Python](https://img.shields.io/badge/Python-PyPI-3776AB)](https://pypi.org/project/countrycode/)
<a href = "https://vincentarelbundock.github.io/countrycode" target = "_blank"><img src="http://cranlogs.r-pkg.org/badges/grand-total/countrycode"></a>
<!-- badges: end -->

`countrycode` is available for both R and Python. The two packages share
the same country-code dictionary and convert country names and codes
across more than 40 coding schemes and over 600 country-name variants.

If you use `countrycode` in your research, we would be very grateful if
you could cite our paper:

> Arel-Bundock, Vincent, Nils Enevoldsen, and CJ Yetman, (2018).
> countrycode: An R package to convert country names and country codes.
> Journal of Open Source Software, 3(28), 848,
> <https://doi.org/10.21105/joss.00848>

## Why `countrycode`?

### The Problem

Different data sources use different coding schemes to represent
countries (e.g. CoW or ISO). This poses two main problems: (1) some of
these coding schemes are less than intuitive, and (2) merging these data
requires converting from one coding scheme to another, or from long
country names to a coding scheme.

### The Solution

The R and Python packages provide a `countrycode()` function backed by a
shared dictionary. It converts between more than 40 country coding
schemes and over 600 country-name variants in different languages and
formats. Regular-expression matching supports conversion from long
country names such as “Sri Lanka,” and destination fields include
regional groupings.

## Installation

### R

Install the released package from CRAN:

``` r
install.packages("countrycode")
```

Install the development version from this monorepo:

``` r
remotes::install_github("vincentarelbundock/countrycode/r")
```

### Python

Install the released package from PyPI:

``` sh
pip install countrycode
```

Install the development version from this monorepo:

``` sh
pip install "countrycode @ git+https://github.com/vincentarelbundock/countrycode.git#subdirectory=python"
```

## Usage

### R

``` r
library(countrycode)

countrycode(
  c("Canada", "Algeria"),
  origin = "country.name",
  destination = "iso3c"
)
#> [1] "CAN" "DZA"
```

### Python

``` python
from countrycode import countrycode

countrycode(
    ["Canada", "Algeria"],
    origin="country.name",
    destination="iso3c",
)
# ['CAN', 'DZA']
```

Python also provides the higher-level helpers available in R:

``` python
from countrycode import countryname, guess_field

# Detect country names without first specifying their language.
countryname(["Sverige", "ジンバブエ"], destination="iso3c")
# ['SWE', 'ZWE']

# Identify a column's likely coding scheme.
guess_field(["DZA", "CAN", "DEU"])
```

The Python `countrycode()` function supports unmatched-value replacement,
warnings, custom overrides, explicit regular-expression matching, and fallback
destinations:

``` python
countrycode(
    ["Serbia", "Atlantis"],
    origin="country.name",
    destination=["cowc", "iso3c"],
    nomatch="Unknown",
)
# ['SRB', 'Unknown']
```

### When two countries share a code

CoW uses `RUS` for both the Soviet Union and Russia. Without a date
`countrycode()` returns Russia. With a year, it can distinguish them.

```r
countrycode(c("RUS", "RUS"), "cowc", "p4c", date = c(1980, 2000))
# [1] "USR" "RUS"

countrycode("USSR", "country.name", c("iso3c", "p4c"), mode = "strict")
# [1] "USR"
```

```python
from countrycode import countrycode

countrycode(["RUS", "RUS"], "cowc", "p4c", date=[1980, 2000])
# ['USR', 'RUS']

countrycode("USSR", "country.name", ["iso3c", "p4c"], mode="strict")
# 'USR'
```

By default, legacy mode maps the Soviet Union to modern ISO `RUS`. That
conversion loses information. Converting back gives Russia. Strict mode
skips this reconciliation and tries Polity IV for the original Soviet input.
Both modes allow codes the source deliberately shares.

Supply one year or calendar day for all inputs, or one per input with
the same precision. Use R `Date` or Python `datetime.date` for days.
A year selects the entity covering the most distinct days, then the code
covering the most days within that entity's coverage. Ties and unresolved
boundaries give missing results. Annual records can answer year queries
only. For example, Gleditsch–Ward records `GDR` through 1990-10-02, while
CoW supplies annual observations. Dated lookups use documented coverage
in CoW, Polity IV/V, V-Dem and Gleditsch–Ward. A missing date or a gap in a dated
scheme gives a missing result.

If the origin or destination has no dated assignments, the conversion
uses its static codes. For example, converting CoW `RUS` to ISO3 in 2000
returns `RUS` in both modes. In 1980 the same input identifies the Soviet
Union. Legacy mode returns `RUS`, while strict mode returns a missing value.
A static ISO code does not establish that ISO used it on the requested date.

Pass `decisions="matches.csv"` to inspect the dictionary result for each
distinct input, date and destination before fallback and replacement.
The file records the entity, method, whether a reverse lookup loses
identity, and a reason when available. Edit only `override`. Leave it empty
to accept the result, enter a replacement code, or enter `<NA>` to clear
that destination and allow fallback. Reuse the file in R or Python with
`custom_match="matches.csv"` and the same schemes and date precision.
Keep identifiers as text when editing. Use a different path for a new export.
Negative and fractional source numbers can be corrected in the file.
Numeric replacement codes must be nonnegative integers. In Python, use
strings for character origins when reading or writing decisions. A CSV
cannot distinguish a code like `"100"` from the integer `100` in that column.
These options require the default built-in matcher.

## Dictionary updates

Country names, translations, codes, and classifications follow their upstream
sources and may change between releases. Some translations are available for
only a subset of countries. `countryname()` looks up current aliases first,
then tries English regular expressions. Historical spellings can go unmatched
or resolve to a different country. For reproducible conversions, pin the
package version and prefer standard codes when available.

## Supported codes

The R package documents the fields at `?codelist`. In Python, inspect
them with `codelist.keys()`:

``` python
from countrycode import codelist

codelist.keys()
```

Country-year codes and the multilingual name dictionary are loaded on demand:

``` python
from countrycode import load_codelist_panel, load_countryname_dict

panel = load_codelist_panel()
names = load_countryname_dict()
```

Maintained custom dictionaries can be downloaded with `get_dictionary()`:

``` python
from countrycode import get_dictionary

states = get_dictionary("us_states")
countrycode("MO", "state.abb", "state.name", custom_dict=states)
# 'Missouri'
```

Supported fields include:

- 600+ variants of country names in different languages and formats.
- Telephone
- AR5
- Continent and region identifiers.
- Correlates of War (numeric and character)
- European Central Bank
- [EUROCONTROL](https://www.eurocontrol.int) - The European Organisation
  for the Safety of Air Navigation
- Eurostat
- Federal Information Processing Standard (FIPS)
- Food and Agriculture Organization of the United Nations
- Global Administrative Unit Layers (GAUL)
- Geopolitical Entities, Names and Codes (GENC)
- Gleditsch & Ward (numeric and character)
- International Civil Aviation Organization
- International Monetary Fund
- International Olympic Committee
- ISO (2/3-character and numeric)
- Polity IV
- United Nations
- United Nations Procurement Division
- Varieties of Democracy
- World Bank
- World Values Survey
- Unicode symbols (flags)
