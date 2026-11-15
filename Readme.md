# Education Performance Analytics: UDISE+ and DPS branches

A reproducible R pipeline that scrapes **UDISE+ 2019-20 to 2021-22** for **36 states/UTs** and the **177 DPS branches** listed on dpsfamily.org, builds a tidy `state, year, indicator, value` panel, and tests whether DPS branch density relates to secondary-school outcomes. The write-up is a Quarto report with 15 figures (3 interactive).

**Report:** [`report.html`](report.html) (self-contained; also copied to `docs/index.html` for GitHub Pages). _Published link: add here after you publish (see `RESULTS.md`)._

![DPS density and dropout by state](figures/readme_maps.png)

## Key findings (state level, observational, n = 36)

- **DPS density shows no detectable association** with secondary GER, dropout or transition after controlling for pupil-teacher ratio and an infrastructure index (all Holm-adjusted p = 1.00; confidence intervals include zero).
- **Infrastructure and staffing do relate to outcomes:** a higher infrastructure index goes with lower dropout (robust p = 0.005) and higher transition (p = 0.008); a higher secondary PTR goes with higher dropout (p = 0.007).
- **Regions differ in dropout** (one-way ANOVA p = 0.014; Tukey: North vs East), but the result is fragile (Welch p = 0.12).

**Dashboard:** `app/` is an R Shiny dashboard (overview map, state explorer, comparisons, interactive regression/ANOVA, data download) over the same data; run it with `Rscript -e 'shiny::runApp("app")'`. Tests: `NOT_CRAN=true Rscript tests/run_tests.R`.

Details, limitations and every number's provenance: [`RESULTS.md`](RESULTS.md).

## Run it

```bash
Rscript -e 'renv::restore()'   # once: install the locked package versions
./run_all.sh                   # scrape (cached) -> parse -> analysis -> report
```

Raw downloads are cached in `data/raw/`; delete it to re-download.

## Layout

| Path | What |
|---|---|
| `Web_Scraping_DA.R` | Entry point: scrape, parse, tidy panel, DPS branches |
| `R/scrape_udise.R`, `R/scrape_dps.R` | Cached scrapers (httr, jsonlite, rvest) |
| `R/parse_udise.R`, `R/build_panel.R`, `R/clean_states.R` | PDF-table parser, tidy panel, state-name lookup |
| `R/analysis_vars.R`, `R/analysis.R`, `R/geo.R` | Harmonised variables, regression/ANOVA/trends, map boundaries |
| `02_analysis.R`, `03_metrics.R`, `04_readme_figure.R` | Pipeline steps |
| `report.qmd` | Quarto report |
| `data/raw`, `data/processed`, `output/` | Cached raw files, tidy panel and logs, model outputs |
| `legacy/`, `Dataset/` | The original single script and its 177-row merged dataset |

## Data sources

- UDISE+ report tables (PDF-to-CSV) from the public repo `gsidhu/udise-csv-data`; rights belong to DoSEL, MoE, GoI.
- DPS branch pages `dpsfamily.org/school-in-india1..10.html` (Internet Archive snapshots were used because the live site returned HTTP 500; see `RESULTS.md`).
- State boundaries: `udit-001/india-maps-data` (district polygons dissolved to states).
