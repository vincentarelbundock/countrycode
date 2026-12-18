# Run dictionary scripts from the repository root. Use the local matcher so
# building the package never requires an installed copy of countrycode.
source("r/R/countrycode.R", local = TRUE)

read_codes <- function(path) {
  # Literal NA is Namibia. Keep zero-padded identifiers (e.g. GENC) as text.
  data <- read.csv(
    path,
    colClasses = "character",
    check.names = FALSE,
    encoding = "UTF-8",
    na.strings = "",
    strip.white = TRUE
  )
  for (name in names(data)) {
    values <- data[[name]]
    if (
      !all(is.na(values)) &&
        all(is.na(values) | grepl("^(0|[1-9][0-9]*)$", values))
    ) {
      data[[name]] <- as.double(values)
    }
  }
  data
}

# Use the same CSV dialect for source snapshots, review files and Python.
# write.csv quotes every string, so escape only fields that need quoting.
write_codes <- function(data, path) {
  csv_field <- function(x) {
    x <- as.character(x)
    x[is.na(x)] <- ""
    quoted <- grepl('[",\r\n]', x)
    x[quoted] <- paste0('"', gsub('"', '""', x[quoted], fixed = TRUE), '"')
    x
  }
  stopifnot(is.data.frame(data), nrow(data) > 0, !anyDuplicated(names(data)))
  con <- if (endsWith(path, ".gz")) gzfile(path, "wb") else file(path, "wb")
  on.exit(close(con))
  rows <- do.call(paste, c(unname(lapply(data, csv_field)), sep = ","))
  lines <- c(paste(csv_field(names(data)), collapse = ","), rows)
  writeLines(enc2utf8(lines), con, useBytes = TRUE)
}

regex_dictionary <- read_codes("dictionary/data_regex.csv")

CountryToRegex <- function(x, warn = TRUE) {
  countrycode(
    x,
    "country.name.en.regex",
    "country.name.en.regex",
    origin_regex = TRUE,
    custom_dict = regex_dictionary,
    warn = warn
  )
}

# Fill absent years from 2000 through 2020 with the last available snapshot.
extend_coverage <- function(data) {
  years <- setdiff(2000:2020, data$year)
  last <- data[data$year == max(data$year), ]
  for (year in years) {
    last$year <- year
    data <- rbind(data, last)
  }
  data
}

check_codes <- function(data) {
  keys <- "country.name.en.regex"
  if ("year" %in% names(data)) {
    keys <- c(keys, "year")
  }
  stopifnot(
    is.data.frame(data),
    nrow(data) >= 50,
    ncol(data) >= 2,
    all(keys %in% names(data)),
    !anyNA(data[keys]),
    !anyDuplicated(data[keys])
  )
}

index_codes <- function(data) {
  data$country.name.en.regex <- CountryToRegex(data$country)
  data$country <- NULL
  check_codes(data)
  data
}
