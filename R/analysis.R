# Statistical analysis functions (state level; observational, not causal).
suppressMessages({ library(dplyr); library(tidyr); library(tibble); library(purrr); library(broom)
                   library(car); library(lmtest); library(sandwich) })

OUTCOMES <- c(ger_sec = "Secondary GER (%)",
              dropout_sec = "Secondary dropout rate (%)",
              transition_sec_hs = "Sec. to higher-sec. transition (%)")
REG_FORMULA_RHS <- "dps_per_million_students + ptr_sec + infra_index"

#' OLS with HC3-robust inference + assumption diagnostics for one outcome.
fit_regression <- function(data, outcome, rhs = REG_FORMULA_RHS, label = "main") {
  f   <- as.formula(paste(outcome, "~", rhs))
  fit <- lm(f, data = data)
  rob <- coeftest(fit, vcov. = vcovHC(fit, type = "HC3"))
  ci  <- confint(fit)
  sm  <- summary(fit)
  coefs <- tibble(term = rownames(rob), estimate = unname(rob[, 1]), se_robust = unname(rob[, 2]),
                  p_robust = unname(rob[, 4]), p_ols = unname(sm$coefficients[, 4]),
                  ci_low = unname(ci[, 1]), ci_high = unname(ci[, 2])) |>
    mutate(outcome = outcome, spec = label, n = nobs(fit))
  diag <- tibble(
    outcome = outcome, spec = label, n = nobs(fit),
    r2 = sm$r.squared, adj_r2 = sm$adj.r.squared,
    f_p = pf(sm$fstatistic[1], sm$fstatistic[2], sm$fstatistic[3], lower.tail = FALSE),
    shapiro_p = shapiro.test(residuals(fit))$p.value,
    breusch_pagan_p = bptest(fit)$p.value,
    max_vif = max(vif(fit)),
    max_cooks = max(cooks.distance(fit)),
    n_cooks_gt_4n = sum(cooks.distance(fit) > 4 / nobs(fit)))
  list(fit = fit, coefs = coefs, diag = diag)
}

#' Pooled 3-year regression with year fixed effects, state-clustered SEs.
fit_pooled <- function(data, outcome) {
  f   <- as.formula(paste(outcome, "~", REG_FORMULA_RHS, "+ factor(year)"))
  d   <- data |> filter(if_all(all_of(c(outcome, "ptr_sec", "infra_index")), ~ !is.na(.x)))
  fit <- lm(f, data = d)
  rob <- coeftest(fit, vcov. = vcovCL(fit, cluster = d$state, type = "HC3"))
  tibble(term = rownames(rob), estimate = unname(rob[, 1]), se_robust = unname(rob[, 2]),
         p_robust = unname(rob[, 4]), p_ols = unname(summary(fit)$coefficients[, 4]), ci_low = NA_real_, ci_high = NA_real_,
         outcome = outcome, spec = "pooled 3 yrs, year FE, state-clustered SE", n = nobs(fit))
}

# TukeyHSD names pairs "A-B"; resolve against the known levels so that levels
# containing a hyphen cannot be mis-split. Returns "A - B".
pretty_pairs <- function(x, lv) {
  g <- expand.grid(a = lv, b = lv, stringsAsFactors = FALSE)
  g <- g[g$a != g$b, ]
  key <- paste(g$a, g$b, sep = "-")
  vapply(x, function(z) { i <- match(z, key); paste(g$a[i], "-", g$b[i]) }, character(1), USE.NAMES = FALSE)
}

#' One-way ANOVA by region + assumptions + Tukey HSD.
fit_anova <- function(data, outcome) {
  d   <- data |> filter(!is.na(.data[[outcome]])) |> mutate(region = factor(region))
  f   <- as.formula(paste(outcome, "~ region"))
  fit <- aov(f, data = d)
  tab <- tidy(fit)
  ss  <- tab$sumsq
  tuk <- TukeyHSD(fit)$region |> as.data.frame() |> rownames_to_column("pair") |>
    as_tibble() |> rename(p_adj = `p adj`) |>
    mutate(pair = pretty_pairs(pair, levels(d$region)), outcome = outcome)
  list(
    summary = tibble(outcome = outcome, n = nrow(d), k_regions = nlevels(d$region),
                     F = tab$statistic[1], df1 = tab$df[1], df2 = tab$df[2],
                     p = tab$p.value[1], eta_sq = ss[1] / sum(ss),
                     shapiro_resid_p = shapiro.test(residuals(fit))$p.value,
                     levene_p = leveneTest(f, data = d, center = median)$`Pr(>F)`[1],
                     welch_p = oneway.test(f, data = d, var.equal = FALSE)$p.value,
                     kruskal_p = kruskal.test(f, data = d)$p.value),
    tukey = tuk,
    group_means = d |> group_by(region) |>
      summarise(n = n(), mean = mean(.data[[outcome]]), sd = sd(.data[[outcome]]), .groups = "drop") |>
      mutate(outcome = outcome),
    fit = fit)
}

#' Per-state linear trend (slope per year) over the available UDISE+ years.
state_trends <- function(data, outcome) {
  data |> filter(!is.na(.data[[outcome]])) |>
    mutate(t = as.numeric(substr(year, 1, 4))) |>
    group_by(state, region) |>
    filter(n() >= 2) |>
    summarise(n_years = n(),
              first = .data[[outcome]][which.min(t)], last = .data[[outcome]][which.max(t)],
              slope = unname(coef(lm(.data[[outcome]] ~ t))[2]), .groups = "drop") |>
    mutate(outcome = outcome)
}
