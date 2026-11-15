#!/usr/bin/env bash
# Reproduce everything from the cached raw data (delete data/raw to re-download).
set -euo pipefail
Rscript Web_Scraping_DA.R                      # scrape/cache -> parse -> tidy panel
Rscript 02_analysis.R > output/analysis_log.txt   # regression, ANOVA + Tukey, trends
Rscript 03_metrics.R  > output/metrics.txt        # every count quoted in RESULTS.md
Rscript 05_app_data.R > /dev/null 2>&1          # data bundle for the Shiny dashboard (app/data)
Rscript 04_readme_figure.R                     # figure for README
quarto render report.qmd && mkdir -p docs && cp report.html docs/index.html
