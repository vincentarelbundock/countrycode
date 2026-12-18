source("custom-dictionaries/utilities.R")

# Source https://www.gtap.agecon.purdue.edu/databases/regions.aspx
# The CSVs contain one row per country in each GTAP region.
for (version in 6:11) {
  build_custom(
    paste0("gtap", version),
    c(
      country.name = "country",
      gtap.name = "gtap_name",
      gtap.num = "gtap_num",
      gtap.cha = "gtap_code"
    )
  )
}
