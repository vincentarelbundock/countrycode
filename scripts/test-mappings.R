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
for (path in list.files("dictionary/mappings", full.names = TRUE)) {
  # Renaming private extension keys must not change shipped records.
  data <- readLines(path)
  writeLines(gsub("XGCL", "XZQQ", data, fixed = TRUE), path)
}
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
bad <- function(start, end) {
  data.frame(
    kind = "period",
    id = 1:2,
    scheme = "ioc",
    method = "direct",
    code = "ZZZ",
    start = start,
    end = end,
    stringsAsFactors = FALSE
  )
}
stopifnot(failed(verify_indexes(
  bad(c("1980-07-15", "1982-03-15"), c("1982-03", "1983")),
  cs,
  "ioc"
)))
verify_indexes(
  bad(c("1980-07-15", "1982-04-01"), c("1982-03", "1983")),
  cs,
  "ioc"
)
# Audit the same dated conversions a user would obtain. Fixtures for a
# direct assignment with partial target coverage and a legacy-only policy.
codes <- mapping("codes")
codes$scope <- "static"
codes$start <- ""
codes$end <- ""
write_codes(codes, "dictionary/mappings/codes.csv")
append_rule(
  "codes",
  "CAN,ioc,TST,FALSE,TRUE,ioc,Direct,add,,,,,period,1980-01-01,1982-12-31"
)
append_rule(
  "codes",
  "USA,ioc,TST,TRUE,TRUE,ioc,Target,add,,,,,period,1981-01-01,1984-12-31"
)
policy$scope <- "static"
policy$start <- ""
policy$end <- ""
write_codes(policy, "dictionary/mappings/decisions.csv")
append_rule(
  "decisions",
  "CAN,ioc,share,USA,Shared target,#394,period,1980-01-01,1984-12-31"
)
append_rule(
  "decisions",
  "MEX,ioc,reconcile,USA,Legacy target,#394,period,1981-01-01,1984-12-31"
)
compile_mappings(cs, raw, stage)
audit <- read.csv(
  file.path(stage, "decisions.csv"),
  colClasses = "character",
  na.strings = NULL
)
shared <- audit[audit$kind == "policy" & audit$ccid == "CAN", ]
borrow <- audit[audit$kind == "policy" & audit$ccid == "MEX", ]
soviet <- audit[
  audit$destination == "cowc" & audit$kind == "annual" & audit$ccid == "SUHH",
]
stopifnot(
  nrow(soviet) > 0,
  all(soviet$reverse == "SUHH"),
  all(soviet$lossy == "FALSE"),
  nrow(shared) >= 2,
  all(shared$legacy == "TST"),
  all(shared$strict == "TST"),
  shared$start[1] == "1980-01-01",
  shared$end[1] == "1980-12-31",
  shared$reverse[1] == "",
  all(shared$reverse[-1] == "USA"),
  nrow(borrow) > 0,
  all(borrow$legacy == "TST"),
  all(borrow$strict == ""),
  all(borrow$reverse == "USA"),
  all(borrow$lossy == "TRUE")
)
# Static corrections replace the direct encoder, retaining the evidence.
append_rule(
  "codes",
  "XTST,iso3c,CAN,TRUE,TRUE,iso,Private code,add,,,,,static,,"
)
append_rule(
  "decisions",
  "XTST,iso3c,share,CAN,Confirm private value,#394,static,,"
)
append_rule("decisions", "XTST,ioc,missing,,Block private value,#394,static,,")
append_rule(
  "codes",
  "CAN,iso2c,US,TRUE,TRUE,iso,Swap CA,replace,iso,CA,TRUE,TRUE,static,,"
)
append_rule(
  "codes",
  "USA,iso2c,CA,TRUE,TRUE,iso,Swap US,replace,iso,US,TRUE,TRUE,static,,"
)
compile_mappings(cs, raw, stage)
source("r/R/directed.R")
load(file.path(stage, "r/R/sysdata.rda"))
idx <- mapping_index(cs)
islands <- idx$encode$country.name.en$id[
  idx$encode$country.name.en$code == "Test Islands"
]
stopifnot(
  length(islands) == 1L,
  lookup("US", "iso2c", "iso3c") == "CAN",
  lookup("CA", "iso2c", "iso3c") == "USA",
  lookup("CAN", "iso3c", "country.name.en") == "Canada",
  static_column(cs, "iso3c", idx, TRUE)[islands] == "CAN",
  is.na(lookup("ZZZ", "ioc", "country.name.en")),
  is.na(static_column(cs, "ioc", idx, FALSE)[islands]),
  any(grepl("suppressed_encode", readLines(file.path(stage, "exceptions.csv"))))
)
# Same code, but entirely disjoint evidence inside one policy window.
overlap <- mapping("codes")
overlap$end[overlap$reason == "Direct"] <- "1980-12-31"
write_codes(overlap, "dictionary/mappings/codes.csv")
failure <- try(compile_mappings(cs, raw, stage), silent = TRUE)
stopifnot(
  inherits(failure, "try-error"),
  grepl("Conflicting dated policy", failure)
)
write_codes(codes, "dictionary/mappings/codes.csv")
write_codes(policy, "dictionary/mappings/decisions.csv")
append_rule(
  "codes",
  "USA,iso3c,OLD,TRUE,FALSE,iso,Conflicting alias,add,,,,,static,,"
)
stopifnot(failed(compile_mappings(cs, raw, stage)))
setwd(root)
message("Directed build checks passed")
