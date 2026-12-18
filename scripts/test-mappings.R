# Offline integration test. All changes and staged outputs stay in a temporary copy.
root <- getwd()
work <- tempfile()
dir.create(work)
stopifnot(all(file.copy(
  c("dictionary", "scripts", "r", "python/countrycode"),
  work,
  recursive = TRUE
)))
setwd(work)
dir.create("python")
stopifnot(file.rename("countrycode", "python/countrycode"))
source("scripts/build-dictionary.R")
source("r/R/directed.R")
failed <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")
append_rule <- function(file, line) {
  cat(
    line,
    "\n",
    file = paste0("dictionary/mappings/", file, ".csv"),
    sep = "",
    append = TRUE
  )
}
stopifnot(failed(bounds("1980-13")), failed(bounds("1981-02-29")))
original <- readLines("dictionary/mappings/entities.csv")
writeLines(
  c(original[1], rev(original[-1])),
  "dictionary/mappings/entities.csv"
)
compile_mappings(cs, raw, stage)
stopifnot(identical(
  readLines(gzfile(file.path(
    stage,
    "python/countrycode/data/_directed.csv.gz"
  ))),
  readLines(gzfile("python/countrycode/data/_directed.csv.gz"))
))

# A source-only entry cannot disappear in a public join.
raw$ioc <- rbind(raw$ioc, data.frame(country = "Test Islands", ioc = "ZZZ"))
stopifnot(failed(compile_mappings(cs, raw, stage)))
append_rule("entities", "XTST,Test Islands,countrycode,,,Integration test")
append_rule("source_entities", "ioc,Test Islands,Test Islands,XTST")
append_rule("codes", "CAN,iso3c,OLD,TRUE,FALSE,iso,Input alias,add,,,,")
policy <- mapping("decisions")
i <- policy$ccid == "XPRU" & policy$destination %in% c("p4n", "p4c")
policy$action[i] <- "share"
policy$target_ccid[i] <- "DEU"
policy$action[
  policy$ccid == "SUHH" & policy$destination == "iso3c"
] <- "missing"
policy$target_ccid[policy$action == "missing"] <- ""
write_codes(policy, "dictionary/mappings/decisions.csv")
compile_mappings(cs, raw, stage)
load(file.path(stage, "r/R/sysdata.rda"))
idx <- mapping_index(cs)
lookup <- function(input, origin, dest) {
  rows <- static_rows(input, origin, cs, idx)
  static_column(cs, dest, idx, FALSE)[rows]
}
prussia <- which(cs$country.name.en == "Prussia")
stopifnot(
  lookup("ZZZ", "ioc", "country.name.en") == "Test Islands",
  is.na(lookup("ZZZ", "ioc", "iso3c")),
  lookup("OLD", "iso3c", "iso3c") == "CAN",
  is.na(lookup("USR", "p4c", "iso3c")),
  lookup("RUS", "iso3c", "country.name.en") == "Russia",
  static_column(cs, "p4c", idx, TRUE)[prussia] == "GMY",
  static_column(cs, "p4n", idx, TRUE)[prussia] == 255,
  lookup("GMY", "p4c", "country.name.en") == "Germany",
  lookup(255, "p4n", "country.name.en") == "Germany"
)
append_rule("codes", "USA,iso3c,OLD,TRUE,FALSE,iso,Conflicting alias,add,,,,")
stopifnot(failed(compile_mappings(cs, raw, stage)))
setwd(root)
message("Directed build checks passed")
