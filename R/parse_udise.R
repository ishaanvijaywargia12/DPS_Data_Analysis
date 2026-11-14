# Parse the UDISE+ report tables (PDF->CSV, so layouts vary) into tidy long
# format: state, year, indicator, value. The parser is layout-agnostic:
#   * a "state row" is any row whose first non-empty cell is a known state/UT
#     (or "India"), found with standardize_state();
#   * everything above the first state row is header; multi-level header cells
#     are forward-filled across merged columns and pasted into one label;
#   * every numeric cell of a state row becomes one observation.
# Every skipped file/row is written to the parse log, nothing is dropped silently.

suppressPackageStartupMessages({
  library(dplyr); library(tidyr); library(stringr); library(purrr); library(tibble)
})
source("R/clean_states.R")

# Normalised key used to match the "same" indicator across years (table
# numbers and page numbers change between UDISE+ reports, titles mostly do not).
indicator_key <- function(x) {
  norm_part <- function(p) {
    p |> str_to_lower() |>
      str_replace_all("[\u2013\u2014\u2212]", "-") |>
      str_replace_all("(\\d)\\s*to\\s*(\\d)", "\\1-\\2") |>
      str_replace_all("\\bmale\\b", "boys") |> str_replace_all("\\bfemale\\b", "girls") |>
      str_replace_all("[^a-z0-9]+", "")          # also repairs words split by PDF line breaks
  }
  vapply(str_split(x, fixed(" | ")),
         function(parts) paste(norm_part(parts), collapse = "|"), character(1))
}


read_raw_matrix <- function(path) {
  n <- max(count.fields(path, sep = ",", quote = "\"", blank.lines.skip = FALSE), na.rm = TRUE)
  d <- utils::read.csv(path, header = FALSE, colClasses = "character",
                       col.names = paste0("V", seq_len(n)), fill = TRUE,
                       blank.lines.skip = FALSE, encoding = "UTF-8", na.strings = character(0))
  m <- as.matrix(d)
  m[] <- str_squish(m)
  m
}

parse_num <- function(x) {
  x <- str_replace_all(x, "[,%\\s]", "")
  x[x %in% c("", "-", "--", "NA", "N/A", "NR")] <- NA
  suppressWarnings(as.numeric(x))
}

# Table title / id from the file name.
table_meta <- function(file) {
  base <- tools::file_path_sans_ext(file)
  base <- str_remove(base, "\\.csv$")                      # a few names end in .csv.csv
  id   <- str_extract(base, "^Table\\s+[0-9]+(\\.[0-9]+)?") |> str_squish()
  page <- str_extract(base, "page\\s*[0-9]+") |> str_extract("[0-9]+")
  title <- base |>
    str_remove("^Table\\s+[0-9]+(\\.[0-9]+)?\\s*") |>
    str_remove("\\(continued\\)") |>
    str_remove("\\s*-?\\s*page\\s*[0-9]+") |>
    str_remove(",?\\s*20[0-9]{2}-[0-9]{2}") |>
    str_remove_all("^[:\\s,]+|[\\s,]+$") |>
    str_squish()
  tibble(table_id = id, page = page, title = title)
}

is_numbering_row <- function(cells) {
  cells <- cells[nzchar(cells)]
  length(cells) > 0 && all(str_detect(cells, "^\\(\\s*\\d+(\\s*\\d+)?\\s*\\)$"))
}

fill_forward <- function(x) {
  for (i in seq_along(x)[-1]) if (!nzchar(x[i])) x[i] <- x[i - 1]
  x
}


#' Spread a header level whose labels are packed in consecutive cells starting
#' at the first data column over the full data span (see parse_udise_file).
spread_packed_level <- function(r, last_col) {
  pos <- which(nzchar(r))
  pos <- pos[pos > 1]
  k <- length(pos); span <- last_col - 1
  if (k >= 2 && pos[1] == 2 && all(diff(pos) == 1) && span %% k == 0 && span / k >= 2) {
    out <- rep("", length(r))
    out[2 + (seq_len(k) - 1) * (span / k)] <- r[pos]
    return(out)
  }
  r
}

#' Parse one file. Returns list(data = tibble, note = character).
parse_udise_file <- function(path, year) {
  meta <- table_meta(basename(path))
  m <- tryCatch(read_raw_matrix(path), error = function(e) NULL)
  if (is.null(m)) return(list(data = NULL, note = "unreadable csv", meta = meta))
  nc <- ncol(m)

  # state label & shift for rows like: "",India,,1489115,...
  lab <- standardize_state(m[, 1])
  shifted <- is.na(lab) & !nzchar(m[, 1]) & nc >= 2 & !is.na(standardize_state(m[, 2]))
  lab[shifted] <- standardize_state(m[shifted, 2])
  state_rows <- which(!is.na(lab))
  if (length(state_rows) == 0) return(list(data = NULL, note = "no state rows", meta = meta))

  vals <- m
  if (any(shifted)) vals[shifted, ] <- cbind(m[shifted, -1, drop = FALSE], "")
  first <- state_rows[1]

  body <- vals[state_rows, , drop = FALSE]
  states <- lab[state_rows]
  keep_cols <- which(seq_len(nc) > 1 &
                       apply(body, 2, function(col) any(!is.na(parse_num(col)))))
  if (length(keep_cols) == 0) return(list(data = NULL, note = "no numeric columns", meta = meta))
  last_col <- max(keep_cols)

  hdr_idx <- setdiff(seq_len(first - 1), which(apply(m, 1, is_numbering_row)))
  hdr <- m[hdr_idx, , drop = FALSE]
  if (length(hdr_idx) > 0) hdr[, 1] <- ""             # col 1 holds the state label, not data
  hdr <- hdr[apply(hdr, 1, function(r) any(nzchar(r))), , drop = FALSE]
  hdr <- matrix(hdr, ncol = nc)
  # The PDF->CSV conversion sometimes packs a merged header level (e.g. Primary,
  # Upper Primary, Elementary...) into consecutive cells instead of leaving them
  # above the first column of each group. Spread such a level evenly over the
  # data columns when that divides exactly; otherwise leave it as extracted.
  hdr <- t(apply(hdr, 1, spread_packed_level, last_col = last_col))
  if (nc == 1) hdr <- t(hdr)
  paths <- if (nrow(hdr) == 0) rep("", nc) else {
    filled <- t(apply(hdr, 1, fill_forward))
    if (nc == 1) filled <- t(filled)
    apply(filled, 2, function(col) {
      col <- col[nzchar(col)]
      paste(unique(col), collapse = " | ")
    })
  }
  paths <- str_remove_all(paths, "(^|\\s\\|\\s)(India\\s*/\\s*State\\s*/\\s*UT|State\\s*/\\s*UT)")
  paths <- str_remove(paths, "^\\s*\\|\\s*")

  hdrs <- ifelse(nzchar(paths[keep_cols]), paths[keep_cols], paste0("column ", keep_cols))
  # The PDF->CSV conversion often loses an upper header level (e.g. the
  # management type or social group). When one header path then repeats within
  # a file, number the repeats left to right so no column is lost or merged.
  hkey  <- indicator_key(hdrs)
  rep_n <- ave(seq_along(hdrs), hkey, FUN = seq_along)
  hdrs  <- ifelse(ave(rep_n, hkey, FUN = max) > 1, paste0(hdrs, " (group ", rep_n, ")"), hdrs)
  out <- map2_df(keep_cols, hdrs, function(j, h) {
    tibble(state = states, col_index = j, header = h,
           value = parse_num(body[, j]), raw = body[, j])
  })
  out <- out |> mutate(year = year, table_id = meta$table_id, page = meta$page,
                       title = meta$title, file = basename(path))
  list(data = out, note = "ok", meta = meta)
}

#' Parse every file in the manifest -> list(long, log).
parse_udise_all <- function(manifest) {
  res <- pmap(list(manifest$path, manifest$year), function(p, y) {
    r <- parse_udise_file(p, y); r$year <- y; r$file <- basename(p); r
  })
  log <- map_df(res, function(r) tibble(
    year = r$year, file = r$file, status = r$note,
    n_rows = if (is.null(r$data)) 0L else nrow(r$data),
    n_states = if (is.null(r$data)) 0L else n_distinct(r$data$state),
    n_columns = if (is.null(r$data)) 0L else n_distinct(r$data$col_index)))
  long <- map_df(res, "data")
  list(long = long, log = log)
}
