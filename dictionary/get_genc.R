source("dictionary/utilities.R")

# Check https://geonames.nga.mil/gns/html/countrycodes.html quarterly for the latest XLSX url
url <- 'https://geonames.nga.mil/geonames/GNSSearch/GNSDocs/xlsdocs/GENC_ED3U17_GEC_XWALK.xlsx'

tmp <- tempfile(fileext = ".xlsx")
download.file(url, tmp, mode = "wb")
genc <- readxl::read_excel(tmp, sheet = 'Codes_for_GE_Names', skip = 2)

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
stopifnot(identical("NA", genc$genc2c[tolower(genc$country) == "namibia"]))
write_codes(genc, "dictionary/data_genc.csv")
