source("dictionary/utilities.R")

tmp <- tempfile()
url <- 'https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/codelist/ESTAT/GEO/latest?format=TSV&lang=en'
download.file(url, tmp, quiet = TRUE, mode = 'wb')

eurostat <- read.delim(
  tmp,
  header = FALSE,
  col.names = c("eurostat", "country"),
  colClasses = "character",
  na.strings = "",
  encoding = "UTF-8"
)
bad_code <- c('EU', 'EA')
bad_name <- c(
  "Clipperton",
  "Sark",
  "Euro area (EA11-2000, EA12-2006, EA13-2007, EA15-2008, EA16-2010, EA17-2013, EA18-2014, EA19)",
  "European Union (EU6-1972, EU9-1980, EU10-1985, EU12-1994, EU15-2004, EU25-2006, EU27-2013, EU28)",
  "Franc Zone",
  "Metropolitan France",
  "Investment Facility",
  "Tibet (under the administration of China)"
)

eurostat <- subset(
  eurostat,
  nchar(eurostat) == 2 &
    !country %in% bad_name &
    !eurostat %in% bad_code
)
eurostat$country[
  eurostat$country %in%
    c("China (including Hong Kong)", "China including Hong Kong")
] <- "China"
eurostat$country[eurostat$country == "Saint Martin"] <- "Saint Martin (FR)"
write_codes(
  eurostat[order(eurostat$eurostat), ],
  "dictionary/data_eurostat.csv"
)
