# Compare with a saved data directory or another checkout. Different versions
# of R and compression libraries may encode identical data differently.
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) {
  stop("Usage: Rscript scripts/check-dictionary.R <reference-root>")
}
reference <- args[1]
read_table <- function(path) {
  if (endsWith(path, ".rda")) {
    env <- new.env(parent = emptyenv())
    name <- load(path, envir = env)
    stopifnot(length(name) == 1L, name == basename(sub("[.]rda$", "", path)))
    return(env[[name]])
  }
  con <- if (endsWith(path, ".gz")) gzfile(path, "rt") else file(path, "rt")
  on.exit(close(con))
  readLines(con, encoding = "UTF-8")
}

tables <- c("codelist", "codelist_panel", "countryname_dict", "cldr_examples")
paths <- c(
  file.path("r/data", paste0(tables, ".rda")),
  file.path("python/countrycode/data", paste0(tables, ".csv.gz")),
  file.path(
    "dictionary",
    paste0(c("codelist", "codelist_panel"), "_without_cldr.csv")
  )
)
for (path in paths) {
  before <- read_table(file.path(reference, path))
  after <- read_table(path)
  if (!identical(before, after)) {
    stop("Dictionary differs from reference: ", path)
  }
  message("Matched ", path)
}
