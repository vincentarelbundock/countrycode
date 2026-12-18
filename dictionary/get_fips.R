source("dictionary/utilities.R")

url <- 'https://web.archive.org/web/20161214044235/http://geonames.nga.mil/gns/html/Docs/GEOPOLITICAL_CODES.xls'
filename <- tempfile(fileext = '.xls')
download.file(url, filename, mode = "wb")

bad <- c(
  'AKROTIRI SOVEREIGN BASE AREA',
  'ASHMORE AND CARTIER ISLANDS',
  'BAKER ISLAND',
  'CLIPPERTON ISLAND',
  'CORAL SEA ISLANDS',
  'DHEKELIA SOVEREIGN BASE AREA',
  'ETOROFU, HABOMAI, KUNASHIRI, AND SHIKOTAN ISLANDS',
  'EUROPA ISLAND',
  'GLORIOSO ISLANDS',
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
  'WAKE ISLAND',
  'BASSAS DA INDIA',
  'GAZA STRIP'
)

x <- readxl::read_excel(filename, sheet = "TABLE 1", skip = 2)
out <- data.frame(fips = x$Code, country = x$Name)
write_codes(subset(out, !country %in% bad), "dictionary/data_fips.csv")
