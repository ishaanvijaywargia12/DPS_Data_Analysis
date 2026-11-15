# Regression / ANOVA functions for the Model tab. They implement exactly the
# specification used in the report (R/analysis.R: OLS + HC3 robust errors, or
# year effects + state-clustered errors when pooled) but accept any choice of
# outcome/predictors. tests/testthat/test-models.R checks the default
# specification against the committed output/*.csv files.
suppressPackageStartupMessages({ library(dplyr); library(tibble); library(lmtest); library(sandwich) })

MODEL_OUTCOMES <- c(ger_sec = "Secondary GER (%)",
                    dropout_sec = "Secondary dropout rate (%)",
                    transition_sec_hs = "Sec. to higher-sec. transition (%)")
MODEL_PREDICTORS <- c(dps_per_million_students = "DPS branches per million students",
                      ptr_sec = "Secondary pupil-teacher ratio",
                      infra_index = "Infrastructure index",
                      elec = "Electricity (%)", water = "Drinking water (%)",
                      girls_toilet = "Girls' toilet (%)", computer = "Computers (%)",
                      internet = "Internet (%)", handwash = "Hand-wash (%)")
DEFAULT_PREDICTORS <- c("dps_per_million_students", "ptr_sec", "infra_index")
POOLED <- "pooled"

#' Largest variance inflation factor among numeric predictors (1 / (1 - R2_j)).
max_vif <- function(d, predictors) {
  if (length(predictors) < 2) return(NA_real_)
  max(vapply(predictors, function(p) {
    r2 <- summary(lm(reformulate(setdiff(predictors, p), p), data = d))$r.squared
    1 / (1 - r2)
  }, numeric(1)))
}

#' Fit one regression. sample = a year ("2021-22") or "pooled".
fit_model <- function(panel, outcome, predictors, sample = "2021-22",
                      exclude_delhi = FALSE, only_dps_states = FALSE) {
  stopifnot(outcome %in% names(MODEL_OUTCOMES), length(predictors) >= 1,
            all(predictors %in% names(MODEL_PREDICTORS)))
  predictors <- names(MODEL_PREDICTORS)[names(MODEL_PREDICTORS) %in% predictors]  # canonical order
  pooled <- identical(sample, POOLED)
  d <- panel
  if (exclude_delhi) d <- filter(d, state != "Delhi")
  if (only_dps_states) d <- filter(d, dps_branches > 0)
  if (!pooled) d <- filter(d, year == sample)
  d <- filter(d, if_all(all_of(c(outcome, predictors)), ~ !is.na(.x)))
  k <- length(predictors) + 1 + pooled * (n_distinct(d$year) - 1)
  if (nrow(d) <= k + 1) stop("Too few observations (", nrow(d), ") for this specification.")

  rhs <- paste(c(predictors, if (pooled) "factor(year)"), collapse = " + ")
  fit <- lm(as.formula(paste(outcome, "~", rhs)), data = d)
  vc  <- if (pooled) vcovCL(fit, cluster = d$state, type = "HC3") else vcovHC(fit, type = "HC3")
  rob <- coeftest(fit, vcov. = vc)
  sm  <- summary(fit)
  ci  <- if (pooled) matrix(NA_real_, nrow(rob), 2) else confint(fit)
  coefs <- tibble(term = rownames(rob), estimate = unname(rob[, 1]), se_robust = unname(rob[, 2]),
                  p_robust = unname(rob[, 4]), p_ols = unname(sm$coefficients[, 4]),
                  ci_low = unname(ci[, 1]), ci_high = unname(ci[, 2]))
  cd <- cooks.distance(fit)
  diag <- tibble(n = nobs(fit), r2 = sm$r.squared, adj_r2 = sm$adj.r.squared,
                 f_p = unname(pf(sm$fstatistic[1], sm$fstatistic[2], sm$fstatistic[3], lower.tail = FALSE)),
                 shapiro_p = shapiro.test(residuals(fit))$p.value,
                 breusch_pagan_p = unname(bptest(fit)$p.value),
                 max_vif = max_vif(d, predictors),
                 max_cooks = max(cd), n_cooks_gt_4n = sum(cd > 4 / nobs(fit)))
  list(fit = fit, data = d, coefs = coefs, diag = diag, outcome = outcome, predictors = predictors,
       sample = sample, exclude_delhi = exclude_delhi, only_dps_states = only_dps_states,
       robust = if (pooled) "state-clustered HC3" else "HC3")
}

#' Which committed specification (spec label in regression_coefficients.csv),
#' if any, does this fit correspond to?  NA when it has no committed counterpart.
reference_spec <- function(res) {
  if (!setequal(res$predictors, DEFAULT_PREDICTORS)) return(NA_character_)
  if (identical(res$sample, POOLED))
    return(if (!res$exclude_delhi && !res$only_dps_states) "pooled 3 yrs, year FE, state-clustered SE" else NA_character_)
  if (res$sample != "2021-22") return(NA_character_)
  if (res$exclude_delhi && res$only_dps_states) return(NA_character_)
  if (res$only_dps_states) return("only states with >=1 DPS branch")
  if (res$exclude_delhi) return("excluding Delhi")
  "main"
}

#' Compare a fit with the committed results. Returns list(spec, max_abs_diff, n_terms).
compare_with_reference <- function(res, ref_coefs) {
  spec <- reference_spec(res)
  if (is.na(spec)) return(NULL)
  r <- ref_coefs[ref_coefs$outcome == res$outcome & ref_coefs$spec == spec, ]
  m <- merge(res$coefs, r, by = "term", suffixes = c("", "_ref"))
  cols <- c("estimate", "se_robust", "p_robust", "p_ols")
  diffs <- unlist(lapply(cols, function(cn) abs(m[[cn]] - m[[paste0(cn, "_ref")]])))
  list(spec = spec, max_abs_diff = max(diffs, na.rm = TRUE), n_terms = nrow(m),
       complete = nrow(m) == nrow(res$coefs) && nrow(m) == nrow(r))
}

# TukeyHSD names pairs "A-B"; resolve against the known levels.
pretty_pairs <- function(x, lv) {
  g <- expand.grid(a = lv, b = lv, stringsAsFactors = FALSE); g <- g[g$a != g$b, ]
  key <- paste(g$a, g$b, sep = "-")
  vapply(x, function(z) { i <- match(z, key); paste(g$a[i], "-", g$b[i]) }, character(1), USE.NAMES = FALSE)
}

#' One-way ANOVA of an outcome across the six regions in one year, with
#' assumption tests (Shapiro on residuals, Levene/Brown-Forsythe), Welch,
#' Kruskal-Wallis and Tukey HSD.
fit_anova_region <- function(panel, outcome, year = "2021-22") {
  d <- panel |> filter(.data$year == !!year, !is.na(.data[[outcome]])) |> mutate(region = factor(region))
  f <- as.formula(paste(outcome, "~ region"))
  fit <- aov(f, data = d)
  tab <- summary(fit)[[1]]
  ss <- tab[["Sum Sq"]]
  z <- abs(d[[outcome]] - ave(d[[outcome]], d$region, FUN = median))    # Brown-Forsythe form of Levene
  levene_p <- anova(lm(z ~ d$region))[["Pr(>F)"]][1]
  tuk <- TukeyHSD(fit)$region |> as.data.frame() |> tibble::rownames_to_column("pair") |>
    as_tibble() |> rename(p_adj = `p adj`) |>
    mutate(pair = pretty_pairs(pair, levels(d$region)), outcome = outcome)
  list(summary = tibble(outcome = outcome, n = nrow(d), k_regions = nlevels(d$region),
                        F = tab[["F value"]][1], df1 = tab[["Df"]][1], df2 = tab[["Df"]][2],
                        p = tab[["Pr(>F)"]][1], eta_sq = ss[1] / sum(ss),
                        shapiro_resid_p = shapiro.test(residuals(fit))$p.value,
                        levene_p = levene_p,
                        welch_p = oneway.test(f, data = d, var.equal = FALSE)$p.value,
                        kruskal_p = kruskal.test(f, data = d)$p.value),
       tukey = tuk,
       group_means = d |> group_by(region) |>
         summarise(n = n(), mean = mean(.data[[outcome]]), sd = sd(.data[[outcome]]), .groups = "drop"),
       data = d, fit = fit)
}
