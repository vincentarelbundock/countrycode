# Dictionary sources and refreshes

Run `make dictionary` from the repository root to build the R and Python
artifacts offline. Run individual `Rscript dictionary/get_*.R` scripts to
refresh source snapshots. The offline build regenerates the multilingual
lookup and CLDR examples from the same cross-section and verifies each Python
CSV against its R table.

## Reviewing a refresh

In a Git checkout, `make dictionary` compares the rebuilt tables with HEAD.
To compare with a saved checkout instead, run
`Rscript scripts/audit-dictionary.R path/to/reference`. The CSV reports under
`build/dictionary-audit/` are for review. Differences alone do not fail a build.

- `countries-rows` and `panel-rows` list additions, removals and renamed entries.
  Rows match by ISO alpha-3, falling back to the English name for entities
  without an ISO code. The panel also matches by year. A key change appears
  as a removal and an addition.
- `*-columns` shows schema and missing-count changes. `*-values` lists each
  changed value on shared rows, including identifiers and classifications.
- `aliases` compares the union of old and new multilingual inputs using the
  current matcher and each snapshot's own names and English regexes. Check
  changed countries first. The exact-match flags distinguish new translations
  from regex fallbacks. Other possible regex inputs are outside this audit.

Refresh translations from the pinned upstream release. Report translation
errors upstream. Avoid local historical alias lists and language-specific
exceptions in English regexes. Test general matching rules with shared
fixtures and review conversion changes before release.

## December 2026 review

| Source | Decision |
|---|---|
| [CoW State System Membership v2024](https://correlatesofwar.org/data-sets/state-system-membership/) | Use the names and codes supplied with each annual record. [Code 345](https://correlatesofwar.org/wp-content/uploads/State-System-Membership-Codebook-V2024.pdf) changes from YUG to SRB in 2006. The panel preserves both periods. The cross-section assigns 345 to Serbia and keeps YUG available for Yugoslavia. |
| [Gleditsch–Ward v7](http://ksgleditsch.com/statelist.html) | Use the independent-state series `ksgmdw.txt` through 2020. This replaces the old series through 2017. The separate microstate file remains outside the scope of this series. |
| [World Bank API](https://api.worldbank.org/V2/en/countries/?format=json&per_page=2000) | Use API regions, including the [July 2025 change for Afghanistan and Pakistan](https://databank.worldbank.org/metadataglossary/world-development-indicators/country/MNA). The classification spreadsheet still disagrees. Apply the same regional label to historical entries in the manual supplement. |
| [ITU Operational Bulletin 1123](https://www.itu.int/dms_pub/itu-t/opb/sp/T-SP-OB.1123-2017-OAS-PDF-E.pdf) | Supplement the 2011 list with Kosovo's country calling code 383. |
| [IANA root zone](https://www.iana.org/domains/root/db) | Keep active and eligible two-letter country domains. Omit retired domains including .an and the reserved .gb. Use .uk for the United Kingdom. |
| [Eurostat GEO](https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/codelist/ESTAT/GEO/latest?format=TSV&lang=en) | Updated labels for KR and NR. The codes are unchanged. |
| [IMF October 2026 WEO](https://data.imf.org/datasets/WEO) | Use `countrycode_previous` in the [workbook](https://data.imf.org/-/media/iData/External-Storage/Documents/0FA3DC49A04D446E9D69DBEB29979E1C/en/WEOOct2026all.xlsx) sheet “Country Group Composition”. All 197 numeric mappings agree after adding Andorra, Liechtenstein, Puerto Rico and Tuvalu. Retain the 25 additional existing entries outside this edition. |

### Unicode CLDR 49

The [CLDR 49](https://cldr.unicode.org/downloads/cldr-49) refresh uses
Unicode's [JSON distribution](https://github.com/unicode-org/cldr-json).
Territory IDs stay stable when English names change. For example, the
examples table uses TF, now called French Southern and Antarctic Lands.

Run `Rscript dictionary/get_cldr.R` with jsonlite installed. Set
`CLDR_ARCHIVE` to use a local copy of the pinned npm tarball. The supported
territories are the ISO snapshot excluding FM, MF and UM, plus XK for Kosovo.
Keep the literal code NA for Namibia.

Use ordinary, short and variant names only. Short and variant columns use
the ordinary translation for territories without that alternative in the
same locale. Leave gaps when upstream lacks a translation. Keep distinct
nonempty columns in locale order, considering ordinary names first within
each locale. CLDR 49 supplies 691 such destinations, including partial
translations. The three previous destinations absent in this release are
`cldr.name.cu`, `cldr.short.vai` and `cldr.variant.yi`.

### Other sources

- [FAO](https://www.fao.org/fileadmin/user_upload/countryprofiles/Excel/AllTerritoriesValidCurrentYear.xlsx) reproduced all 249 FAO/GAUL pairs.
  The [GAUL 2024 boundaries](https://www.fao.org/agroinformatics/training-and-resources/data-sets/data-set-detail/global-gaul-new-2024-release/en) are a different product.
- [SIX](https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/lists/list-one.xls) reproduced all 246 currency assignments.
  The [ECB](https://data-api.ecb.europa.eu/service/codelist/ECB/CL_AREA?detail=full),
  [DHS](https://api.dhsprogram.com/rest/dhs/countries?select=DHS_CountryCode,CountryName&f=json),
  [UN M49](https://unstats.un.org/unsd/methodology/m49/overview/) and both World Bank code lists matched the snapshots.
  The [UNHCR](https://api.unhcr.org/population/v1/countries) identifiers still match after retaining the manual Kosovo entry.
- [NGA](https://geonames.nga.mil/geonames/GNSHome/reference.html) lists GENC Edition 3 Update 26. The publisher's download failed during this audit, so the data remain at Update 17. To refresh from a verified local workbook, run `GENC_XLSX=/path/to/workbook.xlsx Rscript dictionary/get_genc.R`.
- [V-Dem](https://www.v-dem.net/release-statement-for-v16-of-the-v-dem-dataset/) is already at v16. Keep the [Polity](https://www.systemicpeace.org/polityproject.html) series and withdrawn [FIPS](https://www.nist.gov/system/files/documents/itl/October-2011-Replacement-Standards-for-Withdrawn-FIPS-on-Geographic-Codes.pdf) codes as historical series.
- [WVS](https://www.worldvaluessurvey.org/AJDocumentationSmpl.jsp?CndWAVE=-1&INID=&SAID=-1) has newer longitudinal documentation. A replacement for the integrated S003 mapping still needs verification. The IOC PDF was unavailable. No verified replacement was found for the manual [ICAO](https://www.icao.int/icaos-regional-presence), [aviation](https://www.eurocontrol.int/publication/eurocontrol-forecast-2026-2032) or UN procurement classifications. The 249 ISO code triples matched a [secondary list](https://github.com/wooorm/iso-3166). The official ISO names still need a separate review.

## Directed conversions

The [design and examples](https://github.com/vincentarelbundock/countrycode/issues/393)
describe the Soviet Union pilot. The files under `mappings/` are build inputs.
Their internal keys can change. Keep those keys out of converted values,
user decision files and published datasets.

### Where to make a change

| File in `mappings/` | What to edit |
| --- | --- |
| `entities.csv` | Canonical names, public rows, legacy links and optional lifetimes |
| `sources.csv` | The default entity for each source label |
| `assignments.csv` | Exceptions to that default for specific years or intervals |
| `exclusions.csv` | Observations excluded from the public dictionary or panel |
| `schemes.csv` | Code types, origin support and normalization |
| `rules.csv` | Name patterns, code corrections, ambiguities and conversion policies |

For example, the default entity for V-Dem Germany is DEU in `sources.csv`.
The 1949–1989 observations belong to XGFR in `assignments.csv`. A dated
alias in `rules.csv` lets English name inputs follow that same assignment.

Register a distinct entity even if only one source recognizes it. Use
ISO 3166-1 where available, then ISO 3166-3 for former entities, then a
unique four-letter extension beginning with X. The public row may be
empty. A combined row can have a legacy link. To bound an entity's
lifetime, fill in `start`, `end` and all four `period_*` fields together.
Keep source-specific cutoffs in `assignments.csv`.

### Rules

Every row needs an `action`, `ccid`, `scheme` and `reason`. Fill the
additional fields below and leave unrelated fields empty.

| Action | Additional fields |
| --- | --- |
| `alias` | Put the regex in `code`, its origin in `scheme` and its provenance in `source`. |
| `add` | Supply `code`, `source`, `decode` and `encode`. Decode accepts an input. Encode supplies an output. |
| `replace` | Supply the same fields as `add`, plus all four `expected_*` fields describing the current assignment. |
| `ambiguous` | Supply the disputed `code` and a `reference` for each candidate entity. |
| `share`, `reconcile` | Supply `target_ccid` and `reference`. Sharing applies in both modes. Reconciliation applies in legacy mode. |
| `missing` | Supply a `reference` explaining why the output is suppressed. |

Individual schemes take precedence over `@cldr` policies. The default
`scope` is `static`. For `period` supply both endpoints as YYYY, YYYY-MM or
YYYY-MM-DD, preserving each source's precision. Reserve `timeless` for
invariant assignments.

### Source coverage and verification

Annual observations come from the unextended snapshots. Keep the
original Gleditsch–Ward endpoints in `gw-intervals.csv`.
For Gleditsch–Ward, an `interval` selector in `assignments.csv`
partitions one original label's coverage. Include every segment from the
first source day through the last. The builder rejects gaps and overlaps.
The GDR cutoff supplies a day boundary for Germany. The Polity series for
the Soviet Union and Vietnam supplies years only. Exact days inside an
uncertain transition remain unresolved. An alias with scope `dated` takes
precedence over broader names only in dated lookups. Optional `start` and
`end` bounds limit that precedence to dates within the alias period.

Run `make dictionary` and review the generated reports in `build/`. Use
`sources.csv` to trace observations, `exceptions.csv` and `exclusions.csv`
to inspect rules, and `decisions.csv` to compare the baseline and modes.
These audit files are separate from user overrides. Run both package
test suites before committing the private indexes together.

Run `Rscript scripts/test-mappings.R` to exercise the compiler in an isolated
copy. In the decisions report, `source_start` and `source_end` preserve the
original bounds. The narrower start and end columns separate changes in
coverage, policy or reverse decoding. A shared output supplements direct
evidence during the target's coverage. Only a missing rule can block it.

CoW and Polity refreshes keep all annual observations. A `panel` exclusion
identifies a row by source, label, year and expected code and removes it
only from the public join. Use `panel_alias` when two records describe the
same entity in one year. Both codes decode, and the retained row supplies
the output. The audit records sparse assignments superseded by a static
policy as `suppressed_encode` or `suppressed_decode`.
