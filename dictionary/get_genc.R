source("dictionary/utilities.R")

# NGA publishes the GENC/GEC crosswalk on the GNS reference page.
# https://geonames.nga.mil/geonames/GNSHome/reference.html
# GENC_XLSX can point to a local copy of the official workbook.
path <- Sys.getenv("GENC_XLSX")
if (!nzchar(path)) {
  url <- "https://geonames.nga.mil/geonames/GNSSearch/GNSDocs/xlsdocs/GENC_ED3U26_GEC_XWALK.xlsx"
  path <- tempfile(fileext = ".xlsx")
  download.file(url, path, mode = "wb")
}
genc <- readxl::read_excel(
  path,
  sheet = "Codes_for_GE_Names",
  skip = 2,
  col_types = "text"
)

bad <- c(
  'AKROTIRI',
  'ASHMORE AND CARTIER ISLANDS',
  'BAKER ISLAND',
  'CLIPPERTON ISLAND',
  'CORAL SEA ISLANDS',
  'DHEKELIA',
  'DIEGO GARCIA',
  'ENTITY 1',
  'ENTITY 2',
  'ENTITY 3',
  'ENTITY 4',
  'ENTITY 5',
  'ENTITY 6',
  'EUROPA ISLAND',
  'GLORIOSO ISLANDS',
  'GUANTANAMO BAY NAVAL BASE',
  'HOWLAND ISLAND',
  'JAN MAYEN',
  'JARVIS ISLAND',
  'JOHNSTON ATOLL',
  'JUAN DE NOVA ISLAND',
  'KINGMAN REEF',
  'MIDWAY ISLANDS',
  'NAVASSA ISLAND',
  'PALMYRA ATOLL',
  'PARACEL ISLANDS',
  'SAINT MARTIN',
  'SPRATLY ISLANDS',
  'TROMELIN ISLAND',
  'UNKNOWN',
  'WAKE ISLAND',
  'BASSAS DA INDIA',
  'GAZA STRIP',
  "ABU MUSA AND TUNB ISLANDS",
  "ABYEI",
  "AKSAI CHIN AND OTHER AREAS",
  "CONEJO ISLAND",
  "CORISCO BAY ISLANDS",
  "DOUMEIRA ISLANDS",
  "DRAMANA AND SHAKHATOE",
  "GEYSER REEF",
  "HANS ISLAND",
  "HEIPETHES ISLANDS",
  "KALAPANI",
  "KOALOU / KOUROU",
  "MINERVA REEFS",
  "PARSLEY ISLAND",
  "SAPODILLA CAYES",
  "SIACHEN",
  "BRAZILIAN ISLAND",
  "CONGO RIVER ISLANDS"
)

genc <- data.frame(
  country = genc$Name,
  genc2c = genc[["2-character Code"]],
  genc3c = genc[["3-character Code"]],
  genc3n = genc[["Numeric Code"]]
)
genc <- subset(genc, !country %in% bad)
stopifnot(
  nrow(genc) >= 240,
  !anyNA(genc),
  all(grepl("^[0-9]{1,3}$", genc$genc3n)),
  identical("NA", genc$genc2c[tolower(genc$country) == "namibia"])
)
genc$genc3n <- sprintf("%03d", as.integer(genc$genc3n))
stopifnot(!any(vapply(genc, anyDuplicated, integer(1)) > 0))
invisible(index_codes(genc))
write_codes(genc, "dictionary/data_genc.csv")
