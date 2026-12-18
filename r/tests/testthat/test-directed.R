fixtures <- read_shared_fixture("directed-mappings.yaml")
test_that("directed conversions agree with shared cases in both modes", {
  for (policy in c("legacy", "strict")) {
    for (z in fixtures$static) {
      value <- countrycode(
        z[[1]],
        z[[2]],
        unlist(z[[3]]),
        mode = policy,
        warn = FALSE
      )
      expected <- z[[if (policy == "legacy") 4 else 5]]
      if (is.null(expected)) {
        expect_true(is.na(value))
      } else {
        expect_equal(value, expected)
      }
    }
    for (z in fixtures$annual) {
      value <- countrycode(
        z[[2]],
        z[[3]],
        z[[4]],
        date = z[[1]],
        mode = policy,
        warn = FALSE
      )
      if (is.null(z[[5]])) {
        expect_true(is.na(value))
      } else {
        expect_equal(value, z[[5]])
      }
    }
  }
  expect_identical(countryname("USSR", "p4c"), "USR")
  expect_error(countrycode("CAN", "iso3c", "ccid"))
  expect_error(countrycode("CAN", "ccid", "iso3c"))
})

test_that("date precision, positions and source boundaries", {
  years <- c(1980, 2000, 1980, NA)
  expect_equal(
    countrycode(rep("RUS", 4), "cowc", "p4c", date = years, warn = FALSE),
    c("USR", "RUS", "USR", NA)
  )
  expect_equal(
    countrycode(
      c("GDR", "GDR"),
      "gwc",
      "gwn",
      date = as.Date(c("1990-10-02", "1990-10-03")),
      warn = FALSE
    ),
    c(265, NA)
  )
  expect_true(is.na(countrycode(
    "RUS",
    "cowc",
    "p4c",
    date = as.Date("1980-07-01"),
    warn = FALSE
  )))
  for (d in list(TRUE, 1980.5, 0, 10000, "1990", Sys.time(), 1:2)) {
    expect_error(countrycode("GDR", "gwc", "gwn", date = d))
  }
  expect_error(countrycode("GDR", "gwc", "gwn", mode = "bad"))
  expect_error(countrycode(
    "GDR",
    "gwc",
    "gwn",
    mode = "strict",
    origin_regex = TRUE
  ))
  expect_error(countrycode(
    "GDR",
    "gwc",
    "gwn",
    date = 1990,
    custom_dict = codelist
  ))
})

test_that("annual winner counts distinct days and retains uncertainty", {
  resolve <- function(year, start, end, value) {
    days <- window_days(as.character(year))
    d <- data.frame(
      first = days[start],
      last = days[end],
      late = days[start],
      early = days[end],
      value = value,
      kind = "period",
      stringsAsFactors = FALSE
    )
    day_winner(d, as.character(year), days)
  }
  expect_equal(resolve(1980, c(1, 183), c(182, 366), c("A", "B"))$value, "B")
  expect_true(resolve(1980, c(1, 184), c(183, 366), c("A", "B"))$ambiguous)
  expect_equal(
    resolve(
      1981,
      c(1, 71, 191, 291, 71),
      c(70, 190, 290, 360, 190),
      c("A", "B", "C", "A", "B")
    )$value,
    "A"
  )
  days <- window_days("1982")
  d <- data.frame(
    first = 0,
    late = 0,
    early = days[60],
    last = days[90],
    value = "A",
    kind = "period",
    stringsAsFactors = FALSE
  )
  expect_true(day_winner(d, "1982-03-15", days[74])$ambiguous)
  expect_equal(day_winner(d, "1982-02-01", days[32])$value, "A")
  expect_null(day_winner(d, "1982-04-01", days[91])$value)
})

test_that("decision files preserve inputs, methods and per-date overrides", {
  f <- tempfile()
  x <- c("USSR", "Russia", "USSR", "Unknown, \"X\"", "", NA_character_)
  out <- countrycode(
    x,
    "country.name",
    c("iso3c", "p4c"),
    decisions = f,
    warn = FALSE
  )
  rows <- read.csv(f, colClasses = "character", na.strings = NULL)
  expect_equal(nrow(rows), 10L)
  expect_false("ccid" %in% names(rows))
  expect_equal(rows$method[1], "reconcile")
  expect_equal(rows$lossy[1], "TRUE")
  expect_equal(
    countrycode(
      x,
      "country.name",
      c("iso3c", "p4c"),
      custom_match = f,
      warn = FALSE
    ),
    out
  )
  rows$override[1] <- "<NA>"
  rows$output[2] <- "BAD"
  write.csv(rows, f, row.names = FALSE)
  expect_equal(
    countrycode(
      x,
      "country.name",
      c("iso3c", "p4c"),
      custom_match = f,
      warn = FALSE
    )[1:2],
    c("USR", "RUS")
  )
  expect_error(countrycode(
    x,
    "country.name",
    "iso3c",
    custom_match = f,
    decisions = f
  ))
  years <- c(1980, 2000)
  countrycode(rep("RUS", 2), "cowc", "p4c", date = years, decisions = f)
  rows <- read.csv(f, colClasses = "character", na.strings = NULL)
  rows$override[1] <- "<NA>"
  write.csv(rows, f, row.names = FALSE)
  expect_silent(
    out <- countrycode(
      rep("RUS", 2),
      "cowc",
      "p4c",
      date = rev(years),
      custom_match = f
    )
  )
  expect_identical(out, c("RUS", NA_character_))
  expect_error(countrycode(
    "RUS",
    "cowc",
    "p4c",
    date = as.Date("1980-01-01"),
    custom_match = f
  ))
  write.csv(rbind(rows, rows), f, row.names = FALSE)
  expect_error(countrycode("RUS", "cowc", "p4c", date = 1980, custom_match = f))
})

test_that("scoped decisions compete only over origin days", {
  days <- window_days("1980")
  idx <- mapping_index(codelist)
  idx$times$iso3c <- data.frame(
    stringsAsFactors = FALSE,
    id = 2:3,
    kind = "timeless",
    method = "encode",
    code = c("A", "B"),
    first = NA_integer_,
    late = NA_integer_,
    early = NA_integer_,
    last = NA_integer_
  )
  idx$policy$iso3c <- data.frame(
    stringsAsFactors = FALSE,
    id = 1L,
    method = "share",
    code = c("2", "3"),
    first = days[c(1, 183)],
    late = days[c(1, 183)],
    early = days[c(182, 366)],
    last = days[c(182, 366)],
    reason = "test"
  )
  convert <- function(allowed) {
    decoded <- list(
      row = 1L,
      ambiguous = FALSE,
      eligible = list(list(allowed, allowed))
    )
    encode_values(decoded, "iso3c", "1980", codelist, TRUE, idx, TRUE)
  }
  expect_equal(convert(days)$value, "B")
  expect_equal(convert(days[1:182])$value, "A")
  expect_equal(convert(days)$method, "share")
  expect_true(convert(days[1:364])$ambiguous)
})

test_that("decision files track the reverse lookup at the same precision", {
  path <- tempfile()
  for (year in list(NULL, 1980)) {
    countrycode("USR", "p4c", "cowc", date = year, decisions = path)
    report <- read.csv(path, na.strings = NULL)
    expect_identical(report$lossy, is.null(year))
    expect_identical(report$entity, "Soviet Union")
  }
  countrycode(c("NA", "CA", NA), "iso2c", "iso3c", decisions = path)
  expect_equal(countrycode("NA", "iso2c", "iso3c", custom_match = path), "NAM")
})

test_that("historical names identify their original dated entity", {
  path <- tempfile()
  codes <- c("GCL", "GFR", "DRV", "RUS", "GFR", "DRV")
  years <- c(1825, 1960, 1960, 1980, 2000, 2000)
  for (mode in c("strict", "legacy")) {
    names <- countrycode(
      codes,
      "gwc",
      "country.name",
      date = years,
      mode = mode,
      decisions = path
    )
    expect_identical(
      names,
      c(
        "Gran Colombia",
        "West Germany",
        "North Vietnam",
        "Soviet Union",
        "Germany",
        "Vietnam"
      )
    )
    expect_identical(read.csv(path)$lossy, rep(FALSE, length(codes)))
    expect_identical(
      countrycode(names, "country.name", "gwc", date = years, mode = mode),
      codes
    )
  }
  expect_equal(
    countrycode(
      c("GFR", "GFR"),
      "gwc",
      "country.name",
      date = as.Date(c("1990-10-02", "1990-10-03"))
    ),
    c("West Germany", "Germany")
  )
  expect_true(is.na(countrycode(
    "RUS",
    "gwc",
    "country.name",
    date = as.Date("1991-06-01"),
    warn = FALSE
  )))
  expect_true(is.na(countrycode(
    "WRT",
    "gwc",
    "cowc",
    date = as.Date("1871-01-18"),
    warn = FALSE
  )))
})

test_that("numeric inputs can be corrected even when invalid as output codes", {
  path <- tempfile()
  x <- c(-1, 2.5, 2.5, 365)
  out <- countrycode(x, "cown", "iso3c", decisions = path, warn = FALSE)
  expect_equal(
    countrycode(x, "cown", "iso3c", custom_match = path, warn = FALSE),
    out
  )
  data <- read.csv(path, colClasses = "character", na.strings = NULL)
  data$override[1:2] <- c("CAN", "USA")
  write.csv(data, path, row.names = FALSE)
  expect_equal(
    countrycode(x, "cown", "iso3c", custom_match = path),
    c("CAN", "USA", "USA", "RUS")
  )
})

test_that("sharing keeps direct evidence in target gaps", {
  idx <- mapping_index(codelist)
  idx$times$ioc <- data.frame(
    id = 1:2,
    kind = "annual",
    method = "encode",
    code = "TST",
    first = c(1980, 1981),
    last = c(1980, 1982),
    stringsAsFactors = FALSE
  )
  idx$policy$ioc <- data.frame(
    id = 1L,
    method = "share",
    code = "2",
    first = NA_integer_,
    reason = "test",
    stringsAsFactors = FALSE
  )
  days <- window_days("1980")
  decoded <- list(
    row = 1L,
    ambiguous = FALSE,
    eligible = list(list(days, days))
  )
  for (strict in c(FALSE, TRUE)) {
    result <- encode_values(decoded, "ioc", "1980", codelist, strict, idx, TRUE)
    expect_identical(result$value, "TST")
    expect_identical(result$method, "direct")
  }
})

test_that("unified Yemen follows the final GW YPR day", {
  expect_equal(
    countrycode(
      c("YEM", "YEM"),
      "gwc",
      "country.name",
      date = as.Date(c("1990-05-21", "1990-05-22"))
    ),
    c("Yemen Arab Republic", "Yemen")
  )
})

test_that("CSV corrections suppress only the corresponding ambiguity", {
  path <- tempfile()
  x <- c("Canada Germany", "France China")
  countrycode(x, "country.name", "iso3c", decisions = path, warn = FALSE)
  data <- read.csv(path, colClasses = "character", na.strings = NULL)
  data$override[1] <- "CAN"
  write.csv(data, path, row.names = FALSE)
  messages <- new.env(parent = emptyenv())
  out <- withCallingHandlers(
    countrycode(x, "country.name", "iso3c", custom_match = path),
    warning = function(w) {
      messages$all <- c(messages$all, conditionMessage(w))
      invokeRestart("muffleWarning")
    }
  )
  expect_equal(out, c("CAN", NA))
  expect_true(any(grepl("France China", messages$all)))
  expect_false(any(grepl("Canada Germany", messages$all)))
})

test_that("empty dated inputs and decision files preserve input length", {
  path <- tempfile(fileext = ".csv")
  d <- data.frame(code = character(), year = integer())
  d$result <- countrycode(d$code, "cowc", "p4c", date = d$year, decisions = path)
  expect_identical(d$result, character())
  expect_equal(nrow(read.csv(path)), 0L)
  expect_equal(
    countrycode("RUS", "cowc", "p4c", date = 1980, custom_match = path),
    "USR"
  )
  expect_length(countrycode(character(), "cowc", "p4c", date = 1980), 0L)
})

test_that("unnamed custom matches must point to a decision file", {
  expect_error(
    countrycode("RUS", "cowc", "p4c", custom_match = tempfile()),
    "named vector or an existing decision CSV"
  )
})

test_that("static fallback respects dates, identity and reverse lookups", {
  path <- tempfile()
  codes <- rep("RUS", 3)
  years <- c(1980, 2000, NA)
  expect_equal(
    countrycode(
      codes,
      "cowc",
      "iso3c",
      date = years,
      decisions = path,
      warn = FALSE
    ),
    c("RUS", "RUS", NA)
  )
  expect_equal(read.csv(path)$lossy[1:2], c(TRUE, FALSE))
  expect_equal(
    countrycode(
      codes,
      "cowc",
      "iso3c",
      date = years,
      mode = "strict",
      warn = FALSE
    ),
    c(NA, "RUS", NA)
  )
  expect_equal(
    countrycode(
      "USR",
      "p4c",
      c("iso3c", "p5c"),
      date = 1980,
      mode = "strict",
      warn = FALSE
    ),
    "USR"
  )
  expect_equal(
    countrycode(
      c("CA", "CA"),
      "iso2c",
      "iso3c",
      date = as.Date(c("2000-01-01", NA)),
      warn = FALSE
    ),
    c("CAN", NA)
  )
})
