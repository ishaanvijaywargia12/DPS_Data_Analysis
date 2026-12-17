# Education Performance Analytics: UDISE+ and DPS branches

A reproducible R pipeline that scrapes three years of Indian school statistics (UDISE+ 2019-20 to 2021-22, all 36 states/UTs) and the list of Delhi Public School (DPS) branches, validates the data, and tests whether states with more DPS branches have better secondary-school outcomes. They do not, as far as this data can tell: the main finding is null, reported with its checks. Results are written up in a Quarto report and an R Shiny dashboard.

![R](https://img.shields.io/badge/R-4.6-blue) ![tests](https://img.shields.io/badge/testthat%20%2B%20shinytest2-302%20expectations-informational) ![Quarto](https://img.shields.io/badge/report-Quarto-lightgrey)

![DPS density and dropout by state](figures/readme_maps.png)

**Read the report: https://ishaanvijaywargia12.github.io/DPS_Data_Analysis/**

## Highlights

- **395 UDISE+ tables parsed with 0 failures** into a tidy panel of 151,571 state-year-indicator values and 3,021 indicator series (234 defined identically in all 3 years).
- **Parser validated against national totals:** for 2,789 count series, the 36 state values sum to the India total within 0.0021%.
- **Null main result, tested with care:** DPS branch density shows no detectable association with secondary GER, dropout or transition (OLS with HC3-robust errors, Holm-adjusted p = 1.00 for all three). Pupil-teacher ratio and infrastructure do relate to dropout and transition (R² up to 0.35).
- **Shiny dashboard** with 5 tabs over 134 indicators; its in-app regression reproduces the report's committed results to within 1e-13. Backed by **302 testthat + shinytest2 expectations, 0 failures**.

## What it does

1. **Scrape and cache.** Downloads the UDISE+ report tables (PDF-to-CSV conversions in the public `gsidhu/udise-csv-data` repo, via the GitHub API) and the DPS branch list pages, caching everything under `data/raw/` so re-runs work offline.
2. **Parse and tidy.** Turns every table into a long `state, year, indicator, value, unit, table_id, source_file` panel, standardises state names with a lookup table, merges Dadra & Nagar Haveli and Daman & Diu for 2019-20, and logs every dropped or changed row in `data/processed/cleaning_log.csv`.
3. **Validate.** Checks state sums against India totals for every additive series, and hand-checks the 10 modelling variables against raw rows.
4. **Analyse** (2021-22, n = 36 states/UTs):
   - Q1 regression: `outcome ~ DPS branches per million students + secondary PTR + infrastructure index`.
   - Q2 one-way ANOVA by six regions, with Tukey HSD and assumption checks.
   - Q3 per-state trends from 2019-20 to 2021-22.
5. **Report and explore.** A Quarto report with 15 figures and an R Shiny dashboard over the same data.

It also corrects the original version of this project, which counted "26 states" with DPS branches. Those were 26 spellings (`Maharastra`, `MAHARASHTRA`, `Rajastahn`, `Uttrakhand` and others) of 23 states/UTs.

## Architecture

```mermaid
flowchart TD
    subgraph sources ["Sources, cached in data/raw"]
        U["UDISE+ tables 2019-20 to 2021-22<br/>395 CSV files"]
        D["DPS branch list pages<br/>Internet Archive snapshots"]
        G["State boundary polygons"]
    end
    U --> P["Parser + state-name lookup<br/>R/parse_udise.R, R/clean_states.R"]
    P --> L["Tidy long panel<br/>151,571 values, 3,021 series"]
    L --> V["Validation<br/>state sums vs India totals"]
    D --> B["DPS branches<br/>177 in 23 states/UTs"]
    L --> A["Analysis panel<br/>36 states/UTs x 3 years"]
    B --> A
    A --> M["OLS with HC3 + Holm<br/>ANOVA + Tukey, trends"]
    M --> R["Quarto report<br/>15 figures"]
    M --> S["Shiny dashboard<br/>5 tabs, 134 indicators"]
    G --> R
    G --> S
    T["testthat + shinytest2<br/>302 expectations"] -->|"checks"| S
```

- **Cache first, then compute.** Scrapers write to `data/raw/` and skip files that are already there, so `./run_all.sh` rebuilds every output from the cache in about 47 seconds; delete `data/raw/` to re-download.
- **Pinned environment.** `renv.lock` (R 4.6.2) pins every package version.
- **Robust inference for a small n.** HC3-robust standard errors, Holm correction across the three DPS tests, and three sensitivity fits (only states with a branch, excluding Delhi, pooled 3 years with year effects and state-clustered errors).
- **Check the ANOVA's assumptions.** Levene, Welch and Kruskal-Wallis alongside the classic F-test, because the region groups are small (3 to 8 states).
- **The dashboard is a client of the analysis, not a copy.** `05_app_data.R` builds a self-contained bundle in `app/data/` from the processed data and committed outputs, and the tests compare the app's models against `output/*.csv`.
- **Missing values stay missing.** Ratios for the merged 2019-20 UT are left empty rather than imputed.

## Results

| Result | Value | How it was measured | Evidence |
|---|---|---|---|
| UDISE+ files parsed | 395 (110 / 119 / 166 by year), 0 failures | `Rscript 03_metrics.R` | [output/metrics.txt](output/metrics.txt), [data/processed/parse_log.csv](data/processed/parse_log.csv) |
| Tidy panel | 36 states/UTs x 3 years; 151,571 observations; 3,021 series, 234 in all 3 years | same | [output/metrics.txt](output/metrics.txt) |
| Parser validation | 2,789 count series; max gap between state sum and India total 0.0021% | same | [output/metrics.txt](output/metrics.txt) |
| DPS branches | 177 (176 scraped, 1 restored from the original dataset) in 23 states/UTs | same | [data/processed/dps_branches.csv](data/processed/dps_branches.csv) |
| DPS density vs outcomes | Coefficients 0.57 (GER), 0.19 (dropout), 0.57 (transition); robust p 0.661 / 0.782 / 0.602; Holm p 1.00; all 95% CIs include 0 | OLS, HC3 errors, 2021-22, n = 36. `Rscript 02_analysis.R` | [output/regression_dps_holm.csv](output/regression_dps_holm.csv), [output/regression_coefficients.csv](output/regression_coefficients.csv) |
| Controls | Infrastructure index: lower dropout (p = 0.005), higher transition (p = 0.008). Secondary PTR: higher dropout (p = 0.007), lower transition (p = 0.001). R² 0.303 (dropout), 0.346 (transition), 0.120 (GER) | same models | [output/regression_diagnostics.csv](output/regression_diagnostics.csv), [RESULTS.md](RESULTS.md) |
| Regional differences | Dropout differs by region (F(5,30) = 3.45, p = 0.014; Tukey: North vs East) but Welch p = 0.116, so fragile. GER: p = 0.495 | One-way ANOVA, 6 regions, n = 36 | [output/anova_summary.csv](output/anova_summary.csv), [output/anova_tukey.csv](output/anova_tukey.csv) |
| Report | 15 figures (12 ggplot2, 3 interactive Plotly) | `Rscript 03_metrics.R` counts figure chunks | [report.qmd](report.qmd), [report.html](report.html) |
| Dashboard reproduces the report | 12 committed regression fits match to within 1.01e-13 | `Rscript 06_app_metrics.R` and `tests/testthat/test-models.R` | [output/app_metrics.txt](output/app_metrics.txt) |

The DPS sensitivity fits give coefficients whose signs flip between specifications (for example -1.84 for GER using only the 23 states with a branch), so there is no stable effect to report. Residual checks for the main models pass (Shapiro-Wilk p 0.29 to 0.74, Breusch-Pagan p 0.60 to 0.90, max VIF 1.05). Full tables, trends and every number's provenance: [RESULTS.md](RESULTS.md).

## How to run

Requires R 4.6 and, for the report, the Quarto CLI.

```bash
Rscript -e 'renv::restore()'          # once: install the locked package versions
./run_all.sh                          # cached scrape -> parse -> analysis -> metrics -> app data -> figure -> report
Rscript -e 'shiny::runApp("app")'     # the dashboard
Rscript 06_app_metrics.R              # dashboard size and reproduction check (output/app_metrics.txt)
```

`run_all.sh` only touches the network if `data/raw/` is missing. The report renders to `report.html` (self-contained, about 8.5 MB; GitHub does not render it in the browser, so download it or open it locally) and is copied to `docs/index.html` for GitHub Pages. Dashboard details: [app/README.md](app/README.md).

## Tests

```bash
NOT_CRAN=true Rscript tests/run_tests.R
```

| File | `test_that` blocks | Expectations |
|---|---|---|
| `tests/testthat/test-data-prep.R` | 8 | 42 |
| `tests/testthat/test-models.R` | 8 | 244 |
| `tests/testthat/test-app-smoke.R` (shinytest2) | 1 | 16 |
| **Total** | **17** | **302, 0 failed, 0 skipped, 0 errors** |

Recorded in [output/test_results.txt](output/test_results.txt). The model tests compare the dashboard's default specification with every row of the committed regression and ANOVA outputs. The shinytest2 smoke test clicks through all 5 tabs; it needs Chrome and `NOT_CRAN=true`, and skips itself otherwise.

## Tech stack

| Area | Tools |
|---|---|
| Scraping and caching | rvest, httr, jsonlite |
| Data wrangling | dplyr, tidyr |
| Statistics | lm, sandwich + lmtest (HC3), car, Tukey HSD, Welch / Levene / Kruskal-Wallis |
| Maps and figures | ggplot2, Plotly, sf |
| Report | Quarto |
| Dashboard | R Shiny, bslib, Plotly, DT |
| Testing | testthat, shinytest2 |
| Reproducibility | renv |

## Limitations

- **Observational, n = 36.** Nothing here is causal, and the power to detect a DPS effect is low (wide confidence intervals).
- **DPS list source.** The live `dpsfamily.org` site returned HTTP 500, so pages 1-9 came from Internet Archive snapshots (Sep 2024 to Mar 2025). Page 10 had no snapshot; one branch was restored from the original dataset. The list has no Delhi branches, so a zero can mean "not listed". DPS density is a 2024-25 snapshot set against 2019-22 outcomes.
- **Third-party UDISE+ conversions.** The tables are PDF-to-CSV conversions, and some headers are garbled. The parser is validated by state-sum checks and the modelling variables by hand; the other ~3,000 series were not checked one by one.
- **"3,021 series" overstates distinct concepts:** most are one measure split by gender, level, management or age group.
- **Regions** are a six-zone grouping chosen for this project, not an official one, and the ANOVA results are fragile.
- **Trends** are straight lines through three points that span COVID-19.
- **The dashboard is not hosted.** The report is published; the Shiny dashboard runs locally and has a deployment manifest (`app/manifest.json`). No CI.

## Repository layout

| Path | What |
|---|---|
| `Web_Scraping_DA.R` | Entry point: scrape, parse, tidy panel, DPS branches |
| `R/scrape_udise.R`, `R/scrape_dps.R` | Cached scrapers |
| `R/parse_udise.R`, `R/build_panel.R`, `R/clean_states.R` | Table parser, tidy panel, state-name lookup and regions |
| `R/analysis_vars.R`, `R/analysis.R`, `R/geo.R` | Modelling variables, regression/ANOVA/trends, map boundaries |
| `02_analysis.R` ... `06_app_metrics.R` | Pipeline steps (analysis, metrics, README figure, app data, app metrics) |
| `report.qmd`, `report.html`, `docs/` | Quarto report and its rendered copy |
| `app/` | Shiny dashboard (self-contained, with `app/data/`) |
| `tests/` | testthat and shinytest2 tests |
| `data/raw`, `data/processed`, `output/` | Cached downloads, tidy panel and logs, model outputs |
| `legacy/`, `Dataset/` | The original single script and its 177-row merged dataset |

## Data sources

- UDISE+ report tables (PDF-to-CSV) from the public repo `gsidhu/udise-csv-data`; rights belong to DoSEL, Ministry of Education, Government of India.
- DPS branch pages `dpsfamily.org/school-in-india1..10.html`, via Internet Archive snapshots (per-page URLs in `data/raw/dps/_sources.csv`).
- State boundaries: `udit-001/india-maps-data` (district polygons dissolved to states).
