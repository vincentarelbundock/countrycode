source("dictionary/utilities.R")

tmp <- tempfile(fileext = ".xls")
download.file(
  url = "http://www.worldvaluessurvey.org/wvsdc/CO00001/F00003843_WVS_EVS_Integrated_Dictionary_Codebook_v_2014_09_22.xls",
  destfile = tmp,
  mode = "wb",
  headers = c(
    "User-Agent" = "curl",
    Referer = "http://www.worldvaluessurvey.org/AJDocumentationSmpl.jsp"
  )
)
wvs <- readxl::read_excel(tmp, sheet = "Codebook", skip = 3)
unlink(tmp)
bad <- c(
  "East Germany",
  "West Germany",
  "SrpSka Republic",
  "Bosnia",
  "Cyprus (T)",
  "Tambov",
  "Moscow",
  "Basque Country",
  "Andalusia",
  "Galicia",
  "North Ireland",
  "Valencia",
  "Serbian Bosnia",
  "Missing; Unknown",
  "Not asked in survey",
  "Not applicable",
  "No answer",
  "Don't know"
)

cntrytxt <- wvs$CATEGORIES[grepl('^S003$', wvs$VARIABLE)]

wvs <- read.table(
  text = cntrytxt,
  sep = ":",
  quote = "",
  comment.char = "",
  col.names = c("wvs", "country")
)
write_codes(subset(wvs, !country %in% bad), "dictionary/data_wvs.csv")
