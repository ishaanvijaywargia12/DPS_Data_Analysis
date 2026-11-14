# Step 1 (entry point): scrape (cached) -> parse -> tidy panel. Run: Rscript Web_Scraping_DA.R
# Refactored from the original single script (kept in legacy/Web_Scraping_DA_original.R).
source("R/scrape_udise.R"); source("R/scrape_dps.R")
source("R/parse_udise.R"); source("R/build_panel.R")
dir.create("data/processed", showWarnings = FALSE, recursive = TRUE)

manifest <- scrape_udise()
parsed   <- parse_udise_all(manifest)
readr::write_csv(parsed$log, "data/processed/parse_log.csv")

built <- build_udise_panel(parsed)
panel <- built$panel |>
  group_by(indicator_key) |> mutate(indicator = first(indicator)) |> ungroup()
readr::write_csv(built$cleaning_log, "data/processed/cleaning_log.csv")
readr::write_csv(select(panel, state, year, indicator, value, unit, table_id, source_file),
                 "data/processed/udise_long.csv.gz")
cat_ <- indicator_catalog(panel)
readr::write_csv(cat_, "data/processed/indicator_catalog.csv")

# DPS branches with standardised states
dps <- scrape_dps()
unm <- unmapped_states(dps$State_raw)
dps <- dps |> mutate(state = standardize_state(State_raw))
readr::write_csv(dps, "data/processed/dps_branches.csv")
message("DPS raw state spellings -> unmapped: ", length(unm))
