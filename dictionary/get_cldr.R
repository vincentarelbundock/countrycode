source("dictionary/utilities.R")

# This script will get the most recently released version of the CLDR full JSON
# set of localized country names and variants

# warn if not running in an UTF-8 locale
if (!l10n_info()$`UTF-8`) {
  warning('Running in a non-UTF-8 locale!')
}

##############
#  download  #
##############

# get the zip URL for the most recent release and download to a temp file
full_url <- 'https://api.github.com/repos/unicode-cldr/cldr-localenames-full/releases/latest'
full_zip_url <- jsonlite::fromJSON(full_url)$zipball_url
zipfile <- tempfile(fileext = '.zip')
download.file(full_zip_url, zipfile, mode = "wb")

# unzip only the files named 'territories.json'
filelist <- utils::unzip(zipfile, list = TRUE)
filelist <- filelist$Name[grep('/territories.json$', filelist$Name)]
filelist <- utils::unzip(
  zipfile,
  files = filelist,
  overwrite = TRUE,
  exdir = tempdir()
)

###########
#  parse  #
###########

get_names <- function(filename) {
  language <- gsub("-", "_", basename(dirname(filename)))
  x <- jsonlite::fromJSON(filename)[[1]][[1]]$localeDisplayNames$territories
  codes <- sub("-alt-.*", "", names(x))
  variant <- ifelse(
    grepl("-alt-", names(x)),
    sub(".*-alt-", "", names(x)),
    "name"
  )
  out <- data.frame(iso2c = sort(unique(codes), method = "radix"))
  defaults <- unlist(x, use.names = TRUE)[out$iso2c]
  for (v in unique(variant)) {
    rows <- variant == v
    values <- unlist(x[rows], use.names = FALSE)[match(out$iso2c, codes[rows])]
    # Fall back to the ordinary territory name for missing variants.
    missing <- is.na(values)
    values[missing] <- defaults[missing]
    out[[paste("cldr", v, language, sep = ".")]] <- values
  }
  out
}

cldr <- Reduce(
  function(x, y) merge(x, y, by = "iso2c", all = TRUE),
  lapply(filelist, get_names)
)
unlink(filelist)
unlink(zipfile)

#######################
#  clean and combine  #
#######################

bad <- c(
  "Ascension Island",
  "Clipperton Island",
  "Diego Garcia",
  "Ceuta & Melilla",
  "European Union",
  "Eurozone",
  "Micronesia",
  "Canary Islands",
  "St. Martin",
  "Outlying Oceania",
  "Tristan da Cunha",
  "U.S. Outlying Islands",
  "United Nations",
  "Unknown Region",
  "Pseudo-Accents",
  "Pseudo-Bidi"
)

cldr <- subset(
  cldr,
  nchar(iso2c) <= 2 & !cldr.name.en %in% bad & !cldr.name.af %in% c("XA", "XB")
)
cldr$iso2c <- NULL
names(cldr) <- tolower(names(cldr))
stopifnot(!anyDuplicated(names(cldr)))
cldr <- cldr[order(names(cldr))]
cldr <- cldr[!duplicated(as.list(cldr))]

example <- cldr[
  cldr$cldr.name.en == "French Southern Territories",
  -1,
  drop = FALSE
]
stopifnot(nrow(example) == 1L)
cldr_examples <- data.frame(
  Code = names(example),
  Example = unlist(example, use.names = FALSE)
)
save(
  cldr_examples,
  file = "r/data/cldr_examples.rda",
  compress = "xz",
  version = 2
)
cldr$country <- cldr$cldr.name.en
write_codes(cldr, "dictionary/data_cldr.csv")
