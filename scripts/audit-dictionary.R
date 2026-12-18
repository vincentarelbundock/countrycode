# Review dictionary changes without treating differences as test failures.
source("r/R/countrycode.R")
args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) <= 1L)
reference <- if (length(args)) args[1] else "HEAD"
output <- "build/dictionary-audit"
dir.create(output, recursive = TRUE, showWarnings = FALSE)

read_snapshot <- function(root) {
  read_data <- function(name) {
    path <- file.path("r/data", paste0(name, ".rda"))
    if (root == "HEAD") {
      tmp <- tempfile()
      on.exit(unlink(tmp))
      stopifnot(
        system2("git", c("show", paste0("HEAD:", path)), stdout = tmp) == 0
      )
      path <- tmp
    } else {
      path <- file.path(root, path)
    }
    env <- new.env()
    load(path, envir = env)
    as.data.frame(env[[name]])
  }
  list(
    countries = read_data("codelist"),
    panel = read_data("codelist_panel"),
    aliases = read_data("countryname_dict")
  )
}
before <- read_snapshot(reference)
after <- read_snapshot(".")
report <- function(name, data) {
  write.csv(
    data,
    file.path(output, paste0(name, ".csv")),
    row.names = FALSE,
    na = "",
    fileEncoding = "UTF-8"
  )
  message(name, " (", nrow(data), ")")
}
identity_key <- function(data) {
  ifelse(is.na(data$iso3c), data$country.name.en, data$iso3c)
}
row_key <- function(data) {
  key <- identity_key(data)
  if ("year" %in% names(data)) {
    key <- paste(key, data$year)
  }
  stopifnot(!anyNA(key), !anyDuplicated(key))
  key
}
compare_tables <- function(name) {
  old <- before[[name]]
  new <- after[[name]]
  x <- row_key(old)
  y <- row_key(new)
  ids <- union(x, y)
  status <- function(keys, a, b) {
    ifelse(!keys %in% a, "added", ifelse(!keys %in% b, "removed", "retained"))
  }
  rows <- data.frame(
    key = ids,
    change = status(ids, x, y),
    before = old$country.name.en[match(ids, x)],
    after = new$country.name.en[match(ids, y)]
  )
  report(
    paste0(name, "-rows"),
    subset(rows, change != "retained" | before != after)
  )
  fields <- union(names(old), names(new))
  missing_counts <- function(data) {
    vapply(data, function(z) sum(is.na(z)), integer(1))[fields]
  }
  columns <- data.frame(
    field = fields,
    change = status(fields, names(old), names(new)),
    missing_before = missing_counts(old),
    missing_after = missing_counts(new),
    row.names = NULL
  )
  report(
    paste0(name, "-columns"),
    subset(columns, change != "retained" | missing_before != missing_after)
  )
  shared <- intersect(x, y)
  a <- match(shared, x)
  b <- match(shared, y)
  changes <- lapply(intersect(names(old), names(new)), function(field) {
    left <- old[[field]][a]
    right <- new[[field]][b]
    i <- which(is.na(left) != is.na(right) | left != right)
    data.frame(
      key = shared[i],
      field = rep(field, length(i)),
      before = as.character(left[i]),
      after = as.character(right[i])
    )
  })
  report(paste0(name, "-values"), do.call(rbind, changes))
}
compare_tables("countries")
compare_tables("panel")

# Replay both sets of exact inputs with the same matcher to isolate data changes.
inputs <- union(before$aliases$country.name.alt, after$aliases$country.name.alt)
lookup <- function(snapshot) {
  aliases <- snapshot$aliases
  countries <- snapshot$countries
  result <- aliases$country.name.en[match(inputs, aliases$country.name.alt)]
  fallback <- is.na(result)
  if (any(fallback)) {
    result[fallback] <- countrycode(
      inputs[fallback],
      "country.name.en.regex",
      "country.name.en",
      custom_dict = countries,
      origin_regex = TRUE,
      warn = FALSE
    )
  }
  key <- identity_key(countries)[match(result, countries$country.name.en)]
  stopifnot(identical(is.na(key), is.na(result)))
  data.frame(result, key, exact = !fallback)
}
a <- lookup(before)
b <- lookup(after)
change <- rep("same country", length(inputs))
change[which(a$key != b$key)] <- "changed country"
change[is.na(a$key)] <- "newly recognized"
change[is.na(b$key)] <- "lost recognition"
aliases <- data.frame(
  input = inputs,
  change,
  before = a$result,
  after = b$result,
  exact_before = a$exact,
  exact_after = b$exact
)
aliases <- subset(
  aliases,
  change != "same country" | before != after | exact_before != exact_after
)
report("aliases", aliases)
print(table(
  aliases$change,
  aliases$exact_after,
  dnn = c("Recognition", "Exact after")
))
message("Reference: ", reference, ". Reports: ", output)
