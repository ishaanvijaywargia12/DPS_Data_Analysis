# Turn parsed UDISE+ tables into the tidy panel: state, year, indicator, value.
# Cleaning decisions are logged to data/processed/cleaning_log.csv.

suppressPackageStartupMessages({ library(dplyr); library(tidyr); library(stringr); library(purrr) })
source("R/clean_states.R")

# Normalised key used to match the "same" indicator across years (table
# numbers and page numbers change between UDISE+ reports, titles mostly do not).
indicator_key <- function(x) {
  x |> str_to_lower() |> str_replace_all("[–—−]", "-") |>
    str_replace_all("[^a-z0-9]+", " ") |> str_squish()
}

# Heuristic: additive quantities (counts) vs ratios/rates/percentages.
classify_unit <- function(title, header) {
  txt <- str_to_lower(paste(title, header))
  is_rate <- str_detect(txt, "percentage|ratio|rate|index|per school|per cent|%")
  is_count <- str_detect(str_to_lower(title),
                         "^(number of|enrolment of|population|new admission|enrolment)")
  ifelse(is_count & !is_rate, "count", "rate")
}

build_udise_panel <- function(parsed, cleaning_log = list()) {
  log_add <- function(step, n, detail) {
    cleaning_log[[length(cleaning_log) + 1]] <<- tibble(step = step, n = n, detail = detail)
  }
  long <- parsed$long |>
    mutate(indicator_key = indicator_key(paste(title, header, sep = " | ")),
           label = paste(title, header, sep = " | "))

  # 1. Same indicator appearing in several tables of one year -> keep distinct
  #    by suffixing the table id (only then); exact duplicates of one table
  #    (e.g. a repeated "India" row) are dropped and logged.
  dups <- long |> count(year, file, col_index, state) |> filter(n > 1)
  log_add("duplicate state rows inside one table column dropped (first kept)",
          sum(dups$n - 1), "mostly repeated 'India' total rows in 2021-22 sub-tables")
  long <- long |> distinct(year, file, col_index, state, .keep_all = TRUE)

  coll <- long |> distinct(year, indicator_key, file, col_index) |>
    count(year, indicator_key) |> filter(n > 1)
  long <- long |>
    left_join(coll |> mutate(collide = TRUE), by = c("year", "indicator_key")) |>
    mutate(collide = coalesce(collide, FALSE),
           pg = ifelse(is.na(page), "", paste0(" p", page)),
           indicator_key = ifelse(collide, paste0(indicator_key, " [", str_to_lower(table_id), pg, "]"), indicator_key),
           label = ifelse(collide, paste0(label, " [", table_id, pg, "]"), label))
  log_add("indicators disambiguated with table id (same title+header in several tables of a year)",
          sum(long$collide & !duplicated(paste(long$year, long$indicator_key))), "see indicator labels with [Table x.y]")

  # still non-unique (identical title, header, table id across pages)? keep first
  still <- long |> count(year, indicator_key, state) |> filter(n > 1)
  log_add("remaining duplicate (year, indicator, state) rows dropped (first kept)", sum(still$n - 1), "identical title+header+table across pages")
  long <- long |> distinct(year, indicator_key, state, .keep_all = TRUE)

  # 2. Non-numeric cells
  n_na <- sum(is.na(long$value))
  log_add("non-numeric / empty state-row cells dropped", n_na, "e.g. '#', '-', stray header text")
  long <- long |> filter(!is.na(value))

  # 3. unit type
  long <- long |> mutate(unit = classify_unit(title, header))

  # 4. 2019-20 reports Dadra & Nagar Haveli and Daman & Diu separately (merged
  #    from 2020). Count indicators are summed; ratios cannot be recombined
  #    without weights, so they are set missing for the merged UT in 2019-20.
  sep <- long |> filter(state %in% c("Dadra and Nagar Haveli", "Daman and Diu"))
  merged <- sep |>
    group_by(year, indicator_key, label, unit, table_id, file) |>
    summarise(n_parts = n(), value = sum(value), .groups = "drop") |>
    filter(unit == "count", n_parts == 2) |>
    mutate(state = DNHDD)
  log_add("2019-20 DNH + Daman & Diu: count indicators summed into merged UT", nrow(merged), "")
  log_add("2019-20 DNH / Daman & Diu rows replaced (ratio indicators left missing for merged UT)",
          nrow(sep), "")
  long <- long |> filter(!state %in% c("Dadra and Nagar Haveli", "Daman and Diu")) |>
    bind_rows(merged |> select(any_of(names(long))))

  panel <- long |>
    transmute(state, year, indicator = label, indicator_key, value, unit, table_id,
              source_file = file)
  list(panel = panel, cleaning_log = bind_rows(cleaning_log))
}

indicator_catalog <- function(panel) {
  states36 <- STATE_REGIONS$state
  panel |> filter(state %in% states36) |>
    group_by(indicator_key) |>
    summarise(indicator = first(indicator), unit = first(unit),
              n_years = n_distinct(year), n_states = n_distinct(state),
              n_obs = n(), complete_36x3 = (n_obs == 36 * 3),
              .groups = "drop")
}
