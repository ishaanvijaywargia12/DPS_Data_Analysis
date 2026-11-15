# Step 5: build the self-contained data bundle for the Shiny dashboard in app/.
# Only existing project outputs are used (no new datasets). Run: Rscript 05_app_data.R
suppressMessages({ library(dplyr); library(tidyr); library(readr); library(stringr); library(sf) })
source("R/clean_states.R"); source("R/parse_udise.R"); source("R/analysis_vars.R"); source("R/geo.R")
dir.create("app/data", recursive = TRUE, showWarnings = FALSE)

u    <- read_csv("data/processed/udise_long.csv.gz", show_col_types = FALSE)
cat_ <- read_csv("data/processed/indicator_catalog.csv", show_col_types = FALSE)
ap   <- read_csv("data/processed/analysis_panel.csv", show_col_types = FALSE)
src  <- read_csv("output/analysis_variable_sources.csv", show_col_types = FALSE)
dps  <- read_csv("data/processed/dps_branches.csv", show_col_types = FALSE)

# ---- 1. files copied unchanged
file.copy("data/processed/analysis_panel.csv", "app/data/analysis_panel.csv", overwrite = TRUE)
file.copy("data/processed/udise_long.csv.gz",  "app/data/udise_long.csv.gz",  overwrite = TRUE)
write_csv(dps |> select(School_Name, state, Website, source), "app/data/dps_branches.csv")
dir.create("app/data/reference", showWarnings = FALSE)
for (f in c("regression_coefficients", "regression_diagnostics", "anova_summary", "anova_tukey"))
  file.copy(file.path("output", paste0(f, ".csv")), file.path("app/data/reference", paste0(f, ".csv")), overwrite = TRUE)

# ---- 2. national (India row) values for the core analysis variables
nat <- src |> inner_join(filter(u, state == "India"), by = c("indicator", "year")) |>
  select(var, year, value) |> bind_rows(
    # enrolment denominator comes from the same sources file
    tibble(var = character(), year = character(), value = numeric()))
nat <- pivot_wider(nat, names_from = var, values_from = value)
n_dps <- nrow(filter(dps, !is.na(state)))
# The 2021-22 India enrolment cell is not in the source table (garbled header), so
# national enrolment = sum over the 36 states/UTs for every year (the state sums
# match the published India totals, see RESULTS.md validation).
enrol_sum <- ap |> group_by(year) |> summarise(enrolment_total = sum(enrolment_total), .groups = "drop")
india_enrol <- nat$enrolment_total[match(enrol_sum$year, nat$year)]
cat("state-sum vs India-row enrolment (rel. gap):", signif(abs(enrol_sum$enrolment_total / india_enrol - 1), 3), "\n")
nat <- nat |> select(-enrolment_total) |> left_join(enrol_sum, by = "year") |> mutate(
  dps_branches = n_dps,
  dps_per_million_students = dps_branches / (enrolment_total / 1e6),
  infra_index = rowMeans(across(all_of(INFRA_VARS)), na.rm = FALSE)) |>
  arrange(year)
write_csv(nat, "app/data/national_core.csv")

# ---- 3. extended UDISE+ indicators: rate-type series defined identically in
#         all 3 years for all 36 states/UTs (and not already a core variable)
u$key <- indicator_key(u$indicator)
core_keys <- unique(indicator_key(src$indicator))
ext_keys <- cat_ |> filter(n_years == 3, unit == "rate", n_states == 36, !indicator_key %in% core_keys) |>
  pull(indicator_key)
ext <- u |> filter(key %in% ext_keys, unit == "rate") |>
  group_by(key) |>
  mutate(label_full = indicator[which.max(year == "2021-22")]) |> ungroup()
lab <- ext |> distinct(key, label_full) |>
  mutate(label = vapply(str_split(label_full, fixed(" | ")), function(p)
    str_squish(paste(if (length(p) > 1) p[-1] else p, collapse = " | ")), character(1)))
# disambiguate any duplicate short labels by prefixing the table title
dupe <- lab$label %in% lab$label[duplicated(lab$label)]
lab$label[dupe] <- paste0(str_trunc(word(lab$label_full[dupe], 1, sep = fixed(" | ")), 40), " | ", lab$label[dupe])
stopifnot(!anyDuplicated(lab$label))
ext <- ext |> inner_join(select(lab, key, label), by = "key") |>
  group_by(key, state, year) |> slice(1) |> ungroup() |>
  select(key, label, state, year, value)
saveRDS(ext, "app/data/extended_indicators.rds")

# ---- 4. state polygons as plain coordinates (no sf needed at run time)
st <- load_india_states()
polys <- lapply(split(st, st$state), function(g) {
  xy <- st_coordinates(g)                      # X, Y, L1 (ring), L2 (polygon), L3
  pieces <- split(as.data.frame(xy[, c("X", "Y")]), paste(xy[, "L3"], xy[, "L2"], xy[, "L1"]))
  out <- do.call(rbind, lapply(pieces, function(p) rbind(p, c(NA_real_, NA_real_))))
  data.frame(x = out$X, y = out$Y)
})
saveRDS(polys, "app/data/state_polygons.rds")

cat("core variables:", ncol(ap), "analysis columns; national rows:", nrow(nat), "\n")
cat("extended indicators:", n_distinct(ext$key), "series;", nrow(ext), "state-year values\n")
cat("polygons:", length(polys), "states;", sum(vapply(polys, nrow, 1L)), "coordinate rows\n")
print(file.info(list.files("app/data", full.names = TRUE, recursive = TRUE))[, "size", drop = FALSE])
