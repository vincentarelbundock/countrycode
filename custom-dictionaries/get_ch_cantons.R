tmp <- unique(read.csv(
  "custom-dictionaries/data_ch_cantons.csv",
  stringsAsFactors = FALSE
))
names(tmp)[names(tmp) == "abbreviation"] <- "canton.abb"
attr(tmp, "origin_regex") <- "canton.name.regex"
attr(tmp, "valid_origin") <- names(tmp)
saveRDS(tmp, "custom-dictionaries/data_ch_cantons.rds")
