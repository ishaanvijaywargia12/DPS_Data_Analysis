# Curated, cross-year-harmonised analysis variables. Titles/headers drift
# between UDISE+ reports, so each variable is defined by a regex that must match
# exactly ONE indicator per year (asserted below). Every pick was checked
# against the raw CSV rows (see verify_vars() / RESULTS.md).

suppressMessages({ library(dplyr); library(tidyr); library(stringr) })
source("R/clean_states.R")

ANALYSIS_VARS <- tribble(
  ~var, ~label, ~regex,
  # outcomes -------------------------------------------------------------
  "ger_sec", "Secondary GER, all social groups, total (%)",
    "Gross Enrolment Ratio.*All Social Groups \\| Secondary \\(9-10\\) \\| Total$",
  "dropout_sec", "Secondary dropout rate, total (%)",
    "^Dropout\\s+Rate.*\\| Secondary \\(9-10\\) \\| Total$",
  "transition_sec_hs", "Secondary to higher-secondary transition rate, total (%)",
    "^Transition Rate.*Secondary to Higher Secondary.*\\| Total$",
  # controls -------------------------------------------------------------
  "ptr_sec", "Pupil-teacher ratio, secondary",
    "Pupil Teacher Ratio \\(PTR\\) \\| Secondary \\(9-10\\)$",
  "elec", "Schools with functional electricity (%)",
    "\\| (% of|Percentage of) Schools with functional electricity connection \\| All",
  "water", "Schools with functional drinking water (%)",
    "\\| (% of|Percentage of) Schools with functional drinking water facility \\| All",
  "girls_toilet", "Girls'/co-ed schools with functional girls' toilet (%)",
    "\\| (% of|Percentage of) Girls.* Schools with functional girl.s toilet facility \\| All",
  "computer", "Schools with computer facility (%)",
    "\\| (% of|Percentage of) Schools with computer facility \\| All",
  "internet", "Schools with internet (%)",
    "\\| (% of|Percentage of) Schools with internet facility( available)? \\| All",
  "handwash", "Schools with hand-wash facility (%)",
    "\\| (% of|Percentage of) Schools with hand wash facility \\| All"
)
INFRA_VARS <- c("elec", "water", "girls_toilet", "computer", "internet", "handwash")

# total enrolment (pre-primary to 12) = DPS-density denominator; the 2021-22
# table's header is garbled in the source CSV, so its first column (the total)
# is selected by its label; validated against the India total in verify step.
ENROL_REGEX <- c(
  "2019-20" = "Enrolment . all types of management \\| Total \\(Pre-primary to 12\\)$",
  "2020-21" = "^Enrolment of students by school management and level of school education \\| Total \\(Pre-primary to 12\\)$",
  "2021-22" = "^Enrolment of students by school management and level of school education \\| Table 5\\.1: Enrolment of students by school management and level of school education, 2021-22$")

pick_one <- function(panel, year, regex, what) {
  hit <- panel |> filter(.data$year == !!year, state != "India", str_detect(indicator, regex))
  inds <- unique(hit$indicator)
  if (length(inds) != 1) stop(what, " ", year, ": regex matched ", length(inds), " indicators")
  hit |> transmute(state, year, value, indicator)
}

build_analysis_panel <- function(panel, dps) {
  years <- sort(unique(panel$year))
  vars <- bind_rows(lapply(seq_len(nrow(ANALYSIS_VARS)), function(i) {
    bind_rows(lapply(years, function(y)
      pick_one(panel, y, ANALYSIS_VARS$regex[i], ANALYSIS_VARS$var[i]))) |>
      mutate(var = ANALYSIS_VARS$var[i])
  }))
  enrol <- bind_rows(lapply(years, function(y) pick_one(panel, y, ENROL_REGEX[[y]], "enrolment"))) |>
    transmute(state, year, var = "enrolment_total", value, indicator)
  src <- bind_rows(vars, enrol)
  wide <- src |> select(state, year, var, value) |> pivot_wider(names_from = var, values_from = value)

  dps_n <- dps |> filter(!is.na(state)) |> count(state, name = "dps_branches")
  wide |>
    left_join(dps_n, by = "state") |>
    mutate(dps_branches = coalesce(dps_branches, 0L),
           dps_per_million_students = dps_branches / (enrolment_total / 1e6),
           infra_index = rowMeans(across(all_of(INFRA_VARS)), na.rm = FALSE)) |>
    left_join(STATE_REGIONS, by = "state") |>
    arrange(state, year) |>
    structure(sources = distinct(src, var, year, indicator))
}
