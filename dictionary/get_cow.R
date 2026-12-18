source("dictionary/utilities.R")

# CoW State System Membership v2024 includes both names and codes.
# https://correlatesofwar.org/data-sets/state-system-membership/
archive <- tempfile(fileext = ".zip")
download.file(
  "https://correlatesofwar.org/wp-content/uploads/System2024.zip",
  archive,
  mode = "wb"
)
x <- read.csv(unz(archive, "System2024/system2024.csv"), na.strings = "")
unlink(archive)
out <- data.frame(
  country = x$statenme,
  cowc = x$stateabb,
  cown = x$ccode,
  cow.name = x$statenme,
  year = x$year
)
# Germany and West Germany overlap in 1990.
out <- unique(subset(out, year != 1990 | cowc != "GFR"))
stopifnot(max(out$year) == 2024, !anyDuplicated(out[c("cown", "year")]))
write_codes(out, "dictionary/data_cow.csv")
