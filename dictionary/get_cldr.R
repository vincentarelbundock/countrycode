source("dictionary/utilities.R")

# Unicode publishes the full locale data in unicode-org/cldr-json.
version <- "49.0.0"
url <- sprintf(
  "https://registry.npmjs.org/cldr-localenames-full/-/cldr-localenames-full-%s.tgz",
  version
)
archive <- Sys.getenv("CLDR_ARCHIVE")
if (!nzchar(archive)) {
  archive <- tempfile(fileext = ".tgz")
  download.file(url, archive, mode = "wb")
}
files <- grep(
  "^package/main/[A-Za-z0-9-]+/territories[.]json$",
  untar(archive, list = TRUE),
  value = TRUE
)
stopifnot("package/main/en/territories.json" %in% files)
root <- tempfile()
dir.create(root)
untar(archive, files = files, exdir = root)


# Match by territory ID even when the English display name changes.
# Keep the existing territory scope (Kosovo plus ISO except FM, MF and UM).
ids <- sort(
  c(
    setdiff(read_codes("dictionary/data_iso.csv")$iso2c, c("FM", "MF", "UM")),
    "XK"
  ),
  method = "radix"
)
stopifnot(!anyNA(ids), !anyDuplicated(ids), all(c("TF", "NA") %in% ids))
get_names <- function(file) {
  locale <- basename(dirname(file))
  language <- tolower(chartr("-", "_", locale))
  data <- jsonlite::fromJSON(file.path(root, file))$main[[
    locale
  ]]$localeDisplayNames$territories
  stopifnot(length(data) > 0)
  values <- unlist(data)
  ordinary <- unname(values[ids])
  out <- list(name = ordinary)
  for (variant in c("short", "variant")) {
    alt <- unname(values[paste0(ids, "-alt-", variant)])
    alt[is.na(alt)] <- ordinary[is.na(alt)]
    out[[variant]] <- alt
  }
  names(out) <- paste("cldr", names(out), language, sep = ".")
  out
}

# Prefer the base locale to a regional duplicate, and ordinary to short
# or variant when they are identical. Keep gaps in partial translations.
locales <- basename(dirname(files))
columns <- do.call(
  c,
  lapply(files[order(locales, method = "radix")], get_names)
)
stopifnot(!anyDuplicated(names(columns)))
columns <- columns[
  !duplicated(columns) & !vapply(columns, function(x) all(is.na(x)), logical(1))
]
cldr <- as.data.frame(columns[sort(names(columns), method = "radix")])
cldr$country <- cldr$cldr.name.en
stopifnot(!anyDuplicated(cldr$country), !anyNA(cldr$country))
invisible(index_codes(cldr))
write_codes(cldr, "dictionary/data_cldr.csv")
