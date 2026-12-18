# Build private lookup indexes. The ordinary public rows supply the bulk of
# the static values. Only differences, extra decoders and periods are shipped.
mapping <- function(name) {
  path <- file.path("dictionary/mappings", paste0(name, ".csv"))
  x <- read.csv(
    path,
    colClasses = "character",
    check.names = FALSE,
    na.strings = NULL,
    encoding = "UTF-8"
  )
  required <- switch(
    name,
    entities = paste(
      "ccid label source public_row legacy_ccid note start end",
      "period_source period_record_key period_reason period_reference"
    ),
    sources = "source source_key label ccid",
    schemes = "scheme type origin_kind normalization",
    rules = paste(
      "action ccid scheme code target_ccid scope start end source reason",
      "reference decode encode expected_source expected_code expected_decode expected_encode"
    ),
    assignments = "source selector key expected_count public_ccid ccid reason start end",
    exclusions = "source record_key scope year scheme expected_code reason reference"
  )
  fields <- strsplit(required, " ", fixed = TRUE)[[1]]
  if (anyDuplicated(names(x)) || !setequal(fields, names(x))) {
    stop("Unexpected fields in ", path)
  }
  if (name == "rules") {
    validate_rules(x)
    return(x)
  }
  if (name == "entities") {
    for (k in c("end", grep("^period_", fields, value = TRUE))) {
      if (any(nzchar(x[[k]]) != nzchar(x$start))) {
        stop("Incomplete entity period in ", path)
      }
    }
  }
  for (k in intersect(
    c("reason", "reference", "source", "ccid", "label", "source_key"),
    names(x)
  )) {
    if (!all(nzchar(x[[k]]))) stop("Missing ", k, " in ", path)
  }
  x
}

# Action-specific columns must be populated exactly where they apply.
validate_rules <- function(x) {
  a <- x$action
  code <- a %in% c("add", "replace")
  alias <- a == "alias"
  target <- a %in% c("share", "reconcile")
  valid <- code | alias | target | a %in% c("missing", "ambiguous")
  if (!all(valid)) {
    stop("Unknown rule action: ", a[which(!valid)[1]])
  }
  check <- function(fields, required) {
    for (k in fields) {
      bad <- which(nzchar(x[[k]]) != required)
      if (length(bad)) stop("Invalid ", k, " in rules.csv row ", bad[1] + 1L)
    }
  }
  check(c("ccid", "scheme", "reason"), TRUE)
  check("code", code | alias | a == "ambiguous")
  check("target_ccid", target)
  check("source", code | alias)
  check("reference", !(code | alias))
  check(c("decode", "encode"), code)
  check(grep("^expected_", names(x), value = TRUE), a == "replace")
}

unique_keys <- function(data, keys) {
  i <- anyDuplicated(data[keys])
  if (i) stop("Conflicting mapping: ", paste(data[i, keys], collapse = " / "))
}

# Dates in the build are character strings. Compile endpoint uncertainty
# to inclusive day numbers relative to 1970-01-01 for both runtimes.
bounds <- function(x) {
  stopifnot(
    all(grepl("^[0-9]{4}(-[0-9]{2}(-[0-9]{2})?)?$", x)),
    !any(startsWith(x, "0000"))
  )
  y <- as.integer(substr(x, 1, 4))
  m <- as.integer(substr(x, 6, 7))
  m[is.na(m)] <- 1L
  day <- as.integer(substr(x, 9, 10))
  day[is.na(day)] <- 1L
  first <- as.Date(sprintf("%04d-%02d-%02d", y, m, day), format = "%Y-%m-%d")
  stopifnot(!anyNA(first))
  last <- first
  year <- nchar(x) == 4L
  month <- nchar(x) == 7L
  last[year] <- as.Date(sprintf("%04d-12-31", y[year]), format = "%Y-%m-%d")
  last[month] <- as.Date(format(first[month] + 32, "%Y-%m-01")) - 1
  data.frame(lo = as.integer(first), hi = as.integer(last))
}

# Compress consecutive annual observations without bridging gaps or
# implying that an observation was valid on any particular day.
annual_runs <- function(x, fields) {
  x <- x[order(x$id, x$year), ]
  do.call(
    rbind,
    lapply(fields, function(field) {
      d <- x[!is.na(x[[field]]), ]
      if (!nrow(d)) {
        return(NULL)
      }
      key <- paste(d$id, d[[field]], sep = "\r")
      breaks <- diff(d$year) != 1 | key[-1] != key[-length(key)]
      first <- c(TRUE, breaks)
      data.frame(
        id = d$id[first],
        scheme = field,
        code = as.character(d[[field]][first]),
        start = d$year[first],
        end = d$year[c(breaks, TRUE)]
      )
    })
  )
}

# Check the inventory before resolving public rows. Source-only entities
# participate in directed lookup even when there is no row to join.
source_keys <- function(inventory, source, label) {
  part <- inventory[inventory$source == source, ]
  k <- match(label, part$source_key)
  if (anyNA(k)) {
    stop(
      "Unregistered source entity in ",
      source,
      ": ",
      paste(unique(label[is.na(k)]), collapse = ", ")
    )
  }
  part$ccid[k]
}

# Select the exact observation even if multiple codes share a label and year.
panel_record <- function(x, a) {
  stopifnot(a$scheme %in% names(x))
  j <- which(
    x$country == a$record_key &
      x$year == as.integer(a$year) &
      x[[a$scheme]] == a$expected_code
  )
  stopifnot(length(j) == 1)
  j
}

public_sources <- function(sources) {
  reg <- mapping("entities")
  inventory <- mapping("sources")
  exclusions <- mapping("exclusions")
  stopifnot(
    all(exclusions$scope %in% c("static", "panel", "panel_alias")),
    all(exclusions$source %in% names(sources))
  )
  for (s in names(sources)) {
    x <- sources[[s]]
    key <- source_keys(inventory, s, x$country)
    rules <- which(exclusions$scope != "static" & exclusions$source == s)
    if (length(rules)) {
      omit <- vapply(
        rules,
        function(i) panel_record(x, exclusions[i, ]),
        integer(1)
      )
      stopifnot(!anyDuplicated(omit))
      x <- x[-omit, , drop = FALSE]
      key <- key[-omit]
    }
    id <- match(key, reg$ccid)
    stopifnot(!anyNA(id))
    # Historical series can contribute to the existing combined public row.
    keep <- nzchar(reg$public_row[id]) |
      ("year" %in% names(x) & nzchar(reg$legacy_ccid[id]))
    projected <- ifelse(
      nzchar(reg$public_row[id]),
      id,
      match(reg$legacy_ccid[id], reg$ccid)
    )
    x <- x[keep, , drop = FALSE]
    x$country.name.en.regex <- regex_dictionary$country.name.en.regex[match(
      reg$public_row[projected[keep]],
      regex_dictionary$country.name.en
    )]
    x$country <- NULL
    check_codes(x)
    sources[[s]] <- x
  }
  sources
}

compile_mappings <- function(cs, raw, stage) {
  reg <- mapping("entities")
  schemes <- mapping("schemes")
  inventory <- mapping("sources")
  assignments <- mapping("assignments")
  rules <- mapping("rules")
  codes <- rules[rules$action %in% c("add", "replace"), ]
  policies <- rules[rules$action %in% c("share", "reconcile", "missing"), ]
  patterns <- rules[rules$action == "alias", ]
  disputed <- rules[rules$action == "ambiguous", ]
  periods <- reg[nzchar(reg$start), ]
  unique_keys(reg, "ccid")
  unique_keys(reg, "label")
  unique_keys(inventory, c("source", "source_key"))
  unique_keys(schemes, "scheme")
  stopifnot(
    all(grepl("^[A-Z]{3,4}$", reg$ccid)),
    all(grepl("^X[A-Z]{3}$", reg$ccid[reg$source == "countrycode"])),
    all(reg$source %in% c("iso3166-1", "iso3166-3", "countrycode")),
    all(reg$legacy_ccid %in% c("", reg$ccid)),
    all(reg$ccid != reg$legacy_ccid),
    setequal(
      schemes$scheme,
      grep("^cldr[.]", names(cs), invert = TRUE, value = TRUE)
    ),
    all(schemes$type == vapply(cs[schemes$scheme], mode, "")),
    all(schemes$origin_kind %in% c("disabled", "regex", "exact")),
    all(schemes$normalization %in% c("fold", "literal"))
  )
  iso <- reg$source == "iso3166-1"
  stopifnot(
    setequal(reg$ccid[iso], raw$iso$iso3c),
    all(nchar(reg$ccid[reg$source == "iso3166-3"]) == 4L),
    all(source_keys(inventory, "iso", raw$iso$country) == raw$iso$iso3c)
  )
  exact <- schemes$scheme[schemes$origin_kind == "exact"]
  regex <- schemes$scheme[schemes$origin_kind == "regex"]
  # Use the source link, never the order of entities.csv.
  links <- regex_dictionary$country.name.en[match(
    cs$country.name.en.regex,
    regex_dictionary$country.name.en.regex
  )]
  public <- match(links, reg$public_row)
  stopifnot(
    !anyNA(public),
    !anyDuplicated(public),
    sum(nzchar(reg$public_row)) == nrow(cs)
  )
  reg <- reg[c(public, setdiff(order(reg$label, method = "radix"), public)), ]
  idx <- function(keys) {
    i <- match(keys, reg$ccid)
    if (anyNA(i)) {
      stop(
        "Unknown entity in mappings: ",
        paste(unique(keys[is.na(i)]), collapse = ", ")
      )
    }
    i
  }
  invisible(idx(inventory$ccid))
  unique_keys(reg[reg$public_row != "", ], "public_row")
  n <- nrow(cs)
  ids <- seq_len(nrow(reg))
  records <- new.env(parent = emptyenv())
  records$rows <- list()
  emit <- function(
    kind,
    id,
    scheme,
    code,
    method = "",
    reason = "",
    start = "",
    end = ""
  ) {
    if (!length(id)) {
      return(invisible(NULL))
    }
    records$rows[[length(records$rows) + 1L]] <- data.frame(
      kind,
      id,
      scheme,
      code = as.character(code),
      method,
      reason,
      start,
      end,
      stringsAsFactors = FALSE
    )
  }
  extra <- ids[ids > n]
  emit("encode", extra, "country.name.en", reg$label[extra], "direct")
  parent <- which(reg$legacy_ccid != "")
  emit("parent", parent, "", idx(reg$legacy_ccid[parent]))
  scope <- function(d, allowed = c("static", "period", "timeless")) {
    d$scope[d$scope == ""] <- "static"
    stopifnot(
      all(d$scope %in% allowed),
      all(d$scope != "period" | nzchar(d$start)),
      all(!nzchar(d$start) | d$scope %in% c("period", "dated")),
      all(nzchar(d$start) == nzchar(d$end))
    )
    d
  }
  source_id <- function(source, label) {
    idx(source_keys(inventory, source, label))
  }
  # Original snapshots only. Never use the extended public panel as evidence.
  exclusions <- mapping("exclusions")
  observed <- list()
  audit <- list()
  gw_rules <- assignments[assignments$source == "gw", ]
  assignments <- assignments[assignments$source != "gw", ]
  panel <- names(raw)[vapply(raw, function(x) "year" %in% names(x), logical(1))]
  stopifnot(
    all(assignments$source %in% panel),
    all(grepl("^[1-9][0-9]*$", assignments$expected_count)),
    all(grepl("^[0-9]{4}$", c(assignments$start, assignments$end))),
    all(assignments$start <= assignments$end),
    all(periods$period_source %in% names(raw))
  )
  for (s in names(raw)) {
    x <- raw[[s]]
    fields <- setdiff(names(x), c("country", "year"))
    x$id <- source_id(s, x$country)
    if (!"year" %in% names(x)) {
      for (k in fields) {
        private <- which(x$id > n & !is.na(x[[k]]))
        if (!length(private)) {
          next
        }
        emit("encode", x$id[private], k, x[[k]][private], "direct")
        if (k %in% exact) emit("decode", x$id[private], k, x[[k]][private])
      }
      audit[[s]] <- unique(data.frame(
        source = s,
        key = x$country,
        year = "",
        id = x$id
      ))
      next
    }
    matched <- rep(FALSE, nrow(x))
    for (i in which(assignments$source == s)) {
      a <- assignments[i, ]
      stopifnot(a$selector %in% c("label", "record"))
      label <- if (a$selector == "record") {
        paste(x$country, x$year, sep = "/")
      } else {
        x$country
      }
      hit <- label == a$key &
        x$year >= as.integer(a$start) &
        x$year <= as.integer(a$end)
      stopifnot(
        sum(hit) == as.integer(a$expected_count),
        any(hit),
        !any(matched[hit])
      )
      if (nzchar(a$public_ccid)) {
        stopifnot(all(
          CountryToRegex(unique(x$country[hit])) ==
            cs$country.name.en.regex[idx(a$public_ccid)]
        ))
      }
      x$id[hit] <- idx(a$ccid)
      matched[hit] <- TRUE
    }
    if (s == "gw") {
      next
    }
    audit[[s]] <- data.frame(
      source = s,
      key = x$country,
      year = x$year,
      id = x$id
    )
    # When the source lists two codes for one entity in the same year,
    # retain the secondary code as an input and keep the reviewed output.
    for (i in which(
      exclusions$scope == "panel_alias" & exclusions$source == s
    )) {
      a <- exclusions[i, ]
      j <- panel_record(x, a)
      stopifnot(sum(x$id == x$id[j] & x$year == x$year[j]) == 2L)
      for (k in intersect(fields, exact)) {
        emit(
          "annual",
          x$id[j],
          k,
          x[[k]][j],
          "decode",
          a$reason,
          x$year[j],
          x$year[j]
        )
      }
      x <- x[-j, , drop = FALSE]
    }
    if (length(fields)) observed[[s]] <- annual_runs(x, fields)
  }

  annual <- do.call(rbind, observed)
  emit(
    "annual",
    annual$id,
    annual$scheme,
    annual$code,
    "direct",
    "",
    annual$start,
    annual$end
  )
  gw <- read_codes("dictionary/gw-intervals.csv")
  gw$id <- source_id("gw", gw$countryname)
  # Partition the original intervals. Never reconstruct dates from the
  # filtered annual panel, which omits some states and loses precision.
  stopifnot(
    all(gw_rules$selector == "interval"),
    all(gw_rules$expected_count == "1")
  )
  for (label in unique(gw_rules$key)) {
    j <- which(gw$countryname == label)
    stopifnot(length(j) == 1)
    parts <- gw_rules[gw_rules$key == label, ]
    parts <- parts[order(parts$start), ]
    if (any(nzchar(parts$public_ccid))) {
      public_id <- if (gw$id[j] > n) {
        reg$legacy_ccid[gw$id[j]]
      } else {
        reg$ccid[gw$id[j]]
      }
      stopifnot(all(parts$public_ccid == public_id))
    }
    first <- bounds(parts$start)$lo
    last <- bounds(parts$end)$hi
    stopifnot(
      parts$start[1] == gw$start[j],
      parts$end[nrow(parts)] == gw$end[j],
      all(first <= last),
      all(first[-1] == last[-length(last)] + 1L)
    )
    split_rows <- gw[rep(j, nrow(parts)), ]
    split_rows$id <- idx(parts$ccid)
    split_rows$start <- parts$start
    split_rows$end <- parts$end
    gw <- rbind(gw[-j, ], split_rows)
  }
  gid <- gw$id
  audit$gw <- data.frame(
    source = "gw",
    key = gw$countryname,
    year = paste(gw$start, gw$end, sep = "/"),
    id = gid
  )
  evidence <- do.call(rbind, audit)
  write_codes(
    data.frame(evidence[1:3], ccid = reg$ccid[evidence$id]),
    file.path(stage, "sources.csv")
  )
  for (scheme in c("gwc", "gwn")) {
    value <- if (scheme == "gwc") gw$stateid else gw$statenumber
    emit("period", gid, scheme, value, "direct", "", gw$start, gw$end)
  }
  if (nrow(periods)) {
    emit(
      "bounds",
      idx(periods$ccid),
      "",
      "",
      start = periods$start,
      end = periods$end
    )
  }
  # Directional aliases replace patterns only in the runtime matcher.
  patterns <- scope(patterns, c("static", "period", "timeless", "dated"))
  stopifnot(all(patterns$scheme %in% regex))
  for (pattern in patterns$code) {
    grepl(pattern, "", perl = TRUE)
  }
  emit(
    "pattern",
    idx(patterns$ccid),
    patterns$scheme,
    patterns$code,
    patterns$scope,
    "",
    patterns$start,
    patterns$end
  )
  codes <- scope(codes)
  stopifnot(
    all(codes$action %in% c("add", "replace")),
    all(codes$scheme %in% names(cs)),
    all(codes$decode %in% c("TRUE", "FALSE")),
    all(codes$encode %in% c("TRUE", "FALSE")),
    all(codes$decode == "TRUE" | codes$encode == "TRUE"),
    all(codes$scheme[codes$decode == "TRUE"] %in% exact)
  )
  for (i in seq_len(nrow(codes))) {
    a <- codes[i, ]
    j <- idx(a$ccid)
    k <- a$scheme
    if (is.numeric(cs[[k]])) {
      stopifnot(grepl("^(0|[1-9][0-9]*)$", a$code))
    }
    if (a$action == "replace") {
      stopifnot(
        a$scope == "static",
        j <= n,
        k %in% names(raw[[a$expected_source]]),
        cs[[k]][j] == a$expected_code,
        a$expected_decode == as.character(k %in% exact),
        a$expected_encode == "TRUE"
      )
      if (k %in% exact) {
        emit("remove", j, k, a$expected_code)
      }
      if (a$encode == "FALSE") emit("encode", j, k, "", "missing", a$reason)
    }
    if (a$scope != "static") {
      for (direction in c("encode", "decode")) {
        if (a[[direction]] == "TRUE") {
          emit(a$scope, j, k, a$code, direction, a$reason, a$start, a$end)
        }
      }
    } else {
      if (a$decode == "TRUE") {
        emit("decode", j, k, a$code)
      }
      if (a$encode == "TRUE") {
        if (a$action == "add") {
          stopifnot(is.na(cs[[k]][j]))
        }
        emit("encode", j, k, a$code, "direct", a$reason)
      }
    }
  }
  disputed <- scope(disputed)
  if (nrow(disputed)) {
    unique_keys(disputed, c("scheme", "code", "ccid", "scope", "start", "end"))
    stopifnot(
      all(disputed$scheme %in% exact),
      all(
        table(do.call(
          paste,
          disputed[c("scheme", "code", "scope", "start", "end")]
        )) >=
          2
      )
    )
    emit(
      "ambiguous",
      idx(disputed$ccid),
      disputed$scheme,
      disputed$code,
      disputed$scope,
      "",
      disputed$start,
      disputed$end
    )
  }
  policies <- scope(policies)
  keys <- c("ccid", "scheme", "scope", "start", "end")
  unique_keys(policies, keys)
  group <- policies[policies$scheme == "@cldr", ]
  policies <- policies[policies$scheme != "@cldr", ]
  specific <- nrow(policies)
  if (nrow(group)) {
    columns <- grep("^cldr[.]", names(cs), value = TRUE)
    expanded <- group[rep(seq_len(nrow(group)), each = length(columns)), ]
    expanded$scheme <- rep(columns, nrow(group))
    policies <- rbind(
      policies,
      expanded[
        !duplicated(rbind(policies, expanded)[keys])[-seq_len(nrow(policies))],
      ]
    )
  }
  stopifnot(
    all(policies$scheme %in% names(cs)),
    all(policies$action %in% c("missing", "share", "reconcile")),
    all((policies$target_ccid == "") == (policies$action == "missing")),
    all(policies$target_ccid != policies$ccid)
  )
  p <- idx(policies$ccid)
  t <- match(policies$target_ccid, reg$ccid)
  stopifnot(all(is.na(t) == (policies$action == "missing")))
  compiled <- do.call(rbind, records$rows)
  direct <- compiled[compiled$kind == "encode", ]
  unique_keys(direct, c("id", "scheme"))
  suppressed <- rep(FALSE, nrow(compiled))
  timed <- compiled[
    compiled$kind %in%
      c("period", "annual", "timeless") &
      compiled$method != "decode",
  ]
  # Check policies against independent source assignments at the same time.
  active <- function(id, scheme, rule) {
    z <- timed[timed$id == id & timed$scheme == scheme, ]
    z$lo <- rep(-Inf, nrow(z))
    z$hi <- rep(Inf, nrow(z))
    dated <- nzchar(z$start)
    if (any(dated)) {
      z$lo[dated] <- bounds(z$start[dated])$lo
      z$hi[dated] <- bounds(z$end[dated])$hi
    }
    if (rule$scope == "period") {
      z$lo <- pmax(z$lo, bounds(rule$start)$lo)
      z$hi <- pmin(z$hi, bounds(rule$end)$hi)
    }
    z[z$lo <= z$hi, ]
  }
  get_cell <- function(j, k) {
    patch <- direct$code[direct$id == j & direct$scheme == k]
    if (length(patch)) patch else as.character(cs[[k]][j])
  }
  stopifnot(all(nzchar(patterns$code)), all(nzchar(codes$code)))
  for (i in seq_len(nrow(policies))) {
    a <- policies[i, ]
    j <- p[i]
    k <- a$scheme
    if (
      !is.na(t[i]) &&
        any(p == t[i] & policies$scheme == k & policies$scope == a$scope)
    ) {
      stop("Chained policy for ", k)
    }
    if (a$scope != "static") {
      if (a$action != "missing") {
        target <- active(t[i], k, a)
        source <- active(j, k, a)
        if (!nrow(target)) {
          stop("Missing dated target for ", k)
        }
        for (h in seq_len(nrow(source))) {
          overlap <- target$lo <= source$hi[h] & target$hi >= source$lo[h]
          if (
            a$action == "reconcile" ||
              !any(overlap) ||
              any(target$code[overlap] != source$code[h])
          ) {
            stop("Conflicting dated policy for ", k)
          }
        }
      }
      emit("policy", j, k, t[i], a$action, a$reason, a$start, a$end)
      next
    }
    value <- get_cell(j, k)
    if (a$action == "missing") {
      result <- NA_character_
    } else {
      result <- get_cell(t[i], k)
      if (is.na(result) && i > specific && startsWith(k, "cldr.")) {
        next
      }
      if (is.na(result)) {
        stop("Missing direct target for ", k)
      }
      if (!is.na(value) && (a$action == "reconcile" || value != result)) {
        stop("Conflicting policy for ", k)
      }
    }
    same <- compiled$id == j & compiled$scheme == k
    suppressed <- suppressed | (same & compiled$kind == "encode")
    if (a$action %in% c("missing", "share") && !is.na(value) && k %in% exact) {
      suppressed <- suppressed |
        (same & compiled$kind == "decode" & compiled$code == value)
      if (j <= n && !is.na(cs[[k]][j]) && cs[[k]][j] == value) {
        emit("remove", j, k, value)
      }
    }
    emit(
      "encode",
      j,
      k,
      result,
      if (a$action == "missing") "blocked" else a$action,
      a$reason
    )
  }
  records <- do.call(rbind, records$rows)
  # Apply policies once. Preserve the replaced sparse evidence in the audit.
  records <- records[
    !c(suppressed, rep(FALSE, nrow(records) - length(suppressed))),
  ]
  verify_indexes(records, cs, exact)
  publish_index(records, cs, stage)
  write_reports(records, reg, cs, exact, stage, compiled[suppressed, ])
  write_codes(mapping("exclusions"), file.path(stage, "exclusions.csv"))
}

# Split only where an assignment, decoder or policy affecting the row can
# change. Keep the original precision in exceptions.csv and in the report.
audit_ranges <- function(d, x) {
  timed <- x[
    x$kind %in%
      c("annual", "period", "policy", "ambiguous", "bounds") &
      nzchar(x$start),
  ]
  a <- bounds(timed$start)
  b <- bounds(timed$end)
  changes <- cbind(a$lo, a$hi, b$lo + 1L, b$hi + 1L)
  annual <- timed$kind == "annual"
  changes[annual, 2] <- changes[annual, 1]
  changes[annual, 3] <- changes[annual, 4]
  day_text <- function(x) format(as.Date(x, origin = "1970-01-01"), "%Y-%m-%d")
  year <- function(x) as.integer(substr(x, 1, 4))
  years <- cbind(year(timed$start), year(timed$end) + 1L)
  years <- cbind(years, years[, 1] + !annual, years[, 2] - !annual)
  d$source_start <- d$start
  d$source_end <- d$end
  rows <- which(d$kind != "encode")
  # A timeless policy can span multiple target assignments.
  d$start[rows[!nzchar(d$start[rows])]] <- "0001"
  d$end[rows[!nzchar(d$end[rows])]] <- "9999"
  use_year <- nchar(d$start) == 4 & nchar(d$end) == 4
  lo <- hi <- integer(nrow(d))
  lo[rows] <- bounds(d$start[rows])$lo
  hi[rows] <- bounds(d$end[rows])$hi
  lo[use_year] <- year(d$start[use_year])
  hi[use_year] <- year(d$end[use_year])
  cuts <- vector("list", nrow(d))
  by_scheme <- split(seq_len(nrow(timed)), timed$scheme)
  for (i in rows) {
    group <- by_scheme[[d$scheme[i]]]
    ids <- d$id[i]
    if (d$kind[i] == "policy") {
      ids <- c(ids, as.integer(d$code[i]))
    }
    linked <- group[timed$id[group] %in% ids & timed$kind[group] == "policy"]
    ids <- c(ids, as.integer(timed$code[linked]))
    values <- timed$code[group[
      timed$id[group] %in% ids & timed$kind[group] != "policy"
    ]]
    related <- group[timed$id[group] %in% ids | timed$code[group] %in% values]
    related <- c(related, which(timed$kind == "bounds" & timed$id %in% ids))
    points <- if (use_year[i]) {
      years[related, , drop = FALSE]
    } else {
      changes[related, , drop = FALSE]
    }
    cuts[[i]] <- sort(unique(points[points > lo[i] & points <= hi[i]]))
  }
  split <- which(lengths(cuts) > 0)
  if (!length(split)) {
    return(d)
  }
  parts <- lapply(split, function(i) {
    z <- d[rep(i, length(cuts[[i]]) + 1L), ]
    fmt <- if (use_year[i]) function(x) sprintf("%04d", x) else day_text
    z$start <- fmt(c(lo[i], cuts[[i]]))
    z$end <- fmt(c(cuts[[i]] - 1L, hi[i]))
    z
  })
  rbind(d[-split, ], do.call(rbind, parts))
}

write_reports <- function(records, reg, cs, exact, stage, suppressed) {
  # The crosswalk in sources.csv links annual ranges back to individual observations.
  if (nrow(suppressed)) {
    suppressed$kind <- paste0("suppressed_", suppressed$kind)
  }
  x <- rbind(records, suppressed)
  x$ccid <- reg$ccid[x$id]
  link <- x$kind %in% c("parent", "policy")
  x$code[link] <- reg$ccid[as.integer(x$code[link])]
  write_codes(x[names(x) != "id"], file.path(stage, "exceptions.csv"))
  # Run the staged matcher itself so diagnostics use the same evidence as
  # installed conversions. Each build gets a fresh private index cache.
  source("r/R/directed.R", local = TRUE)
  load(file.path(stage, "r/R/sysdata.rda"))
  idx <- mapping_index(cs)
  d <- records[
    records$kind %in%
      c("encode", "policy", "period", "annual", "timeless") &
      records$method != "decode",
  ]
  d <- audit_ranges(d, records)
  d$ccid <- reg$ccid[d$id]
  parent <- match(reg$legacy_ccid, reg$ccid)
  base <- ifelse(is.na(parent), seq_len(nrow(reg)), parent)
  d$baseline <- d$reverse <- NA_character_
  d$legacy <- d$strict <- d$code
  d$strict[d$method == "reconcile"] <- NA_character_
  d$lossy <- NA
  for (k in unique(d$scheme)) {
    rows <- which(d$scheme == k)
    d$baseline[rows] <- as.character(cs[[k]][base[d$id[rows]]])
    for (dated in c(FALSE, TRUE)) {
      j <- rows[(d$kind[rows] != "encode") == dated]
      if (!length(j)) {
        next
      }
      keys <- d$start[j]
      if (dated) {
        if (any(nchar(keys) == 7)) {
          keys[nchar(keys) == 7] <- paste0(keys[nchar(keys) == 7], "-01")
        }
        eligible <- Map(
          function(id, key) entity_days(id, window_days(key), idx),
          d$id[j],
          keys
        )
        decoded <- list(
          row = d$id[j],
          ambiguous = rep(FALSE, length(j)),
          eligible = eligible
        )
        result <- encode_values(decoded, k, keys, cs, FALSE, idx, TRUE)
        d$legacy[j] <- as.character(result$value)
        d$method[j] <- result$method
        d$strict[j] <- if (any(idx$policy[[k]]$method == "reconcile")) {
          as.character(
            encode_values(decoded, k, keys, cs, TRUE, idx, FALSE)$value
          )
        } else {
          d$legacy[j]
        }
      }
      if (!k %in% exact && k != "country.name.en") {
        next
      }
      field <- if (k == "country.name.en") "country.name.en.regex" else k
      ok <- !is.na(d$legacy[j]) & nzchar(d$legacy[j])
      if (!any(ok)) {
        next
      }
      j <- j[ok]
      reverse <- decode_inputs(
        normalize_codes(d$legacy[j], field),
        keys[ok],
        field,
        cs,
        FALSE,
        idx
      )$row
      d$reverse[j] <- reg$ccid[reverse]
      d$lossy[j] <- is.na(reverse) | reverse != d$id[j]
    }
  }
  d$lossy[d$method == "reconcile"] <- TRUE
  precision <- function(endpoint) {
    c("year", "month", "day")[match(nchar(endpoint), c(4, 7, 10))]
  }
  d$start_precision <- precision(d$source_start)
  d$end_precision <- precision(d$source_end)
  names(d)[names(d) == "scheme"] <- "destination"
  write_codes(
    d[setdiff(names(d), c("id", "code"))],
    file.path(stage, "decisions.csv")
  )
}

verify_indexes <- function(x, cs, exact) {
  unique_keys(x[x$kind == "encode", ], c("id", "scheme"))
  for (i in which(x$kind == "ambiguous" & x$method != "static")) {
    z <- x[
      x$scheme == x$scheme[i] &
        toupper(x$code) == toupper(x$code[i]) &
        x$kind %in% c("annual", "period", "timeless") &
        x$method != "encode",
    ]
    if (!nrow(z)) {
      next
    }
    if (
      x$method[i] == "timeless" ||
        any(z$kind == "timeless") ||
        any(
          bounds(z$start)$lo <= bounds(x$end[i])$hi &
            bounds(z$end)$hi >= bounds(x$start[i])$lo
        )
    ) {
      stop("Disputed code has an active decoder: ", x$scheme[i])
    }
  }
  for (k in exact) {
    d <- x[x$scheme == k, ]
    values <- as.character(cs[[k]])
    values[d$id[d$kind == "remove"]] <- NA
    keys <- toupper(c(values[!is.na(values)], d$code[d$kind == "decode"]))
    stopifnot(
      !anyDuplicated(keys),
      !any(
        toupper(d$code[
          d$kind == "ambiguous" & d$method %in% c("static", "timeless")
        ]) %in%
          keys
      )
    )
  }
  # Compare every active interval, including long intervals containing
  # shorter duplicate observations. Uncertain boundaries can overlap.
  for (kind in c("annual", "period", "policy")) {
    d <- x[x$kind == kind | (kind != "policy" & x$kind == "timeless"), ]
    if (!nrow(d)) {
      next
    }
    for (by in c("decode", "encode")) {
      if (kind == "policy" && by == "decode") {
        next
      }
      a <- if (kind == "policy") d else d[d$method %in% c("direct", by), ]
      if (!nrow(a)) {
        next
      }
      if (by == "decode") {
        a <- a[a$scheme %in% exact, ]
      }
      key <- paste(a$scheme, if (by == "decode") toupper(a$code) else a$id)
      val <- if (by == "decode") a$id else a$code
      start <- rep(-Inf, nrow(a))
      end <- rep(Inf, nrow(a))
      dated <- nzchar(a$start)
      if (any(dated)) {
        start[dated] <- bounds(a$start[dated])$lo
        end[dated] <- bounds(a$end[dated])$hi
      }
      for (j in split(seq_along(key), key)) {
        if (
          length(j) < 2 || (kind != "policy" && length(unique(val[j])) == 1)
        ) {
          next
        }
        j <- j[order(start[j])]
        if (any(start[j[-1]] <= cummax(end[j])[-length(j)])) {
          for (i in j) {
            if (
              any(
                start[j] <= end[i] &
                  end[j] >= start[i] &
                  (if (kind == "policy") j != i else val[j] != val[i])
              )
            ) {
              stop("Conflicting ", kind, " ", by, " for ", key[i])
            }
          }
        }
      }
    }
  }
}

publish_index <- function(x, cs, stage) {
  # Keep a versioned, language-neutral record layout.
  x$first <- x$last <- x$early <- x$late <- NA_integer_
  annual <- x$kind == "annual"
  x$first[annual] <- as.integer(x$start[annual])
  x$last[annual] <- as.integer(x$end[annual])
  dated <- !annual & nzchar(x$start)
  a <- bounds(x$start[dated])
  b <- bounds(x$end[dated])
  stopifnot(all(a$lo <= b$hi))
  x$first[dated] <- a$lo
  x$late[dated] <- a$hi
  x$early[dated] <- b$lo
  x$last[dated] <- b$hi
  x$start <- x$end <- NULL
  x <- x[order(x$kind, x$scheme, x$id, x$first, x$code, method = "radix"), ]
  rownames(x) <- NULL
  marker <- x[1, ]
  marker[1, ] <- list(
    "version",
    nrow(cs),
    "country.name.en",
    "1",
    "",
    "",
    NA,
    NA,
    NA,
    NA
  )
  .directed_index <- rbind(marker, x)
  save(
    .directed_index,
    file = file.path(stage, "r/R/sysdata.rda"),
    version = 2,
    compress = "xz"
  )
  path <- file.path(stage, "python/countrycode/data/_directed.csv.gz")
  write_codes(.directed_index, path)
  check <- read.csv(
    path,
    colClasses = "character",
    na.strings = NULL,
    encoding = "UTF-8"
  )
  stopifnot(
    identical(names(check), names(.directed_index)),
    all(mapply(
      function(a, b) identical(ifelse(is.na(a), "", as.character(a)), b),
      .directed_index,
      check
    ))
  )
  env <- new.env(parent = emptyenv())
  load(file.path(stage, "r/R/sysdata.rda"), envir = env)
  stopifnot(identical(.directed_index, env$.directed_index))
}
