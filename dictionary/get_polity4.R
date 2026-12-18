source("dictionary/refresh.R")
x <- read_polity("http://www.systemicpeace.org/inscr/p4v2015.xls")
p4 <- data.frame(
  p4n = as.integer(x$ccode),
  p4c = x$scode,
  p4.name = x$country,
  year = as.integer(x$year),
  country = x$country
)
write_codes(p4, "dictionary/data_polity4.csv")
