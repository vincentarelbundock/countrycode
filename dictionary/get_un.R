source("dictionary/utilities.R")

url <- 'https://unstats.un.org/unsd/methodology/m49/overview/'
selector <- '#downloadTableEN'

doc <- xml2::read_html(url)
table <- rvest::html_element(doc, selector)
x <- as.data.frame(rvest::html_table(table, header = TRUE))
m49 <- x[c(
  "Country or Area",
  "M49 Code",
  "Region Name",
  "Region Code",
  "Sub-region Name",
  "Sub-region Code",
  "Intermediate Region Name",
  "Intermediate Region Code"
)]
names(m49) <- c(
  "country",
  "un",
  "un.region.name",
  "un.region.code",
  "un.regionsub.name",
  "un.regionsub.code",
  "un.regionintermediate.name",
  "un.regionintermediate.code"
)
write_codes(subset(m49, country != "Sark"), "dictionary/data_un.csv")
