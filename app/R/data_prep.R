# Data loading and preparation for the dashboard. Pure functions, no Shiny
# dependency, so they can be unit-tested (tests/testthat).
suppressPackageStartupMessages({ library(dplyr); library(tidyr); library(readr); library(tibble) })

CORE_VARS <- tribble(
  ~id, ~label,
  "ger_sec", "Secondary GER (%)",
  "dropout_sec", "Secondary dropout rate (%)",
  "transition_sec_hs", "Secondary to higher-secondary transition (%)",
  "ptr_sec", "Pupil-teacher ratio, secondary",
  "infra_index", "Infrastructure index (mean of 6 facility indicators)",
  "elec", "Schools with functional electricity (%)",
  "water", "Schools with functional drinking water (%)",
  "girls_toilet", "Girls'/co-ed schools with girls' toilet (%)",
  "computer", "Schools with computer facility (%)",
  "internet", "Schools with internet (%)",
  "handwash", "Schools with hand-wash facility (%)",
  "enrolment_total", "Total enrolment (pre-primary to 12)",
  "dps_branches", "DPS branches (count)",
  "dps_per_million_students", "DPS branches per million students")

# Headline indicators for the Overview KPI row
KPI_IDS <- c("ger_sec", "dropout_sec", "transition_sec_hs", "ptr_sec", "infra_index", "dps_per_million_students")

load_app_data <- function(dir = "data") {
  rd <- function(f) readr::read_csv(file.path(dir, f), show_col_types = FALSE, progress = FALSE)
  panel <- rd("analysis_panel.csv")
  nat   <- rd("national_core.csv")
  ext   <- readRDS(file.path(dir, "extended_indicators.rds"))

  ext_cat <- ext |> distinct(key, label) |> arrange(label) |>
    mutate(id = sprintf("ext%03d", row_number()))
  ext <- ext |> inner_join(select(ext_cat, key, id), by = "key")

  core_long <- panel |>
    select(state, year, all_of(CORE_VARS$id)) |>
    pivot_longer(-c(state, year), names_to = "id", values_to = "value")
  nat_long <- nat |> select(year, all_of(CORE_VARS$id)) |>
    pivot_longer(-year, names_to = "id", values_to = "value") |> mutate(state = "India")

  catalog <- bind_rows(
    CORE_VARS |> mutate(group = "Core analysis variables"),
    ext_cat |> select(id, label) |> mutate(group = "UDISE+ extended rate series"))
  ind <- bind_rows(core_long, nat_long, select(ext, state, year, id, value))

  list(panel = panel, national = nat, ind = ind, catalog = catalog,
       dps = rd("dps_branches.csv"),
       polys = readRDS(file.path(dir, "state_polygons.rds")),
       ref = list(coefs = rd("reference/regression_coefficients.csv"),
                  diag = rd("reference/regression_diagnostics.csv"),
                  anova = rd("reference/anova_summary.csv"),
                  tukey = rd("reference/anova_tukey.csv")),
       years = sort(unique(panel$year)),
       states = sort(unique(panel$state)),
       dir = dir)
}

#' grouped choices for selectInput: list(group = c(label = id))
indicator_choices <- function(catalog) {
  lapply(split(catalog, factor(catalog$group, unique(catalog$group))),
         function(g) setNames(g$id, g$label))
}

indicator_label <- function(catalog, id) catalog$label[match(id, catalog$id)]

#' State values (India row excluded) of one indicator in one year.
state_values <- function(ind, id, year) {
  ind |> filter(.data$id == !!id, .data$year == !!year, state != "India") |>
    select(state, value)
}

#' National value (India row) of one indicator by year.
national_values <- function(ind, id) {
  ind |> filter(.data$id == !!id, state == "India") |> select(year, value) |> arrange(year)
}

#' KPI table: national value in `year`, change vs the previous year (if any).
kpi_table <- function(national, ids = KPI_IDS, year) {
  yrs <- sort(national$year)
  i <- match(year, yrs)
  prev <- if (i > 1) yrs[i - 1] else NA_character_
  tibble(id = ids,
         value = unname(unlist(national[national$year == year, ids])),
         previous = if (is.na(prev)) rep(NA_real_, length(ids)) else unname(unlist(national[national$year == prev, ids])),
         previous_year = prev) |>
    mutate(change = value - previous)
}

#' Value, national value and rank (1 = highest among states with data) of a
#' state for several indicators and all years.
state_vs_national <- function(ind, state, ids) {
  st  <- ind |> filter(.data$state == !!state, id %in% ids) |> select(id, year, state_value = value)
  nat <- ind |> filter(.data$state == "India", id %in% ids) |> select(id, year, national = value)
  rk  <- ind |> filter(.data$state != "India", id %in% ids, !is.na(value)) |>
    group_by(id, year) |> mutate(rank = rank(-value, ties.method = "min"), n_ranked = n()) |>
    ungroup() |> filter(.data$state == !!state) |> select(id, year, rank, n_ranked)
  st |> left_join(nat, by = c("id", "year")) |> left_join(rk, by = c("id", "year")) |>
    arrange(match(id, ids), year)
}

#' Two indicators for all states in one year, wide, for the scatter plot.
scatter_data <- function(ind, x_id, y_id, year) {
  a <- state_values(ind, x_id, year) |> rename(x = value)
  b <- state_values(ind, y_id, year) |> rename(y = value)
  inner_join(a, b, by = "state") |> filter(!is.na(x), !is.na(y))
}

#' OLS line y ~ x with summary stats.
scatter_fit <- function(d) {
  if (nrow(d) < 3 || sd(d$x) == 0) return(NULL)
  f <- lm(y ~ x, data = d); s <- summary(f)
  list(fit = f, n = nrow(d), slope = unname(coef(f)[2]), intercept = unname(coef(f)[1]),
       r = cor(d$x, d$y), r2 = s$r.squared, p = s$coefficients[2, 4])
}
