tmp <- unique(read.csv(
  "custom-dictionaries/data_us_states.csv",
  stringsAsFactors = FALSE
))
tmp <- tmp[c("state", "abbreviation", "state.regex")]
names(tmp) <- c("state.name", "state.abb", "state.regex")
attr(tmp, "origin_regex") <- "state.regex"
attr(tmp, "valid_origin") <- names(tmp)
saveRDS(tmp, "custom-dictionaries/data_us_states.rds")
