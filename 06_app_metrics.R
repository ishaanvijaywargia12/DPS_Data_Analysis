# Step 6: every number quoted in RESULTS.md section 7 (dashboard). Run: Rscript 06_app_metrics.R > output/app_metrics.txt
suppressMessages({ library(dplyr) })
for (f in c("data_prep.R", "models.R")) source(file.path("app/R", f))
D <- load_app_data("app/data")
app <- readLines("app/app.R")
top <- sum(grepl("^  nav_panel\\(", app)); nested <- sum(grepl("^      nav_panel\\(", app))
cat("top-level tabs:", top, "| sub-tabs (Compare, Model):", nested, "\n")
cat("interactive plot outputs (renderPlotly):", sum(grepl("renderPlotly", app)), "| DT tables (renderDT):", sum(grepl("renderDT", app)), "\n")
cat("indicators selectable:", nrow(D$catalog), "(core", sum(D$catalog$group == "Core analysis variables"),
    "+ extended UDISE+ rate series", sum(D$catalog$group != "Core analysis variables"), ")\n")
cat("states/UTs:", length(D$states), "| years:", length(D$years), "| state-year-indicator values in dashboard (incl. national):", nrow(D$ind),
    "| of which state-level:", sum(D$ind$state != "India"), "\n")
cat("analysis panel rows:", nrow(D$panel), "| DPS branches:", nrow(D$dps), "| model predictors:", length(MODEL_PREDICTORS),
    "| outcomes:", length(MODEL_OUTCOMES), "\n")
u <- readr::read_csv("app/data/udise_long.csv.gz", show_col_types = FALSE, progress = FALSE)
cat("Data tab datasets: 4 | rows:", nrow(D$panel), "/", nrow(D$ind), "/", nrow(D$dps), "/", nrow(u), "\n")
cat("committed regression specs reproducible in the Model tab:", n_distinct(D$ref$coefs$spec), "specs x", n_distinct(D$ref$coefs$outcome), "outcomes\n")
cat("lines of app code (app.R + app/R):", sum(lengths(lapply(c("app/app.R", list.files("app/R", full.names = TRUE)), readLines))), "\n")
cat("app data bundle size (MB):", round(sum(file.info(list.files("app/data", recursive = TRUE, full.names = TRUE))$size) / 1e6, 2), "\n")
m <- jsonlite::read_json("app/manifest.json"); cat("manifest: packages", length(m$packages), "files", length(m$files), "\n")
mx <- 0
for (o in names(MODEL_OUTCOMES)) for (a in list(list(), list(only_dps_states = TRUE), list(exclude_delhi = TRUE), list(sample = POOLED))) {
  r <- do.call(fit_model, c(list(D$panel, o, DEFAULT_PREDICTORS), a)); mx <- max(mx, compare_with_reference(r, D$ref$coefs)$max_abs_diff) }
cat("max abs diff, 12 committed regression fits (estimate, robust SE, robust p, OLS p):", signif(mx, 3), "\n")
