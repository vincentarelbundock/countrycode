# Build both packages offline from the checked-in sources using only R.
if (!l10n_info()[["UTF-8"]]) {
  warning("Building multilingual dictionaries outside a UTF-8 locale")
}
source("dictionary/utilities.R")
source("dictionary/get_small_countries.R")
source("dictionary/get_telephone.R")
source("dictionary/get_vdem.R")

files <- Sys.glob("dictionary/data_*.csv")
names(files) <- sub("^data_(.*)\\.csv$", "\\1", basename(files))
scrapers <- sub(
  "^get_(.*)\\.R$",
  "\\1",
  basename(Sys.glob("dictionary/get_*.R"))
)
missing <- setdiff(scrapers, c(names(files), "countryname_dict", "vdem"))
if (length(missing)) {
  stop("Missing datasets: ", paste(missing, collapse = ", "))
}
manual <- setdiff(names(files), c(scrapers, "regex"))
if (length(manual)) {
  warning("Missing scrapers: ", paste(manual, collapse = ", "))
}

files <- files[!names(files) %in% c("regex", "small_countries", "telephone")]
sources <- lapply(files, read_codes)
sources$small_countries <- small_countries
sources$telephone <- telephone
sources$vdem <- vdem
source("scripts/directed.R")
raw <- sources
raw$vdem <- vdem_source
raw$telephone <- telephone_source
sources <- public_sources(sources)

# Each source has unique keys. Match directly to preserve the order and
# types of the left table, including missing values for unmatched rows.
key <- "country.name.en.regex"
join_codes <- function(left, right) {
  by <- if ("year" %in% names(left) && "year" %in% names(right)) {
    c(key, "year")
  } else {
    key
  }
  index <- function(x) {
    if (length(by) == 1L) x[[key]] else paste(x[[key]], x$year, sep = "\r")
  }
  columns <- setdiff(names(right), by)
  stopifnot(!any(columns %in% names(left)))
  rows <- match(index(left), index(right))
  left[columns] <- right[rows, columns, drop = FALSE]
  left
}

check_codes(regex_dictionary)
is_panel <- vapply(sources, function(x) "year" %in% names(x), logical(1))
cs <- Reduce(join_codes, sources[!is_panel], init = regex_dictionary)
check_codes(cs)
stopifnot(nrow(cs) > 250, ncol(cs) > 50)

# Only observed country-years can survive the panel join.
panels <- lapply(sources[is_panel], extend_coverage)
keys <- lapply(panels, function(x) x[c(key, "year")])
observed <- unique(do.call(rbind, unname(keys)))
pan <- Reduce(join_codes, panels, init = observed)
pan <- pan[rowSums(!is.na(pan[-(1:2)])) > 0, ]
pan <- pan[
  order(pan[[key]], pan$year, decreasing = c(FALSE, TRUE), method = "radix"),
]

# The most recent observation can come from a different year for each code.
latest <- pan[!duplicated(pan[[key]]), key, drop = FALSE]
for (name in setdiff(names(pan), c(key, "year"))) {
  valid <- !is.na(pan[[name]])
  rows <- match(latest[[key]], pan[[key]][valid])
  latest[[name]] <- pan[[name]][valid][rows]
}
exclusions <- mapping("exclusions")
for (i in seq_len(nrow(exclusions))) {
  rule <- exclusions[i, ]
  if (rule$scope != "static") {
    next
  }
  stopifnot(rule$scope == "static", rule$scheme %in% names(raw[[rule$source]]))
  row <- which(latest[[key]] == CountryToRegex(rule$record_key))
  stopifnot(length(row) == 1, latest[[rule$scheme]][row] == rule$expected_code)
  latest[[rule$scheme]][row] <- NA
}
cs <- join_codes(cs, latest)

priority <- c(
  "cldr.name.en",
  "iso.name.en",
  "un.name.en",
  "cow.name",
  "p4.name",
  "vdem.name",
  "country.name.en"
)
english <- rep(NA_character_, nrow(cs))
for (name in priority) {
  missing <- is.na(english)
  english[missing] <- cs[[name]][missing]
}
cs$country.name.en <- english

# Add time-invariant columns to the panel without copying CLDR translations.
extra <- setdiff(names(cs), names(pan))
extra <- extra[!grepl("cldr|name$|iso[.]name|un[.]name", extra)]
pan <- join_codes(pan, cs[c(key, extra)])
first <- c("country.name.en", "year")
remaining <- setdiff(names(pan), first)
remaining <- remaining[!grepl("name$", remaining)]
pan <- pan[
  order(pan$country.name.en, pan$year, method = "radix"),
  c(first, sort(remaining, method = "radix"))
]
columns <- order(grepl("cldr", names(cs)), names(cs), method = "radix")
cs <- cs[order(cs$country.name.en, method = "radix"), columns]

# Retain the public data class and automatic row names of the packaged tables.
as_dictionary <- function(data) {
  rownames(data) <- NULL
  class(data) <- c("tbl_df", "tbl", "data.frame")
  data
}
codelist <- as_dictionary(cs)
# The two published R archives historically use different attribute orders.
attributes(codelist) <- list(
  row.names = .set_row_names(nrow(cs)),
  names = names(cs),
  class = class(codelist)
)
codelist_panel <- as_dictionary(pan)
stage <- tempfile()
for (path in c("r/R", "r/data", "dictionary", "python/countrycode/data")) {
  dir.create(file.path(stage, path), recursive = TRUE)
}
compile_mappings(cs, raw, stage)
save(
  codelist,
  file = file.path(stage, "r/data/codelist.rda"),
  compress = "xz",
  version = 2
)
save(
  codelist_panel,
  file = file.path(stage, "r/data/codelist_panel.rda"),
  compress = "xz",
  version = 2
)
write_codes(
  cs[!startsWith(names(cs), "cldr")],
  file.path(stage, "dictionary/codelist_without_cldr.csv")
)
write_codes(pan, file.path(stage, "dictionary/codelist_panel_without_cldr.csv"))

# Export the same tables and supplementary data for the Python package.
source("dictionary/get_countryname_dict.R", local = TRUE)
codes <- grep("^cldr[.]", names(cs), value = TRUE)
stopifnot(
  all(grepl("^cldr[.](name|short|variant)[.]", codes)),
  sum(cs$iso2c %in% "TF") == 1L
)
cldr_examples <- data.frame(
  Code = codes,
  Example = unlist(cs[cs$iso2c %in% "TF", codes], use.names = FALSE)
)
save(
  cldr_examples,
  file = file.path(stage, "r/data/cldr_examples.rda"),
  compress = "xz",
  version = 2
)
output <- file.path(stage, "python/countrycode/data")
dir.create(output, recursive = TRUE, showWarnings = FALSE)
for (name in c(
  "codelist",
  "codelist_panel",
  "countryname_dict",
  "cldr_examples"
)) {
  path <- file.path(output, paste0(name, ".csv.gz"))
  data <- get(name)
  write_codes(data, path)
  # Check that the exported CSV can be read without losing any values.
  exported <- read.csv(
    path,
    check.names = FALSE,
    na.strings = "",
    encoding = "UTF-8",
    colClasses = "character"
  )
  stopifnot(
    identical(names(exported), names(data)),
    all(mapply(function(x, y) identical(as.character(x), y), data, exported))
  )
}

dir.create("build", showWarnings = FALSE)
for (path in list.files(stage, recursive = TRUE)) {
  target <- if (grepl("/", path)) path else file.path("build", path)
  stopifnot(file.copy(file.path(stage, path), target, overwrite = TRUE))
}
