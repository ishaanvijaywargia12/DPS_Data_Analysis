# RESULTS: Education Performance Analytics upgrade

Built 2026-11-15 on branch `main`. Nothing was pushed, deployed or signed up for. Every number below was produced by code in this repo; the "Command" column says which. All commands run from the project root. `./run_all.sh` re-runs everything from the cached raw data in about 47 s and gave identical numbers to the first run.

## 1. What was built

| Plan item | Status | Where |
|---|---|---|
| Refactor `Web_Scraping_DA.R` into cached, reproducible functions | Done | `R/scrape_udise.R`, `R/scrape_dps.R`, entry point `Web_Scraping_DA.R`; original kept in `legacy/Web_Scraping_DA_original.R`; `renv` lockfile `renv.lock` |
| UDISE+ 2019-20, 2020-21, 2021-22 for all 36 states/UTs in tidy long format | Done (all three years, 36 states/UTs) | `data/processed/udise_long.csv.gz` (`state, year, indicator, value, unit, table_id, source_file`) |
| Standardise state names, log dropped rows | Done | `R/clean_states.R` (lookup + 6-zone region map); `data/processed/cleaning_log.csv` |
| Regression: DPS density vs outcomes with controls | Done | `R/analysis.R`, `02_analysis.R`, `output/regression_*.csv` |
| One-way ANOVA across regions + Tukey, assumptions checked | Done | `output/anova_*.csv` |
| Trend 2019-20 to 2021-22 per state | Done | `output/state_trends.csv` |
| Quarto report, 10+ ggplot2/plotly figures | Done: 15 figures (12 ggplot2, 3 interactive plotly) | `report.qmd` -> `report.html` (8.5 MB, self-contained), copy in `docs/index.html` |
| README with 3 findings, a figure and the report link | Done except the published URL (needs your publish step) | `Readme.md`, `figures/readme_maps.png` |

Git history: baseline commit, then one commit per milestone (`git log --oneline`).

## 2. Counts (command: `Rscript 03_metrics.R > output/metrics.txt`, unless stated)

| Quantity | Value |
|---|---|
| UDISE+ CSV files downloaded and parsed | 395 (110 for 2019-20, 119 for 2020-21, 166 for 2021-22); 0 parse failures (`output/metrics.txt`, `data/processed/parse_log.csv`) |
| States/UTs in the panel | **36** in each of 3 years (2019-20 lists 37 because Dadra & Nagar Haveli and Daman & Diu are separate; merged, see 3) |
| Years | **3** (2019-20, 2020-21, 2021-22) |
| State-year-indicator observations | 151,571 (42,300 / 45,122 / 64,149 by year) |
| Distinct indicator series (title + column header) | **3,021** (1,194 / 1,262 / 1,792 per year). Most are the same measure split by gender, level, management or age group, so this overstates distinct *concepts* |
| Series with identical definition in all 3 years | 234 (759 in 2 years, 2,028 in 1 year) |
| Series with all 36 states in all 3 years (108 values) | 81 |
| Indicators used in models | 10 hand-verified variables + enrolment denominator (`output/analysis_variable_sources.csv`) |
| DPS branches | **177** (176 scraped, 1 restored from the original dataset) in **23** states/UTs |
| Analysis panel | 108 state-years (36 states x 3 years); 12 empty cells in 10 variables (Dadra & Nagar Haveli and Daman & Diu has no 2019-20 ratios; Ladakh 2019-20 transition; West Bengal 2019-20 dropout) |
| Figures in the report | 15 (`Rscript 03_metrics.R`; also 15 `fig-` ids in `report.html`) |

**Correction to the old README:** it said "26 states". Those were 26 *spellings* (e.g. `Maharastra`, `MAHARASHTRA`, `Rajastahn`, `Uttrakhand`, `ODISHA`, `Jammu & Kashmir`); after standardising they are 23 states/UTs.

### Data validation (command: `Rscript 03_metrics.R`)
For 2,789 additive (count) series that have an "India" row, the sum over the 36 states equals the India total to within 0.0021% (max relative gap 2.1e-5, all within 1%). This is the main evidence the PDF-to-CSV parser is right. The 10 modelling variables were also compared by hand to raw rows (e.g. Odisha 2021-22 secondary dropout 27.3, India 2019-20 GER rows).

### Cleaning log (`data/processed/cleaning_log.csv`)
49 duplicate state rows dropped (repeated India rows); 69 series disambiguated with table id; 0 residual duplicates; 1,200 non-numeric cells dropped; 861 count values summed for the merged Dadra & Nagar Haveli and Daman & Diu in 2019-20; 2,388 separate 2019-20 rows of that UT replaced, with ratio indicators left missing (not invented).

## 3. Statistics (command: `Rscript 02_analysis.R > output/analysis_log.txt`; CSVs in `output/`)

### Q1 Regression, 2021-22, n = 36 (`output/regression_coefficients.csv`, `regression_diagnostics.csv`, `regression_dps_holm.csv`)
Model: `outcome ~ DPS branches per million students + secondary PTR + infrastructure index`; OLS, HC3-robust SEs.

| Outcome | DPS coef. (robust SE) | robust p (Holm p) | 95% CI (OLS) | PTR coef. (p) | Infra coef. (p) | R² / adj. R² |
|---|---|---|---|---|---|---|
| Secondary GER (%) | 0.57 (1.29) | 0.661 (1.00) | -2.20 to 3.35 | -0.16 (0.555) | 0.26 (0.164) | 0.120 / 0.038 |
| Secondary dropout (%) | 0.19 (0.68) | 0.782 (1.00) | -1.08 to 1.46 | 0.23 (0.007) | -0.19 (0.005) | 0.303 / 0.238 |
| Sec. to higher-sec. transition (%) | 0.57 (1.08) | 0.602 (1.00) | -1.87 to 3.01 | -0.50 (0.001) | 0.38 (0.008) | 0.346 / 0.285 |

Model F-test p: 0.244 / 0.008 / 0.003. **Interpretation: no detectable association between DPS density and any outcome**; PTR and infrastructure explain the dropout and transition models. Sensitivity (DPS coefficient, robust p): only the 23 states with a branch: -1.84 (0.384), -0.22 (0.852), 1.63 (0.429); excluding Delhi (n = 35): 0.91 (0.488), 0.14 (0.844), 0.73 (0.518); pooled 3 years with year effects and state-clustered SEs: 0.46 (0.749), 0.37 (0.742), 0.41 (0.674). Signs flip, so no stable effect.

Assumption checks (main models, GER / dropout / transition): Shapiro-Wilk p on residuals 0.612 / 0.285 / 0.743; Breusch-Pagan p 0.603 / 0.861 / 0.905; max VIF 1.05; observations with Cook's D > 4/n: 5 / 1 / 1 (max D 0.22 / 0.16 / 0.18). Two sensitivity fits fail residual normality at 5% (GER, only-branch states, p = 0.033; GER excluding Delhi, p = 0.046); HC3 errors were used throughout. Residual plots are in the report (dropout model).

### Q2 One-way ANOVA by region (6 regions, 2021-22, n = 36; `output/anova_summary.csv`, `anova_tukey.csv`)

| Outcome | F(5,30) | ANOVA p | eta² | Shapiro p (resid.) | Levene p | Welch p | Kruskal p |
|---|---|---|---|---|---|---|---|
| Secondary GER | 0.90 | 0.495 | 0.13 | 0.331 | 0.589 | 0.303 | 0.368 |
| Secondary dropout | 3.45 | 0.014 | 0.37 | 0.122 | 0.491 | 0.116 | 0.025 |
| Transition | 2.94 | 0.028 | 0.33 | 0.672 | 0.272 | 0.176 | 0.060 |

Tukey HSD, pairs significant at 5%: dropout North - East = -13.11 pp (95% CI -23.69 to -2.53, adj. p = 0.0085); transition North - East = +26.51 pp (4.98 to 48.05, adj. p = 0.0091). No pair for GER. **Fragile:** group sizes are 3 to 8 states and Welch's test does not reject. The region grouping is my own six-zone choice (`R/clean_states.R`), not an official one.

### Q3 Trends 2019-20 to 2021-22 (`output/state_trends.csv`; states with all 3 years)
Largest secondary-GER gains per year: Karnataka +4.15 pp/yr (86.4 -> 94.7), Jharkhand +3.85, Bihar +3.20, Telangana +3.05, Tamil Nadu +2.55. Largest dropout falls: Arunachal Pradesh -11.30 pp/yr, Tripura -9.20, Madhya Pradesh -6.55, Assam -6.00, Sikkim -5.65. Slopes are straight lines through 3 points spanning COVID-19; 5 trend rows have fewer than 3 years and are excluded from rankings.

## 4. Targets vs reality (for `target_bullets`)

| Placeholder | Measured | Honest wording |
|---|---|---|
| 36 states/UTs | 36 | OK |
| 3 years | 3 (2019-20 to 2021-22) | OK |
| 100+ indicators | 3,021 distinct series; 234 consistent across all 3 years; 10 used in models | "3,000+ indicator series (234 comparable across all three years)" is true. "100+" is safe. Avoid "3,000 indicators" without the qualifier |
| 177 DPS branches | 177 | OK, but 23 states, not 26 |
| 10+ ggplot2/Plotly visualisations | 15 (3 plotly) | OK |
| ANOVA + linear regression | both run, with assumption checks | OK. Do **not** claim DPS branches improve outcomes: the finding is null |

## 5. What is not done / caveats

- **Not published.** No push, no GitHub Pages, no Quarto Pub (your steps below). `Readme.md` has no live link yet.
- `projects.json` in JobHunt was not touched; `target_bullets` and `"status"` are yours to set from section 4.
- **DPS site:** `dpsfamily.org` returned HTTP 500 for all list pages on 2026-11-15. Pages 1-9 came from Internet Archive snapshots (Sep 2024 to Mar 2025; per-page URLs in `data/raw/dps/_sources.csv`); no snapshot of page 10 was found; one branch (School_ID 32, DPS Bharuch) was restored from the originally committed dataset (`source = legacy_csv` in `data/processed/dps_branches.csv`). The list has no Delhi branches, so zero for a state may mean "not listed".
- DPS density is one snapshot (2024-25) against 2019-22 outcomes.
- **UDISE+ source quality:** the tables are third-party PDF-to-CSV conversions. Some headers are garbled (e.g. 2021-22 Table 2 and Table 5.1 headers are shifted); the parser is validated by state-sum checks and the 10 modelling variables by hand, but the other ~3,000 series are not individually verified. I do not recommend using them without a spot check. The library indicator changed definition in 2021-22 and was left out of the infrastructure index.
- 2019-20 ratios for Dadra & Nagar Haveli and Daman & Diu are missing by design.
- Only 36 observations and observational data: nothing causal; low power for the DPS coefficient (CIs are wide).
- The original 6 charts and the `Overall_Performance_Score` of the old script (median-imputed, unrelated indicators averaged) are not carried into the report; the old script and CSV remain in `legacy/` and `Dataset/`.
- The Shiny-dashboard hand-off (plan day 4, optional) was not done. `data/processed/udise_long.csv.gz` and `analysis_panel.csv` are ready to use.
- Not verified: a from-scratch re-download (the re-run used the cache); the report was opened in the in-app browser and the map and interactive charts rendered, but not all 15 figures were inspected one by one.

## 6. Your publish steps (I did none of these)

1. Open `report.html` and read it once.
2. Push: `git push origin main` (remote `origin` = `https://github.com/ishaanvijaywargia12/DPS_Data_Analysis.git`). The repo is about 25 MB (`report.html` and `docs/index.html` are 8.5 MB each).
3. GitHub Pages: repo **Settings -> Pages -> Source: Deploy from a branch -> `main` / `/docs`** -> Save. The URL will be `https://ishaanvijaywargia12.github.io/DPS_Data_Analysis/` after a minute or two.
   - Alternative: Quarto Pub (needs a free account): `quarto publish quarto-pub report.qmd`.
4. Add the live URL to `Readme.md` (the "Published link" line) and commit.
5. In JobHunt `projects.json`, replace the placeholders with section 4's wording and set `"status": "done"` once you are happy.
6. Optional: for a fresh clone, `Rscript -e 'renv::restore()'` then `./run_all.sh`.

## 7. Shiny dashboard (added 2026-11-15, commit `dca268b`+)

Nothing was deployed, pushed or signed up for. All numbers below come from `Rscript 06_app_metrics.R > output/app_metrics.txt` and `NOT_CRAN=true Rscript tests/run_tests.R > output/test_results.txt`.

### What was built (`app/`, replaces the separate "School Shiny app")
Built only on the project's own processed data (no invented or new data): `analysis_panel.csv`, `udise_long.csv.gz`, `dps_branches.csv`, the committed `output/*.csv` results and the state boundaries already used in the report. `05_app_data.R` assembles the bundle in `app/data/` (1.49 MB), so `app/` is self-contained.

| Tab | Content |
|---|---|
| Overview | national KPIs for the chosen year (India row from UDISE+, change vs previous year); choropleth map or ranked bars for any indicator |
| State explorer | state vs national lines over 3 years for up to 9 indicators; DPS branch count and density; values with national figure and rank among the 36; list of DPS branches in the state |
| Compare | (a) 2 to 6 states side by side (lines + table); (b) scatter of any two indicators for a year with OLS line, r, R², p, n |
| Model | (a) regression: choose outcome, predictors (9), year or pooled, exclude Delhi, only DPS states; coefficients (robust SE, robust and OLS p, CI), R², Shapiro, Breusch-Pagan, VIF, Cook's D, scatter and residual plots; (b) one-way ANOVA by region with Levene, Welch, Kruskal-Wallis and Tukey HSD. A banner states whether the chosen specification matches a committed result and the largest difference |
| Data | `DT` tables with column filters and CSV download (respects filters) for 4 datasets: analysis panel, dashboard indicators (long), DPS branches, full tidy UDISE+ table |

Measured size: 5 top-level tabs and 4 sub-tabs; 7 interactive plotly/ggplotly outputs and 8 DT tables; **134 selectable indicators** (14 core variables + 120 UDISE+ rate series that are defined identically in all 3 years for all 36 states/UTs); 36 states/UTs; 3 years; 14,720 state-year-indicator values in the dashboard (14,318 state-level); 622 lines of app code. Full table behind the Data tab: 155,779 rows (151,571 state rows + 4,208 India rows).

### Tests (command: `NOT_CRAN=true Rscript tests/run_tests.R`)
| File | `test_that` blocks | Expectations |
|---|---|---|
| `test-data-prep.R` | 8 | 42 |
| `test-models.R` | 8 | 244 |
| `test-app-smoke.R` (shinytest2) | 1 | 16 |
| **Total** | **17** | **302, 0 failed, 0 skipped, 0 errors** |

- **Default model reproduces the committed numbers** (`test-models.R`, first block): the dashboard's default specification (2021-22, DPS density + secondary PTR + infrastructure index, HC3) is compared with every row of `output/regression_coefficients.csv` and `regression_diagnostics.csv` for all 3 outcomes (estimate, robust SE, robust p, OLS p, CI, R², adjusted R², F-test p, Shapiro, Breusch-Pagan, max VIF, Cook's D). Tolerance is 1e-9 relative. Measured: all 12 committed fits (main, only-DPS-states, excluding Delhi, pooled, x 3 outcomes) differ by at most **1.01e-13** (floating point only; `output/app_metrics.txt`). ANOVA summary, Tukey pairs and group means also match `anova_*.csv`. The app model also agrees with the report's own `fit_regression()`.
- Other checks: the app data bundle is identical to `data/processed/analysis_panel.csv` and `output/*.csv`; national KPIs equal the India rows in `udise_long.csv.gz`; VIF helper equals `car::vif`; invalid specifications fail clearly.
- The shinytest2 smoke test needs Chrome (found at `/Applications/Google Chrome.app`) and `NOT_CRAN=true`; without that it skips itself. It drives all 5 tabs with real clicks and asserts no Shiny errors, the KPI numbers, and "Matches the committed report results" on the Model tab.
- The tests caught one real bug while writing them (Overview crashed on the first year because the previous-year lookup was empty); fixed before the commit.

### Proposed third resume bullet (measured; edit wording to taste)
> Built an interactive R Shiny dashboard (5 tabs, 134 UDISE+ indicators, 36 states/UTs, 3 years) with an in-app regression/ANOVA tab that reproduces my report's results to within 1e-13, backed by 302 automated test assertions (testthat + shinytest2).

Only claim "deployed" or give a live link after you complete the deploy steps below.

### Caveats
- Not deployed: the app was run and clicked through locally only (desktop width; not checked on a phone-sized screen). `app/manifest.json` was generated with `rsconnect::writeManifest` (84 packages, 14 files) but it has never been accepted by shinyapps.io from this machine.
- The state boundary data is a simplified drawing (see report); islands such as Lakshadweep are tiny on the map, use the ranked bars to read them.
- The extended indicators are the 120 rate-type series with all 36 states and 3 years of identical definition; count-type series (e.g. number of schools) are not included in the explorer, though they are in the Data tab's full UDISE+ table. The UDISE+ source-quality caveat in section 5 applies to them: only the 14 core variables were hand-verified.
- DPS result stays null; the Model tab lets a user try other specifications, which is exploratory, not confirmatory.

### Your deploy steps (I did none)
1. Review locally: `Rscript -e 'shiny::runApp("app")'`.
2. Push: `git push origin main`.
3. Create a free shinyapps.io account (you do this), then in the dashboard **Account -> Tokens -> Show -> Copy to clipboard**.
4. Run once (paste your own token and secret): `Rscript -e 'rsconnect::setAccountInfo(name="<account>", token="<token>", secret="<secret>")'`.
5. Deploy: `Rscript -e 'rsconnect::deployApp("app", appName = "dps-udise-dashboard")'`. After code changes, refresh the manifest first: `Rscript -e 'rsconnect::writeManifest("app", appPrimaryDoc = "app.R")'`.
6. Open the live URL (`https://<account>.shinyapps.io/dps-udise-dashboard/`), click through all 5 tabs, then add the link to `Readme.md` and JobHunt `projects.json`.
7. If you change data or models: `./run_all.sh` (rebuilds `app/data`), re-run the tests, re-write the manifest, redeploy.
