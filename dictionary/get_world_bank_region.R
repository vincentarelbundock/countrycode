source("dictionary/refresh.R")

x <- world_bank_countries()
automatic <- data.frame(country = x$name, region = trimws(x$region.value))
automatic <- unique(na.omit(automatic[order(x$iso2Code), ]))

# Supplement the API for places outside the World Bank classification.
regions <- c(
  "Åland Islands" = "Europe & Central Asia",
  "Anguilla" = "Latin America & Caribbean",
  "Austria-Hungary" = "Europe & Central Asia",
  "Baden" = "Europe & Central Asia",
  "Bavaria" = "Europe & Central Asia",
  "Bonaire, Sint Eustatius and Saba" = "Latin America & Caribbean",
  "Brunswick" = "Europe & Central Asia",
  "Christmas Island" = "East Asia & Pacific",
  "Cocos (Keeling) Islands" = "East Asia & Pacific",
  "Cook Islands" = "East Asia & Pacific",
  "Czechoslovakia" = "Europe & Central Asia",
  "Falkland Islands (Malvinas)" = "Latin America & Caribbean",
  "French Guiana" = "Latin America & Caribbean",
  "German Democratic Republic" = "Europe & Central Asia",
  "Guadeloupe" = "Latin America & Caribbean",
  "Guernsey" = "Europe & Central Asia",
  "Hamburg" = "Europe & Central Asia",
  "Hanover" = "Europe & Central Asia",
  "Heard Island and McDonald Islands" = "East Asia & Pacific",
  "Hesse Electoral" = "Europe & Central Asia",
  "Hesse Grand Ducal" = "Europe & Central Asia",
  "Hesse-Darmstadt" = "Europe & Central Asia",
  "Hesse-Kassel" = "Europe & Central Asia",
  "Holy See (Vatican City State)" = "Europe & Central Asia",
  "Jersey" = "Europe & Central Asia",
  "Martinique" = "Latin America & Caribbean",
  "Mecklenburg Schwerin" = "Europe & Central Asia",
  "Modena" = "Europe & Central Asia",
  "Montserrat" = "Latin America & Caribbean",
  "Nassau" = "Latin America & Caribbean",
  "Naoero" = "East Asia & Pacific",
  "Netherlands Antilles" = "Latin America & Caribbean",
  "Niue" = "East Asia & Pacific",
  "Norfolk Island" = "East Asia & Pacific",
  "Oldenburg" = "Europe & Central Asia",
  "Parma" = "Europe & Central Asia",
  "Piedmont-Sardinia" = "Europe & Central Asia",
  "Pitcairn" = "East Asia & Pacific",
  "Prussia" = "Europe & Central Asia",
  "Saint Barthelemy" = "Latin America & Caribbean",
  "Saint Pierre and Miquelon" = 'North America',
  "Sardinia" = "Europe & Central Asia",
  "Saxe-Weimar-Eisenach" = "Europe & Central Asia",
  "Saxony" = "Europe & Central Asia",
  "Serbia and Montenegro" = "Europe & Central Asia",
  "Somalia" = "Sub-Saharan Africa",
  "Somaliland" = "Sub-Saharan Africa",
  "South Georgia and the South Sandwich Islands" = "East Asia & Pacific",
  "Taiwan, Province of China" = "East Asia & Pacific",
  "Tokelau" = "East Asia & Pacific",
  "Tuscany" = "Europe & Central Asia",
  "Two Sicilies" = "Europe & Central Asia",
  "United Arab Republic" = "Middle East, North Africa, Afghanistan & Pakistan",
  "Republic of Vietnam" = "East Asia & Pacific",
  "Wuerttemburg" = "Europe & Central Asia",
  "Wurtemberg" = "Europe & Central Asia",
  "Yemen Arab Republic" = "Middle East, North Africa, Afghanistan & Pakistan",
  "Yemen People's Republic" = "Middle East, North Africa, Afghanistan & Pakistan",
  "Yugoslavia" = "Europe & Central Asia",
  "Zanzibar" = "Sub-Saharan Africa"
)
manual <- data.frame(country = names(regions), region = unname(regions))
manual <- manual[
  !CountryToRegex(manual$country) %in% CountryToRegex(automatic$country),
]
write_codes(rbind(automatic, manual), "dictionary/data_world_bank_region.csv")
