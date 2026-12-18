source("dictionary/utilities.R")

url <- "http://ksgleditsch.com/data/iisystem.dat"

gw <- read.delim(
  url,
  header = FALSE,
  fileEncoding = "windows-1252",
  col.names = c("gwn", "gwc", "country", "birth", "death")
)
gw$country <- sub(" \\((Prussia|Annam).*", "", gw$country)
gw$country[gw$country == "Vietnam, Republic of"] <- "Republic of Vietnam"
gw <- subset(gw, !gwc %in% c("DRV", "HSD", "HSE", "WRT"))
year <- function(x) as.integer(format(as.Date(x, "%d:%m:%Y"), "%Y"))
years <- Map(seq.int, year(gw$birth), year(gw$death))
gw <- gw[rep(seq_len(nrow(gw)), lengths(years)), c("gwn", "gwc", "country")]
gw$year <- unlist(years)
# Gran Colombia and Colombia overlap in 1830.
write_codes(subset(gw, year != 1830 | gwc != "COL"), "dictionary/data_gw.csv")
