source("dictionary/utilities.R")

get_file <- function(web) {
  tmp <- tempfile()
  download.file(web, tmp, quiet = TRUE, mode = 'wb')
  out <- read.csv(tmp)
  names(out) <- tolower(names(out))
  unlink(tmp)
  return(out)
}

codes <- get_file(
  'https://correlatesofwar.org/wp-content/uploads/COW-country-codes.csv'
)
panel <- get_file(
  'https://correlatesofwar.org/wp-content/uploads/system2016.csv'
)

x <- merge(codes, panel, by = c("ccode", "stateabb"), all = TRUE, sort = FALSE)
out <- with(
  x,
  data.frame(
    country = statenme,
    cowc = stateabb,
    cown = ccode,
    cow.name = statenme,
    year
  )
)
# Germany and West Germany overlap in 1990.
out <- subset(out, year != 1990 | cowc != "GFR")
write_codes(unique(out), "dictionary/data_cow.csv")
