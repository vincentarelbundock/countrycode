source("dictionary/refresh.R")

clean_string <- function(x) {
  x <- sub("\\[.*|\\(.*", "", x)
  trimws(gsub("’", "'", x, fixed = TRUE), whitespace = "[\\h\\v]")
}

ambiguous <- c(
  'the Holy Land',
  'Nigeri',
  'Virgin Islands',
  'Виргин аралдары',
  'Виргинийн гӀайренаш',
  'Виргинские о-ва',
  "ﻞﺗﻮﻧی",
  'Iberia',
  'Indien',
  'Thule',
  'Micronesia',
  'Saint Martin'
)
ambiguous <- clean_string(ambiguous)

if (!exists("stage", inherits = FALSE)) {
  stage <- "."
}
load(file.path(stage, "r/data/codelist.rda"))
x <- as.data.frame(codelist)
columns <- grep("name", names(x), value = TRUE)
columns <- columns[!grepl("region|regex|^country.name.en$", columns)]
# Visit countries first, then translations. The first match breaks ties.
country <- clean_string(x$country.name.en)
keep <- !country %in% c("Micronesia", "Saint Martin")
dat <- data.frame(
  countryname = rep(
    countrycode(
      country[keep],
      "country.name.en.regex",
      "country.name.en",
      origin_regex = TRUE,
      custom_dict = x,
      warn = FALSE
    ),
    each = length(columns)
  ),
  alternative = clean_string(as.vector(t(as.matrix(x[keep, columns]))))
)
dat <- subset(
  dat,
  !is.na(countryname) &
    nchar(alternative) > 4 &
    !alternative %in% ambiguous &
    !countryname %in% ambiguous &
    !duplicated(alternative) &
    !(countryname == "North Korea" & alternative %in% c("Corée", "Korea")) &
    !(countryname == "Serbia" &
      alternative %in% c("Serbia and Montenegro", "Yugoslavia")) &
    !(countryname == "United States" & alternative == "Columbia") &
    !(countryname == "Germany" & alternative == "German Democratic Republic") &
    !(countryname == "Guinea-Bissau" & alternative == "Guinea")
)

# Include both "and" and "&" spellings.
other <- dat
other$alternative <- sub(" and ", " & ", dat$alternative, fixed = TRUE)
dat <- unique(rbind(dat, other))
countryname_dict <- dat[
  order(dat$countryname, dat$alternative, method = "radix"),
]
names(countryname_dict) <- c("country.name.en", "country.name.alt")
rownames(countryname_dict) <- NULL
save(
  countryname_dict,
  file = file.path(stage, "r/data/countryname_dict.rda"),
  compress = "xz",
  version = 2
)
