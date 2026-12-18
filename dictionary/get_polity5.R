source("dictionary/refresh.R")
x <- read_polity("http://www.systemicpeace.org/inscr/p5v2018.xls")
p5 <- data.frame(
  p5n = as.integer(x$ccode),
  p5c = x$scode,
  country = x$country,
  year = as.integer(x$year)
)
write_codes(p5, "dictionary/data_polity5.csv")
