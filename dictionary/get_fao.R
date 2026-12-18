source("dictionary/utilities.R")

url <- 'http://www.fao.org/fileadmin/user_upload/countryprofiles/Excel/AllTerritoriesValidCurrentYear.xlsx'
tmp_xlsx <- tempfile(fileext = '.xlsx')
download.file(url, tmp_xlsx, quiet = TRUE, mode = 'wb')

bad <-
  c(
    "A&N Islands",
    "Arunachal Pradesh",
    "Ashmore and Cartier Islands",
    "Baker Island",
    "Bird Island",
    "Canary Islands",
    "Canton and Enderbury Islands",
    "Channel Islands",
    "Clipperton Island",
    "Coral Sea Islands Territory",
    "Dhekelia and Akrotiri SBAs",
    "Diego Garcia",
    "England and Wales",
    "Europa Island",
    "Glorioso Islands",
    "Golan Heights",
    "Greater Antilles",
    "Hala'ib triangle",
    "Howland Island",
    "Ilemi triangle",
    "Jammu Kashmir",
    "Jarvis Island",
    "Johnston Island",
    "Juan de Nova Island",
    "Kerguelen Islands",
    "Kingman Reef",
    "Kuril Islands",
    "Liancourt Rocks",
    "Ma'tan al-Sarra",
    "Madeira Islands",
    "Marion Island",
    "Midway Island",
    "Navassa Island",
    "Palmyra Atoll",
    "Paracel Islands",
    "Prince Edward Island",
    "Ross Dependency",
    "Scarborough Reef",
    "Senkaku Islands",
    "Spratly Islands",
    "Tromelin Island",
    "Wake Island",
    "West Papua",
    "The West Bank",
    "Occupied Palestinian Territory",
    "Bassas da India",
    "Gaza Strip",
    "Panama, Former Canal Zone"
  )

x <- readxl::read_excel(tmp_xlsx)
unlink(tmp_xlsx)
fao <- data.frame(
  country = x$SNAME_EN,
  fao = as.integer(x$FAOSTAT_CODE),
  gaul = as.integer(x$GAUL_CODE)
)
fao$country[fao$country %in% "US Minor Is."] <- "US Minor Outlying Islands"
write_codes(subset(fao, !country %in% bad), "dictionary/data_fao.csv")
