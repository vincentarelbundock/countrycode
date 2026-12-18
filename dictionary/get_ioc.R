source("dictionary/utilities.R")

url <- 'https://stillmed.olympics.com/media/Document%20Library/OlympicOrg/Documents/National-Olympic-Committees/List-of-National-Olympic-Committees-in-IOC-Protocol-Order.pdf'

blocks <- unlist(strsplit(pdftools::pdf_text(url), "\n\n", fixed = TRUE))
entries <- regmatches(
  blocks,
  regexpr("[A-Z]{3}\\s+.+?(?=\\s{2})", blocks, perl = TRUE)
)
entries <- trimws(gsub("[[:space:]]+", " ", entries))
ioc <- data.frame(country = substring(entries, 5), ioc = substr(entries, 1, 3))
ioc <- subset(ioc, !ioc %in% c("NOC", "IOA", "IOP", "EOR"))
write_codes(
  ioc[order(ioc$country, method = "radix"), ],
  "dictionary/data_ioc.csv"
)
