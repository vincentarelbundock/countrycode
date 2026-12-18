source("dictionary/utilities.R")

fetch <- function(endpoint) {
  jsonlite::fromJSON(paste0(
    "https://api.unhcr.org/population/v1/",
    endpoint
  ))$items
}
regions <- fetch("regions")
by_region <- lapply(seq_len(nrow(regions)), function(i) {
  x <- fetch(paste0("countries?unhcr_region=", regions$id[i]))
  data.frame(
    country = x$name,
    unhcr = x$code,
    unhcr.region = rep(regions$name[i], nrow(x))
  )
})
unhcr <- subset(do.call(rbind, by_region), country != unhcr)
x <- fetch("countries")
x <- x[!x$code %in% unhcr$unhcr, ]
unhcr <- rbind(
  unhcr,
  data.frame(
    country = x$name,
    unhcr = x$code,
    unhcr.region = rep(NA_character_, nrow(x))
  )
)
# Omit placeholders which simply echo the code as the country name.
unhcr <- subset(unhcr, country != unhcr)
unhcr$country[
  unhcr$country == "Serbia and Kosovo: S/RES/1244 (1999)"
] <- "Serbia"
unhcr$unhcr.region[
  unhcr$country == "South Georgia and the South Sandwich Islands"
] <- "Europe"
unhcr$unhcr.region[unhcr$country == "Tibetan"] <- "Asia and the Pacific"

# UNHCR folded Kosovo into Serbia. Keep the last known Kosovo code.
if (!"Kosovo" %in% unhcr$country) {
  unhcr <- rbind(
    unhcr,
    data.frame(country = "Kosovo", unhcr = "KOS", unhcr.region = "Europe")
  )
}
write_codes(
  unhcr[order(unhcr$country, method = "radix"), ],
  "dictionary/data_unhcr.csv"
)
