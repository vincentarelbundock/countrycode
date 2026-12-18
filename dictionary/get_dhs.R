source("dictionary/utilities.R")

url <- 'https://api.dhsprogram.com/rest/dhs/countries?select=DHS_CountryCode,CountryName&f=json'

x <- jsonlite::fromJSON(url)$Data
dhs <- data.frame(country = x$CountryName, dhs = x$DHS_CountryCode)
write_codes(subset(dhs, dhs != "OS"), "dictionary/data_dhs.csv")
