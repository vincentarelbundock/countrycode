#import "/.calepin/calepin.typ" as calepin
#show: calepin.document

#set document(title: [Contributions])

#metadata((
  title: "Contributions",
  summary: "How to add a new country code, contribute a custom dictionary, and set the dictionary attributes countrycode reads.",
)) <website-metadata>

#calepin.setup(
  echo: true,
  eval: true,
  results: "verbatim",
)

#title()

= Building the dictionaries

Run `make dictionary` or `Rscript --vanilla scripts/build-dictionary.R` from
the repository root. The build uses only base R and the checked-in source
files. It rebuilds the R tables, exports all four Python archives, and
reads the exports back to check them against the R data.
To compare all ten output files with a saved copy or another checkout,
run `Rscript scripts/check-dictionary.R <reference-root>` after the build.

To update a source, run its individual `dictionary/get_*.R` script before
rebuilding. Only these optional refreshes may need internet access or
additional packages. They use `readxl` for spreadsheets, `jsonlite` for JSON,
`xml2` and `rvest` for XML and HTML, and `pdftools` for PDFs.

= New codes

New country codes are created by two files:

+ `dictionary/get_*.R` is an `R` script which can scrape the code from an original online source (e.g., `get_world_bank.R`). This scripts only side effect is that it writes a CSV file to the `dictionary` folder.
+ `dictionary/data_*.csv` is a CSV file with 1 column called `country`, which includes the English country name, and 1 or more columns named after the codes you want to add (e.g., `iso3c`, `un.name.en`, `continent`).

After creating those two files, you should:

- Run `make dictionary`
- If the code is a valid origin code (i.e., no two countries share the same code), add it to the `valid_origin` vector in `R/countrycode.R`
- Add the new code name to the documentation in `R/codelist.R`
- Build the documentation using the devtools package: `devtools::document()`
- Add a bullet point to `NEWS.md` file.

If you need help with any of these steps, or if you just want to submit a CSV file, feel free to open an issue on Github or write an email to Vincent. I'll be happy to help you out!

= Custom dictionaries

The `countrycode` repository holds several custom dictionaries: #link("https://github.com/vincentarelbundock/countrycode/tree/main/custom-dictionaries").

To add your own custom dictionary, please make sure that:

+ You save a comma-separated CSV file that looks something like `custom-dictionaries/data_us_states.csv`
+ The custom dictionary has a unique purpose (not overlapping with existing custom dictionaries)
+ It uses UTF-8 encoding and conforms to RFC 4180 CSV standard (e.g. comma-delimited, etc.).
  - `R` commands to produce such a file are shown below.
+ #box[\<NA\>]/blank fields are blank, not the string 'NA' (not RFC 4180, but important here because of Namibia)
+ It has concise, sensible, valid (in the R data frame sense) column header names

Using base write.csv:

```r
#| eval: false
write.csv(custom_dict, 'custom_dict.csv', quote = TRUE, na = '',
          row.names = FALSE, qmethod = 'double', fileEncoding = 'UTF-8')
```

Using `readr`:

```r
#| eval: false
readr::write_csv(custom_dict, 'custom_dict.csv', na = '')
```

= Attributes

When using custom dictionaries, it is often useful to give "meta" information to `countrycode` so that it knows how to use certain codes. To do this, we can set attributes of the dictionary. In this example, we download a dictionary of US state codes. Then, we identify a column of regular expressions using the `origin_regex` attribute, and we identify the valid origin codes using the `origin_valid` attribute.

```r
#| error: true
#| message: false
library(countrycode)

state_dict <- "https://raw.githubusercontent.com/vincentarelbundock/countrycode/main/custom-dictionaries/data_us_states.csv"
state_dict <- read.csv(state_dict)

attr(state_dict, "origin_regex") <- "state.regex"
attr(state_dict, "origin_valid") <- c("state.regex", "abbreviation")

countrycode("Alabama", "state.regex", "abbreviation", custom_dict = state_dict)

countrycode("AL", "abbreviation", "state", custom_dict = state_dict)

countrycode("Alabama", "state", "abbreviation", custom_dict = state_dict)
```
