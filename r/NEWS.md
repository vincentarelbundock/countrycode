# News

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
* Ambiguity warnings can list different candidate matches or show them
  in a different order.
* Dated English names such as Russia, Germany, Vietnam and Yemen now
  follow historical source labels. V-Dem conversions also link Prussia,
  pre-partition Korea and Gran Colombia during shared coverage.
* An unnamed character string in `custom_match` must now point to an
  existing decision CSV. Previously it was silently ignored. Use a named
  vector for direct replacements.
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

## 1.9.0

* Updated the built-in country-code dictionary and synchronized it with the Python package.
* Run canonical name variations and typed conversion cases from shared YAML
  fixtures in both the R and Python test suites.
* Update VDEM codes to v.16. Thanks to @victorhartman PR #383.
* Add `eu27`, a European Union membership code as of February 2020, excluding the United Kingdom. Thanks to @chcoste and @cjyetman for Issue #380.
* Update World Bank `region` entries: "Afghanistan Middle East, North Africa, Afghanistan & Pakistan". Thanks to @gronert-m for Issue #381 and @cjyetman for helpful research.

## 1.8.0

* New Spanish regular expressions and names: `country.name.es`, `cldr.name.es` and `country.name.es`. Thanks to @dieghernan for the contribution, and to @NilsEnevoldsen and @cjyetman for review.
* Misc regex improvements and testing. Thanks to @NilsEnevoldsen.

## 1.7.0

* Add `telephone` as a new code from ITU-T E.164 country codes for telecommunication.
* Add coverage for historical Gleditsch & Ward polities (including United Provinces of Central America, Transvaal, and Tibet) and regression tests. Thanks to @JoeNoonan for Issue #320.
* `custom_match` now suppresses ambiguity and duplicate-match warnings for overridden values. Thanks to @victorhartman and @NilsEnevoldsen for the report and analysis (Issue #364).
* Stricter Micronesia regular expressions. Thanks to @mattkerlogue, @stefgehrig, @cjyetman, @NilsEnevoldsen for discussion in Issue #354.
* `TÜRKİYE` (dotted capital İ) now matches Turkey. Thanks to @cjyetman and @NilsEnevoldsen for report #347.
* Update many dictionaries to the latest versions from publishing organizations. Thanks to @NilsEnevoldsen.
* Improve Ireland regular expressions and add tests. Issue #313.
* Improve Germany / East Germany regular expressions and add tests. Issue #313.
* Update ISO4217 currency codes. Thanks to @cjyetman.

## countrycode 1.6.1

* The `simplify` argument in `apply` was introduced in R 4.1.0. We used it, which broke usage of countrycode on older versions of R.
* `genc` code improvements.

## countrycode 1.6.0

* Important speed-up for detection of country names using regular expressions (Thanks to Etienne Bacher).
* `countryname` gets the `nomatch` argument.
* `countryname` returns NA when the code does not support a given country. (Issue #336)
* Improved regex for Italy
* `eurocontrol_statfor` updated: ESRA->ECAC to account for redistribution: https://www.eurocontrol.int/sites/default/files/2020-11/eurocontrol-forecast-2020-2024-region-definition.pdf Thanks to @sthonnard for contribution #352.
* Antarctica now has a "continent" value. Thanks to @geryan for report #353.

## countrycode 1.5.0

* `get_dictionary()` function to download custom dictionaries (cross-walks):
  - US States, Swiss Cantons, Global Burden of Disease, ExioBase, GTAP.
* New codes: Polity V "p5c", "p5n"
* New code "unhcr_region". Thanks to @galalH for code contribution #329
* Many regex improvements
* Several minor bug fixes

## countrycode 1.4.0

* Detect French country names using regular expressions: `origin = "country.name.fr"` (Thanks to Samuel Meichtry)
* Detect Italian country names using regular expressions: `origin = "country.name.it"` (Thanks to Samuel Meichtry)

## countrycode 1.3.1

* New code: unhcr

## countrycode 1.3.0

* destination argument accepts a vector of strings and tries one after the other
* countryname(warn=TRUE) by default
* better class checks
* countryname defaults to `country.name.en` for missing country names (nomatch=NULL)
* Vietnam: better regex and support for vdem
* Namibia fixes: eurostat, genc2c, wb_api2c, ecb
* Various regex improvements
* Congo French disambiguation

## countrycode 1.2.0

* New 'countryname' function converts country names from any language (thanks to @davidsjoberg)
* New `guess_field` function guesses which code a vector uses
* Bug in dict build inserted NA in region variable (Thanks to M. Pascariu)
* Added region23 with the old, more granular regions
* Added unicode.symbol, which converts to emoji flags
* Added ISO 4217 currency name, alpha, and numeric codes
* Added UN region codes and names
* Added IANA ccTLD codes
* Improved various regexes

## countrycode 1.1.3 

* Added Demographic and Health Surveys (thanks to @mcooper)

## countrycode 1.1.2 

* Updated World Bank regions with manual additions

## countrycode 1.1.1 

* Bug: Typo prevented users for using "p4n" as origin code
* Fixed bad icao.region codes (Thanks to @espinielli)
* Added country name "United Arab Republic" and its regex (Thanks to Gina Reynolds)
* Added SOM to wb code (Thanks to Fabian Besche)
* Added Vietnam to codelist_panel

## countrycode 1.1.0 

* Gleditsch and Ward codes (Thanks to Altaf Ali)
* V-Dem 8 country codes (panel and cross-section)
* Fixed Netherlands Antilles test (ANT code retired by ISO)
* codelist_panel now excludes years where a country didn't exist
* Scraping function for UN M49 codes. (Thanks to @cjyetman and @emilBeBri)
* `nomatch = NULL` now works as expected when sourcvar is a factor (#192 thanks to @jhuovari for reporting)

## countrycode 1.0.0 

* Huge thanks to @cjyetman for his incredible work on this major release!
* Country-Year (panel) conversion dictionary
* Dictionary built from original sources
* Liechtenstein should not be in eu28
* Russia eurocontrol region fix
* CLRD country names

## countrycode 0.19.1 

* Move to Semantic Versioning 2.0.0
  http://semver.org/#semantic-versioning-specification-semver
* Fixed North Korea regex and added tests
* Fixed Sudan iso3n code
* Removed lookbehind from Ireland regex for javascript compatibility (request by plotly)
* Added nomatch argument

## countrycode 0.19 

New features

* "custom_dict" argument allows user-supplied dictionary data.frames
* "custom_match" argument allows a user-supplied named vector of custom
  origin->destination matches that will supercede any matching values in the
  default result (issue #107) (Thanks to @cjyetman)
* German, French, Spanish, Russian, Chinese, and Arabic country names as destination codes
* German regular expression to convert from German names to codes. (Thanks to @sumtxt)
* Aviation codes (Thanks to Enrico Spinielli)
* ar5 and eu28 (Thanks to Niklas Roming)
* eurostat (Thanks to @cjyetman)
* 2 and 3 character codes for the World Bank API: wb_api2c and wb_api3c (Thanks to @cjyetman)
* alpha and numeric codes for Polity IV: p4_scode and p4_ccode (Thanks to @cjyetman)
* World Values Survey numeric code (Thanks to @cjyetman)

Regex fixes and improvements:

* Improved regex for Ireland and United States of America (Thanks to @cjyetman)
* D.R. Congo (found in WVS) matches Democratic Republic of the Congo (Thanks to @cjyetman)
* Southern Africa
* Federated States of Micronesia
* Republic of China == Taiwan (Thanks to Nils Enevoldsen)
* Martinique (Thanks to Martyn Plummer)
* Tahiti country name string converts to French Polynesia

Misc:

* Major speed-up in regex conversion by using factors (Thanks to @cjyetman)
* when more than one match is found for a given string, <NA> is returned rather
  than arbitrarily choosing the last match found (Thanks to @cjyetman)
* updated tests to new testthat convention (Thanks to @cjyetman)
* English country names are now official UN versions
* Better docs, examples, and README
* Taiwan FAO code is 214 (Thanks to Matthieu Stigler)

## countrycode 0.18 

* Nils Enevoldsen did wonderful work refactoring most of the regex in the dictionary.
* Nils also added a bunch of tests. Thanks!
* Added Tokelau

## countrycode 0.17 

* Added International Olympic Committee codes (Thanks to Devon Meunier)
* Bug: fips04 -> fips104 (Thanks to Florian Hollenbach)
* Complete FIPS104 codes (Thanks to Andy Halterman)
* Generic code name validity check (Thanks to Stefan Zeugner)
* Fixed IMF codes (Thanks to Stefan Zeugner)
* Regex fix to work better with Database of Political Insitutions (Thanks to Christopher Gandrud)
* Avoids confusion with Eq Guinea (Thanks to Christopher Gandrud)

## countrycode 0.16 

* Bug: NA cowc -> ABW (Thanks to Jon Mellon)

## countrycode 0.15 

* Regex fixes
    - Guinea
    - West Bank
    - Kitts / Christopher
    - Georgia / India
    - Mali
    - Sudan nigeria
    - Belgium
    - Korea Somalia
    - Oman

## countrycode 0.14 

* sint maarten typo

## countrycode 0.13 

* add sint maartin & curacao (thanks johnb30)

## countrycode 0.12 

* Missing wb codes filled-in using iso3c
* Added South Sudan
* Thanks to Rod Alence!

## countrycode 0.11 

* Vietnam cown
* Regexes:
    - Dominica / Dominican Republic
    - New Zealand / Aland

## countrycode 0.10 

* De-duplicate Sudan
* Niger vs. Nigeria regex

## countrycode 0.9 

* Fixed regexes: Mali, Korea, Oman, Dominica

## countrycode 0.8 

* Added World Bank (wb) country codes. Very similar, but slightly different from iso3c.

## countrycode 0.7

* Removed useless functions countrycode.nomatch and countryframe
* Fixed 2 Congo-related problems
* Added option for countrycode() to report codes for which no match was found
* Moved documentation to roxygen2
* Fixed Trinidad Tobago regex
* Added UN and FAO country codes
