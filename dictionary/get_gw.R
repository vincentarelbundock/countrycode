source("dictionary/utilities.R")

# Gleditsch & Ward v7.0, independent states through 2020.
# http://ksgleditsch.com/statelist.html lists iisystem.dat as the old series.
url <- "http://ksgleditsch.com/data/ksgmdw.txt"
path <- tempfile()
download.file(url, path, mode = "wb")
gw <- read.delim(path, fileEncoding = "windows-1252")
unlink(path)
stopifnot(identical(
  names(gw),
  c("statenumber", "stateid", "countryname", "start", "end")
))
write_codes(gw, "dictionary/gw-intervals.csv")
names(gw) <- c("gwn", "gwc", "country", "birth", "death")
gw$country <- sub(" \\((Prussia|Annam).*", "", gw$country)
gw$country[gw$country == "Vietnam, Republic of"] <- "Republic of Vietnam"
gw <- subset(gw, !gwc %in% c("DRV", "HSD", "HSE", "WRT"))
year <- function(x) as.integer(format(as.Date(x), "%Y"))
years <- Map(seq.int, year(gw$birth), year(gw$death))
gw <- gw[rep(seq_len(nrow(gw)), lengths(years)), c("gwn", "gwc", "country")]
gw$year <- unlist(years)
# Gran Colombia and Colombia overlap in 1830.
write_codes(subset(gw, year != 1830 | gwc != "COL"), "dictionary/data_gw.csv")
