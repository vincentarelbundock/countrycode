# Compiled records are private. Public rows are reused for static assignments.
mapping_index <- local({
  store <- new.env(parent = emptyenv())
  function(table) {
    if (!is.null(store$index)) {
      return(store$index)
    }
    x <- .directed_index
    stopifnot(
      x$kind[1] == "version",
      x$code[1] == "1",
      x$id[1] == nrow(table)
    )
    x <- x[-1, ]
    split_field <- function(k) {
      d <- x[x$kind %in% k, ]
      split(d, d$scheme)
    }
    parent <- x[x$kind == "parent", ]
    store$index <- list(
      encode = split_field("encode"),
      decode = split_field("decode"),
      remove = split_field("remove"),
      ambiguous = split_field("ambiguous"),
      patterns = split_field("pattern"),
      parent = stats::setNames(as.integer(parent$code), parent$id),
      times = split_field(c("annual", "period", "timeless")),
      bounds = x[x$kind == "bounds", ],
      policy = split_field("policy")
    )
    store$index
  }
})

date_keys <- function(date, n) {
  if (is.null(date)) {
    return(rep("", n))
  }
  if (!length(date) %in% c(1L, n) || !is.null(dim(date))) {
    stop("date must have length one or the input length")
  }
  if (inherits(date, "Date")) {
    if (
      any(
        !is.na(date) &
          (!is.finite(as.numeric(date)) | as.numeric(date) %% 1 != 0)
      )
    ) {
      stop("Invalid calendar day")
    }
    key <- format(date, "%Y-%m-%d")
    if (
      any(
        !is.na(date) & (nchar(key) > 10L | as.integer(format(date, "%Y")) < 1)
      )
    ) {
      stop("Invalid calendar day")
    }
    key <- paste0(
      sprintf("%04d", as.integer(format(date, "%Y"))),
      format(date, "-%m-%d")
    )
  } else {
    if (
      (!is.numeric(date) && !(is.logical(date) && all(is.na(date)))) ||
        any(
          !is.na(date) &
            (!is.finite(date) | date != floor(date) | date < 1 | date > 9999)
        )
    ) {
      stop("date must contain calendar years or Date values")
    }
    key <- sprintf("%04d", as.integer(date))
  }
  key[is.na(date)] <- "<NA>"
  rep_len(key, n)
}

window_days <- function(key) {
  if (nchar(key) == 10L) {
    return(as.integer(as.Date(key)))
  }
  start <- as.integer(as.Date(paste0(key, "-01-01")))
  end <- as.integer(as.Date(paste0(key, "-12-31")))
  seq.int(start, end)
}

# Count distinct supported days for each candidate. The certain coverage of
# the winner must beat every competitor's possible coverage.
day_winner <- function(
  d,
  key,
  days,
  eligible = list(days, days),
  limits = list()
) {
  if (!nrow(d)) {
    return(list())
  }
  year <- as.integer(substr(key, 1, 4))
  annual <- scores <- list()
  combine <- function(pair, lo, hi) {
    if (is.null(pair)) {
      return(list(lo, hi))
    }
    list(union(pair[[1]], lo), union(pair[[2]], hi))
  }
  for (i in seq_len(nrow(d))) {
    value <- as.character(d$value[i])
    pair <- if (length(limits)) limits[[as.character(d$id[i])]]
    if (is.null(pair)) {
      pair <- eligible
    }
    if (!length(pair[[2]])) {
      next
    }
    if (d$kind[i] == "annual") {
      if (nchar(key) == 4L && d$first[i] <= year && year <= d$last[i]) {
        annual[[value]] <- combine(annual[[value]], pair[[1]], pair[[2]])
      }
      next
    }
    lo <- pair[[1]]
    hi <- pair[[2]]
    if (!is.na(d$first[i])) {
      lo <- lo[lo >= d$late[i] & lo <= d$early[i]]
      hi <- hi[hi >= d$first[i] & hi <= d$last[i]]
    }
    if (length(hi)) scores[[value]] <- combine(scores[[value]], lo, hi)
  }
  if (!length(scores)) {
    if (!length(annual)) {
      return(list())
    }
    if (length(annual) > 1L || !length(annual[[1]][[1]])) {
      return(list(ambiguous = TRUE))
    }
    return(list(value = names(annual)[1], eligible = annual[[1]]))
  }
  hi <- vapply(scores, function(z) length(z[[2]]), integer(1))
  lo <- vapply(scores, function(z) length(z[[1]]), integer(1))
  i <- which.max(lo)
  if (lo[i] <= max(0L, hi[-i])) {
    return(list(ambiguous = TRUE))
  }
  list(value = names(scores)[i], eligible = scores[[i]])
}

normalize_codes <- function(x, scheme) {
  if (is.character(x) && !grepl("country|unicode.symbol", scheme)) {
    toupper(x)
  } else {
    as.character(x)
  }
}

# Match regexes in one vectorized pass per pattern. Store only actual hits.
regex_hits <- function(values, field, table, idx) {
  patterns <- table[[field]]
  rules <- idx$patterns[[field]]
  if (!is.null(rules)) {
    patterns[intersect(
      rules$id[rules$method != "dated"],
      seq_along(patterns)
    )] <- NA_character_
  }
  ids <- c(seq_along(patterns), rules$id)
  patterns <- c(patterns, rules$code)
  choices <- tryCatch(trimws(values), error = function(e) values)
  hits <- lapply(patterns, function(p) {
    if (!is.na(p)) grep(p, choices, perl = TRUE, ignore.case = TRUE)
  })
  list(
    id = rep(ids, lengths(hits)),
    position = unlist(hits, use.names = FALSE),
    rule = rep(
      c(rep(NA_integer_, nrow(table)), seq_along(rules$id)),
      lengths(hits)
    )
  )
}


static_rows <- function(values, field, table, idx) {
  keys <- normalize_codes(table[[field]], field)
  keys[idx$remove[[field]]$id] <- NA_character_
  add <- idx$decode[[field]]
  lookup <- c(seq_along(keys), add$id)
  lookup[match(
    values,
    c(keys, normalize_codes(add$code, field)),
    nomatch = NA_integer_,
    incomparables = NA
  )]
}

entity_days <- function(id, days, idx) {
  if (!id %in% idx$bounds$id) {
    return(list(days, days))
  }
  bound <- idx$bounds[idx$bounds$id == id, ]
  covered <- function(left, right) {
    Reduce(
      union,
      Map(function(a, b) days[days >= a & days <= b], left, right)
    )
  }
  list(
    covered(bound$late, bound$early),
    covered(bound$first, bound$last)
  )
}

# Decode once, before destination fallback. The only destination-dependent
# filtering left is the documented legacy rule for overlapping regexes.
decode_inputs <- function(values, keys, field, table, strict, idx) {
  regex <- endsWith(field, ".regex")
  dated <- any(nzchar(keys))
  row <- rep(NA_integer_, length(values))
  ambiguous <- rep(FALSE, length(row))
  multi <- list()
  eligible <- vector("list", length(row))
  if (regex) {
    h <- regex_hits(values, field, table, idx)
    hits <- split(seq_along(h$id), h$position)
  }
  # Only a scheme with no temporal records can use its static codes.
  static <- !regex && (!dated || is.null(idx$times[[field]]))
  if (static) {
    row <- static_rows(values, field, table, idx)
    if (dated) {
      row[keys == "<NA>"] <- NA_integer_
    }
  }
  if (!dated && regex) {
    rules <- idx$patterns[[field]]
    keep <- is.na(h$rule) |
      h$rule %in% which(!rules$method %in% c("period", "dated"))
    row[h$position[keep]] <- h$id[keep]
    for (i in which(lengths(hits) > 1L)) {
      pos <- as.integer(names(hits)[i])
      j <- hits[[i]]
      candidates <- unique(h$id[j[keep[j]]])
      if (!strict) {
        candidates <- candidates[
          !idx$parent[as.character(candidates)] %in% candidates
        ]
      }
      if (!length(candidates)) {
        next
      }
      if (length(candidates) == 1L) {
        row[pos] <- candidates
      } else {
        row[pos] <- NA_integer_
        if (strict) {
          ambiguous[pos] <- TRUE
        } else {
          multi[[as.character(pos)]] <- candidates
        }
      }
    }
  }
  if (dated && !static) {
    d <- idx$times[[field]]
    if (!regex) {
      d <- d[d$method != "encode", ]
      groups <- split(seq_len(nrow(d)), normalize_codes(d$code, field))
    }
    for (i in which(!is.na(values) & keys != "<NA>")) {
      days <- window_days(keys[i])
      if (regex) {
        j <- hits[[as.character(i)]]
        if (!length(j)) {
          next
        }
        rules <- idx$patterns[[field]]
        # A reviewed historical spelling takes precedence over a broader
        # modern pattern only for dated calls.
        active <- is.na(rules$first) |
          (rules$first <= max(days) & rules$last >= min(days))
        specific <- h$rule[j] %in% which(rules$method == "dated" & active)
        if (any(specific)) {
          j <- j[specific]
        }
        candidates <- data.frame(
          id = h$id[j],
          kind = "pattern",
          first = NA_integer_,
          last = NA_integer_,
          late = NA_integer_,
          early = NA_integer_,
          stringsAsFactors = FALSE
        )
        if (!is.null(rules)) {
          cols <- c("first", "last", "late", "early")
          candidates[cols] <- rules[h$rule[j], cols, drop = FALSE]
        }
      } else {
        j <- groups[[as.character(values[i])]]
        if (!length(j)) {
          next
        }
        candidates <- d[j, ]
      }
      limits <- list()
      for (id in intersect(candidates$id, idx$bounds$id)) {
        limits[[as.character(id)]] <- entity_days(id, days, idx)
      }
      candidates$value <- candidates$id
      best <- day_winner(candidates, keys[i], days, limits = limits)
      if (isTRUE(best$ambiguous)) {
        ambiguous[i] <- TRUE
      }
      if (length(best$value)) {
        row[i] <- as.integer(best$value)
        eligible[[i]] <- best$eligible
      }
    }
  }
  dispute <- idx$ambiguous[[field]]
  if (!is.null(dispute)) {
    for (j in seq_len(nrow(dispute))) {
      a <- dispute[j, ]
      active <- rep(
        a$method == "timeless" || (static && a$method == "static"),
        length(row)
      )
      if (dated && a$method == "period") {
        for (i in which(keys != "<NA>")) {
          days <- window_days(keys[i])
          active[i] <- any(days >= a$first & days <= a$last)
        }
      }
      active[keys == "<NA>"] <- FALSE
      ambiguous[active & values %in% normalize_codes(a$code, field)] <- TRUE
    }
  }
  row[ambiguous] <- NA_integer_
  list(row = row, ambiguous = ambiguous, multi = multi, eligible = eligible)
}

cast_code <- function(x, col) {
  if (is.numeric(col)) as.numeric(x) else as.character(x)
}

static_column <- function(table, field, idx, strict) {
  out <- table[[field]]
  patch <- idx$encode[[field]]
  if (!is.null(patch)) {
    value <- patch$code
    value[
      !nzchar(value) | (strict & patch$method == "reconcile")
    ] <- NA_character_
    out[patch$id] <- cast_code(value, out)
  }
  out
}

encode_values <- function(decoded, field, keys, table, strict, idx, report) {
  row <- decoded$row
  amb <- decoded$ambiguous
  dated <- any(nzchar(keys))
  col <- static_column(table, field, idx, strict)
  out <- col[row]
  conflicts <- list()
  for (k in names(decoded$multi)) {
    i <- as.integer(k)
    hit <- decoded$multi[[k]]
    hit <- hit[!is.na(col[hit])]
    if (length(hit) == 1L) {
      row[i] <- hit
      out[i] <- col[hit]
    } else if (length(hit) > 1L) {
      amb[i] <- TRUE
      conflicts[[k]] <- col[hit]
    }
  }
  method <- rep("direct", length(row))
  reason <- rep("", length(row))
  timed <- dated && !is.null(idx$times[[field]])
  if (timed) {
    out[] <- NA
    d <- idx$times[[field]]
    policies <- idx$policy[[field]]
    d <- d[d$method != "decode", ]
    groups <- split(seq_len(nrow(d)), d$id)
    for (i in which(!is.na(row))) {
      id <- row[i]
      days <- window_days(keys[i])
      allowed <- decoded$eligible[[i]]
      # Static origins leave the whole window for the destination.
      if (is.null(allowed)) allowed <- list(days, days)
      available <- allowed
      limits <- list()
      rows <- groups[[as.character(id)]]
      if (!is.null(policies)) {
        for (j in which(policies$id == id)) {
          a <- policies[j, ]
          if (strict && a$method == "reconcile") {
            next
          }
          lo <- allowed[[1]]
          hi <- allowed[[2]]
          if (!is.na(a$first)) {
            lo <- lo[lo >= a$late & lo <= a$early]
            hi <- hi[hi >= a$first & hi <= a$last]
          }
          if (!length(hi)) {
            next
          }
          if (a$method == "missing") {
            available <- list(
              setdiff(available[[1]], hi),
              setdiff(available[[2]], lo)
            )
            if (!length(available[[2]]) && !length(limits)) {
              method[i] <- "blocked"
              reason[i] <- a$reason
            }
            next
          }
          # Share adds evidence and cannot erase a direct assignment.
          target <- groups[[a$code]]
          if (!length(target)) {
            next
          }
          target_days <- entity_days(as.integer(a$code), days, idx)
          lo <- intersect(lo, target_days[[1]])
          hi <- intersect(hi, target_days[[2]])
          if (!length(hi)) {
            next
          }
          old <- limits[[a$code]]
          limits[[a$code]] <- list(union(old[[1]], lo), union(old[[2]], hi))
          rows <- union(rows, target)
        }
      }
      if (!length(rows)) {
        next
      }
      spans <- d[rows, ]
      spans$value <- spans$code
      best <- day_winner(spans, keys[i], days, available, limits)
      if (report && length(best$value) && length(limits)) {
        target <- unique(spans$id[spans$code == best$value & spans$id != id])
        target <- target[vapply(
          target,
          function(t) {
            evidence <- spans[spans$id == t & spans$code == best$value, ]
            length(
              day_winner(evidence, keys[i], days, available, limits)$value
            ) >
              0L
          },
          logical(1)
        )]
        rule <- which(
          policies$id == id & policies$code %in% as.character(target)
        )
        if (length(rule)) {
          method[i] <- policies$method[rule[1]]
          reason[i] <- policies$reason[rule[1]]
        }
      }
      if (isTRUE(best$ambiguous)) {
        amb[i] <- TRUE
      }
      if (length(best$value)) out[i] <- cast_code(best$value, col)
    }
  } else if (report) {
    patch <- idx$encode[[field]]
    j <- match(row, patch$id)
    ok <- !is.na(j)
    if (any(ok)) {
      method[ok] <- patch$method[j[ok]]
      reason[ok] <- patch$reason[j[ok]]
    }
  }
  if (report) {
    miss <- is.na(out) & method != "blocked"
    method[miss] <- "missing"
    reason[miss] <- if (timed) {
      "No dated destination code"
    } else {
      "No destination code"
    }
    unknown <- is.na(row)
    method[unknown] <- "unmatched"
    reason[unknown] <- if (dated) "No dated origin code" else "Unknown input"
    method[amb] <- "ambiguous"
    reason[amb] <- "Multiple possible matches"
  }
  list(
    value = out,
    row = row,
    method = method,
    reason = reason,
    ambiguous = amb,
    conflicts = conflicts
  )
}
