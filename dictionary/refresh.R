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

# Polity 4 and 5 use the same rules to resolve overlapping historical states.
read_polity <- function(url) {
  path <- tempfile(fileext = ".xls")
  on.exit(unlink(path))
  download.file(url, path, quiet = TRUE, mode = "wb")
  x <- readxl::read_excel(path)
  # Gran Colombia, Sardinia, Ethiopia, Sudan, North Vietnam, USSR,
  # Yugoslavia, and West Germany.
  omit <- c(
    "GCL 1832",
    "SAR 1861",
    "ETI 1993",
    "SDN 2011",
    "DRV 1976",
    "USR 1922",
    "YGS 1991",
    "GFR 1945",
    "GFR 1990"
  )
  x[!paste(x$scode, x$year) %in% omit, ]
}
