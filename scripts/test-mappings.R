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
append_mapping <- function(file, ...) {
  rows <- mapping(file)
  fields <- list(...)
  stopifnot(all(names(fields) %in% names(rows)))
  row <- rows[1, ]
  row[] <- ""
  row[names(fields)] <- fields
  write_codes(rbind(rows, row), paste0("dictionary/mappings/", file, ".csv"))
}
add_code <- function(
  ccid,
  scheme,
  code,
  source,
  reason,
  decode = TRUE,
  encode = TRUE,
  action = "add",
  ...
) {
  append_mapping(
    "rules",
    action = action,
    ccid = ccid,
    scheme = scheme,
    code = code,
    source = source,
    reason = reason,
    decode = as.character(decode),
    encode = as.character(encode),
    ...
  )
}
add_policy <- function(ccid, scheme, action, target_ccid, reason, ...) {
  append_mapping(
    "rules",
    action = action,
    ccid = ccid,
    scheme = scheme,
    target_ccid = target_ccid,
    reason = reason,
    reference = "#394",
    ...
  )
}
rule_path <- "dictionary/mappings/rules.csv"
rules <- mapping("rules")
stopifnot(
  failed(validate_rules(transform(rules, action = "typo"))),
  failed(validate_rules(transform(rules, source = ""))),
  failed(validate_rules(transform(rules, target_ccid = "CAN")))
)
entities <- mapping("entities")
invalid <- entities
invalid$end[1] <- "1999"
write_codes(invalid, "dictionary/mappings/entities.csv")
stopifnot(failed(mapping("entities")))
write_codes(entities, "dictionary/mappings/entities.csv")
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
append_mapping(
  "entities",
  ccid = "XTST",
  label = "Test Islands",
  source = "countrycode",
  note = "Integration test"
)
append_mapping(
  "sources",
  source = "ioc",
  source_key = "Test Islands",
  label = "Test Islands",
  ccid = "XTST"
)
add_code("CAN", "iso3c", "OLD", "iso", "Input alias", encode = FALSE)
rules <- mapping("rules")
i <- rules$ccid == "XPRU" & rules$scheme %in% c("p4n", "p4c")
rules$action[i] <- "share"
rules$target_ccid[i] <- "DEU"
rules$action[rules$ccid == "SUHH" & rules$scheme == "iso3c"] <- "missing"
rules$target_ccid[rules$action == "missing"] <- ""
write_codes(rules, rule_path)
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
add_code(
  "CAN",
  "ioc",
  "TST",
  "ioc",
  "Direct",
  decode = FALSE,
  scope = "period",
  start = "1980-01-01",
  end = "1982-12-31"
)
add_code(
  "USA",
  "ioc",
  "TST",
  "ioc",
  "Target",
  scope = "period",
  start = "1981-01-01",
  end = "1984-12-31"
)
add_policy(
  "CAN",
  "ioc",
  "share",
  "USA",
  "Shared target",
  scope = "period",
  start = "1980-01-01",
  end = "1984-12-31"
)
add_policy(
  "MEX",
  "ioc",
  "reconcile",
  "USA",
  "Legacy target",
  scope = "period",
  start = "1981-01-01",
  end = "1984-12-31"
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
add_code("XTST", "iso3c", "CAN", "iso", "Private code")
add_policy("XTST", "iso3c", "share", "CAN", "Confirm private value")
add_policy("XTST", "ioc", "missing", "", "Block private value")
add_code(
  "CAN",
  "iso2c",
  "US",
  "iso",
  "Swap CA",
  action = "replace",
  expected_source = "iso",
  expected_code = "CA",
  expected_decode = "TRUE",
  expected_encode = "TRUE"
)
add_code(
  "USA",
  "iso2c",
  "CA",
  "iso",
  "Swap US",
  action = "replace",
  expected_source = "iso",
  expected_code = "US",
  expected_decode = "TRUE",
  expected_encode = "TRUE"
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
overlap <- mapping("rules")
overlap$end[overlap$reason == "Direct"] <- "1980-12-31"
write_codes(overlap, rule_path)
failure <- try(compile_mappings(cs, raw, stage), silent = TRUE)
stopifnot(
  inherits(failure, "try-error"),
  grepl("Conflicting dated policy", failure)
)
write_codes(rules, rule_path)
add_code("USA", "iso3c", "OLD", "iso", "Conflicting alias", encode = FALSE)
stopifnot(failed(compile_mappings(cs, raw, stage)))
setwd(root)
message("Directed build checks passed")
