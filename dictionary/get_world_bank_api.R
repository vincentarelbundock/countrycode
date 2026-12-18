source("dictionary/refresh.R")

x <- world_bank_countries()
wb <- data.frame(country = x$name, wb_api2c = x$iso2Code, wb_api3c = x$id)
write_codes(wb, "dictionary/data_world_bank_api.csv")
