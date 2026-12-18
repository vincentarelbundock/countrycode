source("dictionary/utilities.R")

# This script creates Unicode region subtags as pairs of Regional Indicator Symbols. Region subtags represent regions,
# not flags. When composed of Regional Indicator Symbols, they are displayed as flags on most systems, but on Windows
# they are displayed as pairs of letters.
# https://en.wikipedia.org/wiki/Regional_Indicator_Symbol

# The location specified below lists valid Unicode region subtags. They are based on ISO 3166-1 alpha-2.
# https://unicode.org/reports/tr51/#Flags
# 'While the syntax of a well-formed emoji flag sequence is defined in ED-14, only valid sequences are displayed as flags
# by conformant implementations, where: The valid region sequences are specified by Unicode region subtags as defined in
# [CLDR], with idStatus=regular, deprecated, or macroregion. For macroregions, only UN and EU are valid.'
# idStatus='deprecated' isn't relevant for countrycode because they can be many-to-one.
# idStatus='macrocode' isn't relevant for countrycode because countrycode doesn't track supranational bodies.

tar.url <- 'https://github.com/unicode-org/cldr/archive/latest.tar.gz'
region.file <- 'cldr-latest/common/validity/region.xml'
xpath <- '/supplementalData/idValidity/id[@type="region"][@idStatus="regular"]'

# Exceptional reservations are valid, but aren't entities in countrycode, so track them for exclusion.
# TODO: This should not be hardcoded. Ideally it would have a scraper similar to get_iso.R.

exceptional.reservations <- c('AC', 'CP', 'DG', 'EA', 'IC', 'TA')

# Expand CLDR ranges like AC~G, without evaluating the downloaded text.
expand_region <- function(range) {
  stopifnot(grepl("^[A-Z]{2}(~[A-Z]{1,2})?$", range))
  ends <- strsplit(range, "~", fixed = TRUE)[[1]]
  if (length(ends) == 1L) {
    return(ends)
  }
  if (nchar(ends[2]) == 1L) {
    ends[2] <- paste0(substr(ends[1], 1, 1), ends[2])
  }
  index <- (match(substr(ends, 1, 1), LETTERS) - 1) *
    26 +
    match(substr(ends, 2, 2), LETTERS) -
    1
  values <- seq.int(index[1], index[2])
  paste0(LETTERS[values %/% 26 + 1], LETTERS[values %% 26 + 1])
}

tarfile <- tempfile(fileext = ".tar.gz")
download.file(tar.url, tarfile, mode = "wb")
untar(tarfile, files = region.file, exdir = tempdir())
doc <- xml2::read_xml(file.path(tempdir(), region.file))
text <- xml2::xml_text(xml2::xml_find_first(doc, xpath))
ranges <- strsplit(trimws(text), "[[:space:]]+")[[1]]
valid.regions <- unlist(lapply(ranges, expand_region))

iso <- read_codes("dictionary/data_iso.csv")
codes <- c(iso$iso2c, "XK")
stopifnot(
  all(iso$iso2c %in% valid.regions),
  all(valid.regions %in% c(codes, exceptional.reservations))
)
# Translate ASCII capitals to their Regional Indicator Symbols.
symbol <- function(code) intToUtf8(utf8ToInt(code) - 65L + 127462L)
out <- data.frame(
  unicode.symbol = vapply(codes, symbol, character(1), USE.NAMES = FALSE),
  country = c(iso$country, "Kosovo")
)
write_codes(out, "dictionary/data_unicode_symbol.csv")
