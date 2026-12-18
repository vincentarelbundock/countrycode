decision_columns <- c(
  "origin",
  "destination",
  "date",
  "input",
  "entity",
  "output",
  "method",
  "lossy",
  "reason",
  "override"
)

decision_key <- function(input, date) paste0(date, ":", input)

read_edits <- function(path, origin, destinations, keys, table) {
  data <- utils::read.csv(
    path,
    colClasses = "character",
    check.names = FALSE,
    na.strings = NULL,
    fileEncoding = "UTF-8",
    fill = FALSE
  )
  if (!identical(sort(names(data)), sort(decision_columns))) {
    stop("Invalid decision CSV columns")
  }
  if (any(data$origin != origin | !data$destination %in% destinations)) {
    stop("Incompatible decision CSV schemes")
  }
  data <- data[data$method != "missing_input" & data$date != "<NA>", ]
  precision <- unique(nchar(keys[keys != "<NA>"]))
  if (length(precision) && any(nchar(data$date) != precision)) {
    stop("Incompatible date precision")
  }
  dates <- data$date[nzchar(data$date)]
  years <- grepl("^[0-9]{4}$", dates)
  if (
    any(startsWith(dates, "0000")) ||
      !all(grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", dates[!years])) ||
      anyNA(as.Date(dates[!years], format = "%Y-%m-%d"))
  ) {
    stop("Invalid decision date")
  }
  numeric_code <- function(x) {
    if (!all(grepl("^(0|[1-9][0-9]*)$", x))) stop("Invalid numeric code")
  }
  if (is.numeric(table[[origin]])) {
    numeric_code(data$input)
  }
  if (anyDuplicated(data[c("destination", "date", "input")])) {
    stop("Duplicate decision CSV key")
  }
  for (field in unique(data$destination)) {
    if (is.numeric(table[[field]])) {
      x <- data$override[data$destination == field]
      numeric_code(x[!x %in% c("", "<NA>")])
    }
  }
  data$key <- decision_key(data$input, data$date)
  split(data, data$destination)
}

decision_rows <- function(
  source,
  origin,
  field,
  keys,
  result,
  pos,
  edit,
  table,
  idx,
  exact,
  strict
) {
  missing <- is.na(source) | keys == "<NA>"
  i <- which(
    !duplicated(data.frame(
      input = as.character(source),
      date = keys,
      missing,
      stringsAsFactors = FALSE
    ))
  )
  j <- pos[i]
  rows <- result$row[j]
  out <- result$value[j]
  method <- result$method[j]
  reason <- result$reason[j]
  method[missing[i]] <- "missing_input"
  reason[missing[i]] <- "Missing input"
  reason[keys[i] == "<NA>"] <- "Missing date"
  loss <- rep(NA, length(i))
  ok <- !is.na(out)
  if (field == "country.name.en") {
    loss[ok] <- FALSE
  } else if (field %in% exact && !grepl("^country[.]", field)) {
    reverse <- decode_inputs(
      normalize_codes(out[ok], field),
      keys[i][ok],
      field,
      table,
      strict,
      idx
    )$row
    loss[ok] <- is.na(reverse) | reverse != rows[ok]
  }
  loss[method == "reconcile"] <- TRUE
  data.frame(
    origin = rep(origin, length(i)),
    destination = rep(field, length(i)),
    date = keys[i],
    input = as.character(source[i]),
    entity = static_column(table, "country.name.en", idx, TRUE)[rows],
    output = as.character(out),
    method,
    lossy = loss,
    reason,
    override = edit[i],
    stringsAsFactors = FALSE
  )
}
