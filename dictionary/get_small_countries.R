# Small countries not covered by V-Dem, CoW, or Polity.
# Manually collected by the package maintainers.
events <- read.csv(
  "dictionary/data_small_countries.csv",
  na.strings = "",
  encoding = "UTF-8"
)
events$end[is.na(events$end)] <- 2020
events <- subset(events, start <= 2020 & start <= end)
years <- Map(seq.int, events$start, pmin(events$end, 2020))
small_countries <- data.frame(
  country = rep(events$country, lengths(years)),
  year = as.double(unlist(years))
)
