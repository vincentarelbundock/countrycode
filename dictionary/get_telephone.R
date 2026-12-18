# ITU-T E.164 country codes for telecommunication
# https://www.itu.int/dms_pub/itu-t/opb/sp/T-SP-E.164D-11-2011-MSW-E.doc
# Kosovo +383 was added in ITU Operational Bulletin 1123 (2017).
telephone <- read.csv(
  "dictionary/data_telephone.csv",
  na.strings = "",
  encoding = "UTF-8",
  colClasses = c("character", "numeric")
)
names(telephone)[names(telephone) == "country.name"] <- "country"
telephone_source <- telephone
telephone$country <- sub("^Cura.*", "Curacao", telephone$country)
aliases <- c(
  "Diego Garcia" = "British Indian Ocean Territory",
  "Greenland (Denmark)" = "Greenland",
  "Somali Democratic Republic" = "Somalia"
)
i <- telephone$country %in% names(aliases)
telephone$country[i] <- aliases[telephone$country[i]]

# Keep one code per country and split the shared Mayotte/Reunion entry.
telephone <- subset(
  telephone,
  !country %in%
    c(
      "French Departments and Territories in the Indian Ocean",
      "Australian External Territories"
    ) &
    !(country == "Saint Helena, Ascension and Tristan da Cunha" &
      telephone == 247) &
    !(country == "Vatican City State" & telephone == 379)
)
telephone <- rbind(
  telephone,
  data.frame(country = c("Mayotte", "Reunion"), telephone = 262)
)
