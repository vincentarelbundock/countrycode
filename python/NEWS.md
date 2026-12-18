# Changelog

## Development

* With `date`, origin and destination schemes without historical records
  now use their static codes. Gaps in dated schemes still return missing
  values. For example, CoW `RUS` in 2000 now returns ISO3 `RUS` in both
  modes. In 1980 only legacy mode maps the Soviet Union to ISO3 `RUS`.

* **Backward compatibility for undated conversions.** `countrycode()`
  defaults to `mode = "legacy"`. The new mapping logic leaves all ten
  public dictionary files unchanged compared with `main` at `5c70db1`.
  We checked every populated code in all 32 exact-match origin columns,
  plus missing inputs, against all 764 destinations. Values, result types,
  and warning messages matched in all 5,389,256 comparisons per language.
* We also compared 10,011 calls per language (244,107 inputs, seed 394)
  covering multilingual names, malformed inputs, overrides, and destination
  fallback. Only inputs involving the Soviet Union returned different
  values. We observed no changes in error behavior.
* When you request multiple destinations, `countrycode()` now skips
  ambiguity warnings for inputs that a built-in destination resolves.
* Dated English names such as Russia, Germany, Vietnam and Yemen now
  follow historical source labels. V-Dem conversions also link Prussia,
  pre-partition Korea and Gran Colombia during shared coverage.
* `date` accepts whole-number floats, NumPy integers and datetime values.
  Missing years and timestamps in pandas columns return missing results.
* `countrycode()` now distinguishes the Soviet Union from Russia. Soviet
  names and Polity IV/V codes `USR` and `364` identify the Soviet Union.
  Undated CoW `RUS` still identifies Russia. Supply `date` to disambiguate
  historical assignments using available years or days.
* Dated conversions link CoW Hesse Electoral to Gleditsch–Ward
  Hesse-Kassel and Hesse Grand Ducal to Hesse-Darmstadt during shared
  coverage. CoW and Gleditsch–Ward also agree on Württemberg.
  Each source retains its own cutoff.
* Dated Gleditsch–Ward conversions distinguish the Soviet Union, West
  Germany and North Vietnam from their successors. Decision files check
  English names by converting them back at the same date. Unmatched signed
  and fractional numbers can be corrected in a decision file.
* Preserve CoW and Polity transition-year observations for dated lookups,
  including West Germany in 1990 and the Soviet Union in 1922. Link
  Prussia, unified Yemen, West Germany and North Vietnam across sources
  during shared coverage.
* Use `mode = "strict"` to skip reconciliations such as USSR to modern ISO
  `RUS`. Shared CoW codes still work. Use `decisions` to inspect matches
  and pass an edited CSV to `custom_match` to override individual results.

* Update Correlates of War through 2024 and Gleditsch–Ward through 2020.
  CoW numeric code 345 now identifies Serbia in the cross-section. The panel
  retains Yugoslavia (YUG) through 2005 and Serbia (SRB) from 2006.
* Update Unicode CLDR to 49. Add 139 destinations and remove three absent
  from this release (`cldr.name.cu`, `cldr.short.vai`, `cldr.variant.yi`).
  The 691 CLDR destinations cover ordinary, short, and variant names.
  Missing translations remain empty in partially translated locales.
* Rebuild `countryname()` aliases from the current dictionaries. Historical
  spellings may go unmatched or resolve differently through English regexes.
* Preferred English names now include Türkiye, French Southern and Antarctic Lands,
  Heard Island & McDonald Islands, and St. Helena, Ascension & Tristan da Cunha.
* Refresh World Bank regions, add Kosovo's telephone code 383, remove the
  retired .an domain, and add IMF codes for Andorra, Liechtenstein, Puerto
  Rico and Tuvalu.
* Recognize Naoero as Nauru in English and Spanish (#388, #390).
  Require whole words when matching India, France, and Holland in English
  to avoid false matches such as Indiana.
* Build both packages' dictionaries offline with base R. The build checks
  every Python export against its R table and reports changes to country
  codes, classifications, translations, and name recognition.

* Require Python 3.11 or later.
* Raise `TypeError` for invalid custom dictionary column types.
* Updated the built-in country-code dictionary and synchronized its compressed
  CSV representation with the R package.
* Bring `countrycode()` behavior in line with the R package: warnings,
  `nomatch`, `custom_match`, `origin_regex`, fallback destinations,
  ambiguity detection, case-insensitive built-in codes, and Spanish names.
* Add `countryname()`, `guess_field()`, and `get_dictionary()`.
* Add on-demand loaders for `codelist_panel`, `countryname_dict`, and
  `cldr_examples`.
* Preserve Pandas Series metadata and support Pandas custom dictionaries.
* Remove the unused Jupyter development dependency.
* Replace the Python-specific pickle dictionary with a compressed, portable
  CSV representation for all packaged datasets.
* Run canonical name variations and typed conversion cases from shared YAML
  fixtures in both the pytest and testthat suites.

## 0.6.0

* Adds support for custom country code dictionaries in countrycode(). Users can now supply either a dictionary object or a path to a .pickle file via the new `custom_dict` argument to override the built-in conversion table when performing code and name translations. Thanks to @MelchiorReihlen for contribution #17.

## 0.5.0

* Missing values in `codelist` are `None` rather than empty string "".
* poetry -> uv

## 0.4.0

* Drop `polars` and `pandas` dependencies.

## 0.3.0

10 years later! (June 2023)

A new version of `countrycode` for Python using the latest conversion dictionary supplied by the `countrycode` package for R.

* Over 40 different codes supported.
* Conversion to 600 different types of country names in 60+ different languages.
* Regular expressions to convert English, Italian, German, and French country names.
* More comprehensive test suite.

This is still alpha software. Please report bugs and feature requests on Github: https://github.com/vincentarelbundock/countrycode/issues

## 0.2.0

June 2013
