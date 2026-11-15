test_that("the app data bundle is in sync with the project's processed data", {
  expect_identical(readLines(file.path(APP_DATA, "analysis_panel.csv")),
                   readLines(file.path(ROOT, "data", "processed", "analysis_panel.csv")))
  for (f in c("regression_coefficients", "regression_diagnostics", "anova_summary", "anova_tukey"))
    expect_identical(readLines(file.path(APP_DATA, "reference", paste0(f, ".csv"))),
                     readLines(file.path(ROOT, "output", paste0(f, ".csv"))))
})

test_that("panel covers 36 states/UTs x 3 years", {
  expect_equal(nrow(D$panel), 108)
  expect_length(D$states, 36)
  expect_equal(D$years, c("2019-20", "2020-21", "2021-22"))
  expect_setequal(names(D$polys), D$states)
  expect_equal(sum(D$panel$dps_branches[D$panel$year == "2021-22"]), 177)
})

test_that("indicator catalogue is unique and every id has data", {
  expect_false(anyDuplicated(D$catalog$id) > 0)
  expect_false(anyDuplicated(D$catalog$label) > 0)
  expect_setequal(unique(D$ind$id), D$catalog$id)
  expect_equal(sum(D$catalog$group == "Core analysis variables"), nrow(CORE_VARS))
  ext <- D$ind |> dplyr::filter(!id %in% CORE_VARS$id, state != "India")
  # every extended series is defined for 36 states in all 3 years, not just present
  per <- ext |> dplyr::group_by(id) |> dplyr::summarise(n_states = dplyr::n_distinct(state), n_years = dplyr::n_distinct(year))
  expect_true(all(per$n_states == 36 & per$n_years == 3))
})

test_that("national KPI values equal the India rows of the raw tidy UDISE+ table", {
  u <- readr::read_csv(file.path(ROOT, "data", "processed", "udise_long.csv.gz"), show_col_types = FALSE, progress = FALSE)
  src <- readr::read_csv(file.path(ROOT, "output", "analysis_variable_sources.csv"), show_col_types = FALSE, progress = FALSE)
  chk <- dplyr::inner_join(dplyr::filter(src, var %in% c("ger_sec", "dropout_sec", "transition_sec_hs", "ptr_sec")),
                           dplyr::filter(u, state == "India"), by = c("indicator", "year"))
  expect_equal(nrow(chk), 12)
  for (i in seq_len(nrow(chk)))
    expect_equal(D$national[[chk$var[i]]][D$national$year == chk$year[i]], chk$value[i])
})

test_that("national enrolment equals the sum of the 36 states", {
  s <- tapply(D$panel$enrolment_total, D$panel$year, sum)
  expect_equal(D$national$enrolment_total, as.numeric(s[D$national$year]))
})

test_that("kpi_table reports the change against the previous year", {
  k <- kpi_table(D$national, c("ger_sec", "dropout_sec"), "2021-22")
  expect_equal(k$value, c(79.6, 12.6))
  expect_equal(k$change, c(79.6 - 79.8, 12.6 - 14.6))
  expect_equal(unique(k$previous_year), "2020-21")
  expect_true(all(is.na(kpi_table(D$national, "ger_sec", "2019-20")$change)))
})

test_that("state_values excludes the national row and ranks are consistent", {
  v <- state_values(D$ind, "dropout_sec", "2021-22")
  expect_equal(nrow(v), 36); expect_false("India" %in% v$state)
  r <- state_vs_national(D$ind, "Kerala", c("ger_sec", "ptr_sec"))
  expect_equal(nrow(r), 6)
  g <- state_values(D$ind, "ger_sec", "2021-22")
  expect_equal(r$rank[r$id == "ger_sec" & r$year == "2021-22"], 1 + sum(g$value > g$value[g$state == "Kerala"], na.rm = TRUE))
  expect_equal(r$national[r$id == "ger_sec" & r$year == "2021-22"], 79.6)
})

test_that("scatter_fit equals lm() and rejects degenerate input", {
  d <- scatter_data(D$ind, "infra_index", "dropout_sec", "2021-22")
  f <- scatter_fit(d); m <- lm(y ~ x, d)
  expect_equal(f$slope, unname(coef(m)[2])); expect_equal(f$r2, summary(m)$r.squared); expect_equal(f$n, nrow(d))
  expect_null(scatter_fit(d[1:2, ]))
})
