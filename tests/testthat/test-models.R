ref_coefs <- read_out("regression_coefficients.csv")
ref_diag  <- read_out("regression_diagnostics.csv")
TOL <- 1e-9    # relative; observed differences are ~1e-14 (floating point only)
COEF_COLS <- c("estimate", "se_robust", "p_robust", "p_ols", "ci_low", "ci_high")
DIAG_COLS <- c("n", "r2", "adj_r2", "f_p", "shapiro_p", "breusch_pagan_p", "max_vif", "max_cooks", "n_cooks_gt_4n")

check_spec <- function(res, spec, outcome, diag = TRUE) {
  r <- dplyr::filter(ref_coefs, .data$outcome == !!outcome, .data$spec == !!spec)
  expect_equal(res$coefs$term, r$term)
  for (cn in COEF_COLS) expect_equal(res$coefs[[cn]], r[[cn]], tolerance = TOL, info = paste(outcome, spec, cn))
  if (diag) {
    rd <- dplyr::filter(ref_diag, .data$outcome == !!outcome, .data$spec == !!spec)
    for (cn in DIAG_COLS) expect_equal(res$diag[[cn]], rd[[cn]], tolerance = TOL, info = paste(outcome, spec, cn))
  }
}

test_that("DEFAULT dashboard model reproduces the committed regression numbers (all 3 outcomes)", {
  for (o in names(MODEL_OUTCOMES)) {
    res <- fit_model(D$panel, o, DEFAULT_PREDICTORS)             # app defaults: 2021-22, no exclusions
    expect_equal(nrow(res$data), 36)
    check_spec(res, "main", o)
    cmp <- compare_with_reference(res, D$ref$coefs)
    expect_equal(cmp$spec, "main"); expect_true(cmp$complete); expect_lt(cmp$max_abs_diff, 1e-9)
  }
})

test_that("sensitivity and pooled specifications reproduce the committed numbers", {
  for (o in names(MODEL_OUTCOMES)) {
    check_spec(fit_model(D$panel, o, DEFAULT_PREDICTORS, only_dps_states = TRUE), "only states with >=1 DPS branch", o)
    check_spec(fit_model(D$panel, o, DEFAULT_PREDICTORS, exclude_delhi = TRUE), "excluding Delhi", o)
    check_spec(fit_model(D$panel, o, DEFAULT_PREDICTORS, sample = POOLED),
               "pooled 3 yrs, year FE, state-clustered SE", o, diag = FALSE)
  }
})

test_that("predictor order does not matter (canonical ordering)", {
  a <- fit_model(D$panel, "dropout_sec", c("infra_index", "dps_per_million_students", "ptr_sec"))
  b <- fit_model(D$panel, "dropout_sec", DEFAULT_PREDICTORS)
  expect_identical(a$coefs, b$coefs)
})

test_that("the app model agrees with the report's own fit_regression()", {
  skip_if_not_installed("car"); skip_if_not_installed("broom")
  e <- new.env(); sys.source(file.path(ROOT, "R", "analysis.R"), envir = e)
  cs <- dplyr::filter(D$panel, year == "2021-22")
  orig <- e$fit_regression(cs, "ger_sec"); app <- fit_model(D$panel, "ger_sec", DEFAULT_PREDICTORS)
  for (cn in c("estimate", "se_robust", "p_robust")) expect_equal(app$coefs[[cn]], orig$coefs[[cn]], tolerance = TOL)
  expect_equal(app$diag$max_vif, orig$diag$max_vif, tolerance = TOL)
})

test_that("custom specifications are flagged as having no committed counterpart", {
  res <- fit_model(D$panel, "ger_sec", c("ptr_sec", "computer"))
  expect_null(compare_with_reference(res, D$ref$coefs))
  expect_equal(nrow(res$coefs), 3)
  res2 <- fit_model(D$panel, "ger_sec", DEFAULT_PREDICTORS, sample = "2019-20")
  expect_true(is.na(reference_spec(res2)))
})

test_that("invalid or underpowered specifications fail with a clear message", {
  expect_error(fit_model(D$panel, "ger_sec", character()))
  expect_error(fit_model(D$panel, "not_a_var", "ptr_sec"))
  tiny <- D$panel[D$panel$year == "2021-22", ][1:3, ]
  expect_error(fit_model(tiny, "ger_sec", DEFAULT_PREDICTORS), "Too few observations")
})

test_that("VIF helper matches car::vif", {
  skip_if_not_installed("car")
  res <- fit_model(D$panel, "ger_sec", c("elec", "water", "computer", "internet"))
  expect_equal(res$diag$max_vif, max(car::vif(res$fit)), tolerance = TOL)
  expect_true(is.na(max_vif(res$data, "elec")))
})

test_that("ANOVA by region reproduces the committed summary, Tukey and group means", {
  ref_a <- read_out("anova_summary.csv"); ref_t <- read_out("anova_tukey.csv"); ref_g <- read_out("anova_group_means.csv")
  for (o in names(MODEL_OUTCOMES)) {
    a <- fit_anova_region(D$panel, o)
    r <- dplyr::filter(ref_a, outcome == o)
    for (cn in setdiff(names(r), "outcome")) expect_equal(a$summary[[cn]], r[[cn]], tolerance = TOL, info = paste(o, cn))
    rt <- dplyr::filter(ref_t, outcome == o)
    expect_equal(a$tukey$pair, rt$pair)
    for (cn in c("diff", "lwr", "upr", "p_adj")) expect_equal(a$tukey[[cn]], rt[[cn]], tolerance = TOL)
    rg <- dplyr::filter(ref_g, outcome == o)
    expect_equal(a$group_means$mean, rg$mean, tolerance = TOL)
    expect_equal(a$group_means$n, rg$n)
  }
})
