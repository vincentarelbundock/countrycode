source("dictionary/utilities.R")

bad <- c("Gaza and Jericho") # Collides with State of Palestine

url <- 'https://data-api.ecb.europa.eu/service/codelist/ECB/CL_AREA?detail=full'
ns <- c(
  str = "http://www.sdmx.org/resources/sdmxml/schemas/v2_1/structure",
  com = "http://www.sdmx.org/resources/sdmxml/schemas/v2_1/common"
)
doc <- xml2::read_xml(url)
codes <- xml2::xml_find_all(doc, ".//str:Code", ns)
ecb <- data.frame(
  country = xml2::xml_text(xml2::xml_find_first(codes, "com:Name", ns)),
  ecb = xml2::xml_attr(codes, "id")
)
ecb <- subset(ecb, grepl("^[[:upper:]]{2}$", ecb) & !country %in% bad)
ecb$ecb[ecb$country == "Namibia"] <- "NA"
write_codes(ecb, "dictionary/data_ecb.csv")
