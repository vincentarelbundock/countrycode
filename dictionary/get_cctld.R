source("dictionary/refresh.R")

url <- "https://www.iana.org/domains/root/db"
domains <- rvest::html_table(xml2::read_html(url))[[1]]
# Include eligible country codes, as in previous editions. Exclude reserved
# .gb (the UK uses .uk), the EU, the USSR and Ascension Island.
domains <- subset(
  domains,
  Type == "Country Code" &
    Status %in% c("Active", "Eligible") &
    grepl("^\\.[a-z]{2}$", TLD) &
    !TLD %in% c(".gb", ".eu", ".su", ".ac")
)
codes <- toupper(substring(domains$TLD, 2))
codes[codes == "UK"] <- "GB"
country <- english_name(codes, "iso2c")
stopifnot(length(country) > 240, !anyNA(country), !anyDuplicated(country))
out <- data.frame(country, cctld = domains$TLD)
write_codes(
  out[order(out$cctld, method = "radix"), ],
  "dictionary/data_cctld.csv"
)
