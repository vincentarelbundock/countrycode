# Full V-Dem v16 source from https://github.com/vdeminstitute/vdemdata
vdem <- readRDS("dictionary/data_vdem.rds")[c(
  "country_name",
  "country_id",
  "year"
)]
names(vdem) <- c("country", "vdem", "year")
vdem$country[vdem$country == "Czechia" & vdem$year < 1993] <- "Czechoslovakia"
vdem$vdem.name <- vdem$country
vdem_source <- vdem
# The dictionary has one regex for the West Bank and Gaza.
vdem <- subset(
  vdem,
  country != "Palestine/West Bank" &
    !(year == 1948 & country == "Palestine/Gaza")
)
