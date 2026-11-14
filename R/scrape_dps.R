# DPS branch scraping (dpsfamily.org list pages 1-10). Raw HTML is cached in
# data/raw/dps/. If the live site is unavailable (it returned HTTP 500 on the
# day this was rebuilt) the Internet Archive's closest snapshot is used and the
# source of every page is recorded in data/raw/dps/_sources.csv.

suppressPackageStartupMessages({
  library(httr)
  library(rvest)
  library(dplyr)
  library(stringr)
  library(purrr)
})

DPS_BASE_URL <- "https://dpsfamily.org/school-in-india"
DPS_PAGES    <- 1:10

fetch_dps_page <- function(page_num, cache_dir = "data/raw/dps") {
  dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
  dest <- file.path(cache_dir, sprintf("page%02d.html", page_num))
  src  <- file.path(cache_dir, "_sources.csv")
  if (file.exists(dest) && file.size(dest) > 0) return(dest)

  url  <- paste0(DPS_BASE_URL, page_num, ".html")
  res  <- tryCatch(GET(url, user_agent("Mozilla/5.0"), timeout(30)),
                   error = function(e) NULL)
  used <- url
  if (is.null(res) || status_code(res) != 200) {
    # Fall back to the closest Internet Archive snapshot that has the page.
    avail <- tryCatch(
      jsonlite::fromJSON(rawToChar(GET(
        "https://archive.org/wayback/available", query = list(url = sub("^https://", "", url)),
        timeout(30))$content)),
      error = function(e) NULL)
    snap <- avail$archived_snapshots$closest
    if (is.null(snap) || !isTRUE(snap$available)) {
      message("DPS page ", page_num, ": live site down and no archive snapshot")
      return(NA_character_)
    }
    used <- sub("(/web/\\d+)/", "\\1id_/", snap$url)   # raw snapshot, no wayback toolbar
    res  <- GET(used, timeout(60))
    if (status_code(res) != 200) return(NA_character_)
  }
  writeBin(content(res, as = "raw"), dest)
  line <- data.frame(page = page_num, source_url = used, fetched = format(Sys.time(), "%Y-%m-%d"))
  utils::write.table(line, src, sep = ",", row.names = FALSE,
                     col.names = !file.exists(src), append = file.exists(src), qmethod = "double")
  dest
}

#' Parse one cached DPS list page into a tibble (School_ID, School_Name, State, Website).
extract_dps <- function(path) {
  rows <- read_html(path) |> html_elements("tr.tabebggreen.txt2")
  map_df(rows, function(row) {
    tds <- html_elements(row, "td")
    cell <- function(i) if (length(tds) >= i) str_squish(html_text(tds[i], trim = TRUE)) else NA_character_
    site <- if (length(tds) >= 5) html_attr(html_element(tds[5], "a"), "href") else NA_character_
    tibble::tibble(School_ID = cell(2), School_Name = cell(3), State_raw = cell(4),
                   Website = str_trim(site))
  })
}

#' Scrape all DPS pages (cached) and return one tibble of branches.
#' Branches that the live/archived pages no longer list but that were scraped
#' into the original committed dataset are added back (source = "legacy_csv"),
#' so the branch count is never silently lower than the original 177.
scrape_dps <- function(pages = DPS_PAGES, cache_dir = "data/raw/dps",
                       legacy_csv = "Dataset/final_merged_dataset.csv") {
  paths <- vapply(pages, fetch_dps_page, character(1), cache_dir = cache_dir)
  paths <- paths[!is.na(paths)]
  scraped <- bind_rows(lapply(paths, extract_dps)) |>
    filter(grepl("^[0-9]+$", School_ID)) |>
    distinct(School_ID, .keep_all = TRUE) |>
    mutate(School_ID = as.integer(School_ID), source = "scraped")
  if (!is.null(legacy_csv) && file.exists(legacy_csv)) {
    legacy <- readr::read_csv(legacy_csv, show_col_types = FALSE) |>
      transmute(School_ID = as.integer(School_ID), School_Name, State_raw = State,
                Website, source = "legacy_csv") |>
      filter(!School_ID %in% scraped$School_ID)
    scraped <- bind_rows(scraped, legacy)
  }
  arrange(scraped, School_ID)
}
