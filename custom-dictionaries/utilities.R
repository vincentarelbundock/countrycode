source("dictionary/utilities.R")

# The first column identifies the country. Other columns map source headers
# to the public names in the custom dictionary.
build_custom <- function(name, columns) {
  path <- file.path("custom-dictionaries", paste0("data_", name))
  data <- unique(read.csv(paste0(path, ".csv"), stringsAsFactors = FALSE))
  data <- data[unname(columns)]
  names(data) <- names(columns)
  data$country.name.en.regex <- CountryToRegex(data$country.name)
  data <- data[c("country.name", "country.name.en.regex", names(columns)[-1])]
  attr(data, "origin_regex") <- "country.name.en.regex"
  attr(data, "valid_origin") <- "country.name.en.regex"
  saveRDS(data, paste0(path, ".rds"))
}
