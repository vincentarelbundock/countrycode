source("dictionary/utilities.R")

# Optional source refreshes use the previously built table for name lookups.
english_name <- function(x, origin = "country.name.en.regex") {
  load("r/data/codelist.rda")
  countrycode(
    x,
    origin,
    "country.name.en",
    warn = FALSE,
    custom_dict = as.data.frame(codelist),
    origin_regex = origin == "country.name.en.regex"
  )
}

world_bank_countries <- function() {
  url <- "https://api.worldbank.org/V2/en/countries/?format=json&per_page=2000"
  x <- jsonlite::fromJSON(url, flatten = TRUE)[[2]]
  subset(x, region.value != "Aggregates")
}

# Keep overlapping Polity observations. The offline builder applies panel exclusions.
read_polity <- function(url) {
  path <- tempfile(fileext = ".xls")
  on.exit(unlink(path))
  download.file(url, path, quiet = TRUE, mode = "wb")
  readxl::read_excel(path)
}
