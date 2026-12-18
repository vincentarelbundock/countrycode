# One package per R process. Never resolve countrycode from the user's library.
args <- commandArgs(TRUE)
library(countrycode, lib.loc = args[1])
legacy <- args[2] == "legacy"
if (legacy) {
  stopifnot("mode" %in% names(formals(countrycode)))
}

run_case <- function(case) {
  missing <- if (case$numeric) NA_real_ else NA_character_
  x <- vapply(case$values, function(v) if (is.null(v)) missing else v, missing)
  if (case$shape == "factor") {
    x <- factor(x)
  }
  params <- list(
    sourcevar = x,
    origin = case$origin,
    destination = unlist(case$dest),
    warn = case$warn
  )
  if (legacy) {
    params$mode <- "legacy"
  }
  if (case$nomatch == "keep") {
    params["nomatch"] <- list(NULL)
  }
  if (case$nomatch == "replace") {
    params$nomatch <- case$replacement
  }
  if (!is.null(case$override)) {
    params$custom_match <- unlist(case$override)
  }
  if (!is.null(case$regex)) {
    params$origin_regex <- case$regex
  }
  captured <- new.env(parent = emptyenv())
  captured$messages <- character()
  result <- tryCatch(
    withCallingHandlers(
      {
        out <- do.call(countrycode, params)
        list(
          type = typeof(out),
          class = class(out),
          values = I(as.vector(out)),
          names = names(out)
        )
      },
      warning = function(w) {
        captured$messages <- c(captured$messages, conditionMessage(w))
        invokeRestart("muffleWarning")
      }
    ),
    error = function(e) list(error = class(e)[1], message = conditionMessage(e))
  )
  result$warnings <- I(captured$messages)
  result
}

cases <- jsonlite::read_json(args[3], simplifyVector = FALSE)
jsonlite::write_json(
  lapply(cases, run_case),
  args[4],
  auto_unbox = TRUE,
  na = "null",
  null = "null",
  digits = NA
)
