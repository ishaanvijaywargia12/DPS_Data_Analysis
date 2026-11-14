# Step 2: analysis panel -> regression, ANOVA + Tukey, trends. Run: Rscript 02_analysis.R
suppressMessages(library(dplyr))
source("R/analysis_vars.R"); source("R/analysis.R")
dir.create("output", showWarnings = FALSE)

panel <- readr::read_csv("data/processed/udise_long.csv.gz", show_col_types = FALSE)
dps   <- readr::read_csv("data/processed/dps_branches.csv", show_col_types = FALSE)
ap    <- build_analysis_panel(panel, dps)
readr::write_csv(ap, "data/processed/analysis_panel.csv")
readr::write_csv(attr(ap, "sources"), "output/analysis_variable_sources.csv")
cs <- ap |> filter(year == "2021-22")                       # cross-section used for the main models

# ---- Q1: DPS density vs outcomes (OLS, controls = secondary PTR + infrastructure index)
regs <- lapply(names(OUTCOMES), function(o) fit_regression(cs, o))
names(regs) <- names(OUTCOMES)
sens_pos <- lapply(names(OUTCOMES), function(o)
  fit_regression(filter(cs, dps_branches > 0), o, label = "only states with >=1 DPS branch"))
sens_nodelhi <- lapply(names(OUTCOMES), function(o)
  fit_regression(filter(cs, state != "Delhi"), o, label = "excluding Delhi"))
pooled <- bind_rows(lapply(names(OUTCOMES), function(o) fit_pooled(ap, o)))

pull_all <- function(lst, what) bind_rows(lapply(lst, `[[`, what))
coefs <- bind_rows(pull_all(regs, "coefs"), pull_all(sens_pos, "coefs"),
                   pull_all(sens_nodelhi, "coefs"), pooled)
diags <- bind_rows(pull_all(regs, "diag"), pull_all(sens_pos, "diag"),
                   pull_all(sens_nodelhi, "diag"))
# multiple-testing adjustment for the DPS coefficient across the 3 main outcomes
main_dps <- coefs |> filter(spec == "main", term == "dps_per_million_students") |>
  mutate(p_holm = p.adjust(p_robust, "holm"))
readr::write_csv(coefs, "output/regression_coefficients.csv")
readr::write_csv(diags, "output/regression_diagnostics.csv")
readr::write_csv(main_dps, "output/regression_dps_holm.csv")
saveRDS(regs, "output/regression_fits.rds")

# ---- Q2: ANOVA by region + Tukey
an <- lapply(names(OUTCOMES), function(o) fit_anova(cs, o)); names(an) <- names(OUTCOMES)
readr::write_csv(bind_rows(lapply(an, `[[`, "summary")), "output/anova_summary.csv")
readr::write_csv(bind_rows(lapply(an, `[[`, "tukey")), "output/anova_tukey.csv")
readr::write_csv(bind_rows(lapply(an, `[[`, "group_means")), "output/anova_group_means.csv")
saveRDS(an, "output/anova_fits.rds")

# ---- Q3: trends 2019-20 -> 2021-22
tr <- bind_rows(lapply(names(OUTCOMES), function(o) state_trends(ap, o)))
readr::write_csv(tr, "output/state_trends.csv")

# ---- console summary (captured into output/analysis_log.txt by the caller)
options(width = 200, pillar.sigfig = 4)
cat("analysis panel:", nrow(ap), "state-years;", n_distinct(ap$state), "states/UTs;", n_distinct(ap$year), "years\n")
cat("\n== Regression main spec (2021-22, n=", nrow(cs), ")\n"); print(coefs |> filter(spec == "main") |> select(outcome, term, estimate, se_robust, p_robust, p_ols, ci_low, ci_high), n = 50)
print(diags |> filter(spec == "main")); print(main_dps |> select(outcome, estimate, p_robust, p_holm))
cat("\n== Sensitivity: DPS coefficient\n"); print(coefs |> filter(term == "dps_per_million_students", spec != "main") |> select(outcome, spec, n, estimate, p_robust))
cat("\n== ANOVA\n"); print(bind_rows(lapply(an, `[[`, "summary")))
cat("\n== Tukey (p_adj<0.05)\n"); print(bind_rows(lapply(an, `[[`, "tukey")) |> filter(p_adj < 0.05), n = 50)
cat("\n== Group means\n"); print(bind_rows(lapply(an, `[[`, "group_means")), n = 30)
cat("\n== Trends: top 5 improving\n")
print(tr |> filter(outcome == "ger_sec") |> arrange(desc(slope)) |> head(5))
print(tr |> filter(outcome == "dropout_sec") |> arrange(slope) |> head(5))
