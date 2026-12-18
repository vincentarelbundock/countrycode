args <- commandArgs(TRUE)
library(countrycode, lib.loc = args[1])
tmp <- args[2]
baseline <- args[3] == "baseline"
origins <- readLines(file.path(tmp, "origins.txt"))
stopifnot(length(origins) == 32L, all(origins %in% names(codelist)))

convert <- function(x, origin, dest) {
  messages <- character()
  values <- withCallingHandlers(
    countrycode(x, origin, dest),
    warning = function(w) {
      messages <<- c(messages, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  list(values = values, warnings = messages)
}

count <- 0
for (origin in origins) {
  x <- c(na.omit(codelist[[origin]]), NA)
  path <- file.path(tmp, paste0(origin, ".rds"))
  results <- lapply(names(codelist), function(dest) convert(x, origin, dest))
  names(results) <- names(codelist)
  if (baseline) {
    saveRDS(results, path, compress = FALSE)
  } else {
    expected <- readRDS(path)
    stopifnot(identical(names(results), names(expected)))
    for (dest in names(results)) {
      if (!identical(results[[dest]], expected[[dest]])) {
        stop("R regression: ", origin, " -> ", dest)
      }
    }
  }
  count <- count + length(x) * length(results)
}
message(
  "R: ",
  format(count, big.mark = ",", scientific = FALSE),
  " comparisons"
)
