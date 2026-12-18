source("custom-dictionaries/utilities.R")

# Source https://ntnu.app.box.com/v/EXIOBASEconcordances
# CountryMappingDESIRE.xlsx, sheet CountryList (Name, DESIRE Number, DESIRE code).
build_custom(
  "exiobase3",
  c(
    country.name = "country",
    exiobase.num = "exiobase_num",
    exiobase.cha = "exiobase_code"
  )
)
