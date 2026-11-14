# UDISE+ scraping: list and download the per-year CSV tables published in the
# public repo gsidhu/udise-csv-data (PDF tables of the official UDISE+ reports,
# converted to CSV). Everything is cached under data/raw/udise/<year>/ so a
# second run makes no network requests.

suppressPackageStartupMessages({
  library(httr)
  library(jsonlite)
  library(dplyr)
})

UDISE_REPO_API <- "https://api.github.com/repos/gsidhu/udise-csv-data/contents"
UDISE_YEARS    <- c("2019-20", "2020-21", "2021-22")

#' List the CSV files for one UDISE+ year (cached as a JSON listing).
list_udise_files <- function(year, cache_dir = "data/raw/udise") {
  dir.create(file.path(cache_dir, year), recursive = TRUE, showWarnings = FALSE)
  listing <- file.path(cache_dir, year, "_listing.json")
  if (!file.exists(listing)) {
    url <- sprintf("%s/%s/csv_files", UDISE_REPO_API,
                   utils::URLencode(paste("UDISE", year), reserved = TRUE))
    res <- GET(url)
    stop_for_status(res)
    writeLines(content(res, as = "text", encoding = "UTF-8"), listing)
  }
  info <- fromJSON(listing)
  info <- info[grepl("\\.csv$", info$name, ignore.case = TRUE), ]
  tibble::tibble(year = year, file = info$name, url = info$download_url)
}

#' The repo listing returns some download URLs partly unencoded (spaces, curly
#' quotes, en dashes); normalise by decoding then percent-encoding each segment.
encode_url <- function(url) {
  parts <- strsplit(sub("^(https?://[^/]+)/(.*)$", "\\1\n\\2", url), "\n")[[1]]
  segs  <- strsplit(utils::URLdecode(parts[2]), "/")[[1]]
  paste0(parts[1], "/", paste(vapply(segs, utils::URLencode, "", reserved = TRUE),
                              collapse = "/"))
}

#' Download one file into the cache unless it is already there.
download_cached <- function(url, dest) {
  url <- encode_url(url)
  if (file.exists(dest) && file.size(dest) > 0) return(invisible(FALSE))
  res <- GET(url, write_disk(dest, overwrite = TRUE))
  if (http_error(res)) {
    unlink(dest)
    warning("Download failed (", status_code(res), "): ", url)
    return(invisible(FALSE))
  }
  invisible(TRUE)
}

#' Download all CSV tables for the given years. Returns a manifest tibble
#' (year, file, url, path, ok).
scrape_udise <- function(years = UDISE_YEARS, cache_dir = "data/raw/udise") {
  manifest <- bind_rows(lapply(years, list_udise_files, cache_dir = cache_dir))
  manifest$path <- file.path(cache_dir, manifest$year, manifest$file)
  for (i in seq_len(nrow(manifest))) {
    download_cached(manifest$url[i], manifest$path[i])
  }
  manifest$ok <- file.exists(manifest$path)
  manifest
}
