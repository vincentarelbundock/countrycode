source("dictionary/refresh.R")

url <- "https://www.iana.org/domains/root/db"
domains <- rvest::html_table(xml2::read_html(url))[[1]]
domains <- subset(
  domains,
  Type == "country-code" &
    grepl("^\\.[a-zA-Z]{2}$", Domain) &
    !Domain %in% c(".eu", ".su", ".ac") &
    `TLD Manager` != "Retired" &
    !grepl("^Reserved", `TLD Manager`)
)
codes <- substring(domains$Domain, 2)
country <- english_name(toupper(codes), "iso2c")

# IANA sometimes assigns a domain that differs from the ISO code.
lookup_domain <- function(code) {
  doc <- xml2::read_html(paste0(url, "/", code, ".html"))
  comment <- xml2::xml_text(xml2::xml_find_first(
    doc,
    '//*[@id="body"]/article/main/comment()[1]'
  ))
  if (!grepl("designated for ", comment)) {
    return(NA_character_)
  }
  sub(".*designated for (.*)\\).*", "\\1", comment)
}
missing <- is.na(country)
if (any(missing)) {
  country[missing] <- english_name(vapply(
    codes[missing],
    lookup_domain,
    character(1)
  ))
}
out <- data.frame(country, cctld = domains$Domain)
write_codes(out[!is.na(country), ], "dictionary/data_cctld.csv")
