source("dictionary/refresh.R")

url <- 'https://www.six-group.com/dam/download/financial-information/data-center/iso-currrency/lists/list-one.xls'
tmpxls <- tempfile(fileext = '.xls')
download.file(url, tmpxls, quiet = TRUE, mode = 'wb')

x <- readxl::read_excel(tmpxls, skip = 3)
unlink(tmpxls)
x <- x[is.na(x$Fund) & !is.na(x[["Alphabetic Code"]]), ]
codes <- data.frame(
  country = english_name(x$ENTITY),
  currency = x$Currency,
  iso4217c = x[["Alphabetic Code"]],
  iso4217n = as.numeric(x[["Numeric Code"]])
)
# Select a single currency where more than one is listed.
exclude <- c(
  "Bhutan Indian Rupee",
  "Cuba Peso Convertible",
  "El Salvador El Salvador Colon",
  "Haiti US Dollar",
  "Lesotho Rand",
  "Namibia Rand",
  "Panama US Dollar",
  "Uruguay Unidad Previsional"
)
codes <- subset(
  codes,
  !is.na(country) &
    !paste(country, currency) %in% exclude &
    !paste(country, iso4217c) %in% c("Venezuela VES", "Sierra Leone SLL")
)
stopifnot(!anyDuplicated(codes$country), !anyNA(codes))
write_codes(codes, "dictionary/data_iso4217.csv")
