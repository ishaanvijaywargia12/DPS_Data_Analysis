# shinytest2 smoke test: the app starts, every tab renders without Shiny errors,
# and the Model tab's default specification reports a match with the committed results.
skip_if_not_installed("shinytest2")
skip_if(is.null(chromote::find_chrome()), "no Chrome/Chromium found for shinytest2")

test_that("dashboard starts, tabs render, and the default model matches committed results", {
  app <- shinytest2::AppDriver$new(file.path(ROOT, "app"), name = "smoke", load_timeout = 60000,
                                   timeout = 30000, view = FALSE)
  on.exit(app$stop(), add = TRUE)
  app$wait_for_idle()

  no_errors <- function() {
    n <- app$get_js("document.querySelectorAll('.shiny-output-error:not(.shiny-output-error-validation)').length")
    expect_equal(n, 0)
  }
  open_tab <- function(label) {
    app$click(selector = sprintf("a.nav-link[data-value='%s']", label)); app$wait_for_idle(timeout = 20000)
  }

  # Overview: KPI cards + map
  expect_match(app$get_text("#kpis"), "Secondary GER", fixed = TRUE)
  expect_match(app$get_text("#kpis"), "79.60", fixed = TRUE)
  expect_match(app$get_text("#ov_title"), "Secondary dropout rate (%), 2021-22", fixed = TRUE)
  app$set_inputs(ov_year = "2019-20"); app$wait_for_idle()
  expect_match(app$get_text("#kpis"), "77.90", fixed = TRUE)         # national GER 2019-20 (first year: no prior change)
  app$set_inputs(ov_view = "bars"); app$wait_for_idle(); no_errors()

  open_tab("State explorer")
  app$set_inputs(ex_state = "Delhi"); app$wait_for_idle(); no_errors()
  expect_match(app$get_text("#ex_facts"), "South|North", perl = TRUE)

  open_tab("Compare"); app$wait_for_idle(); no_errors()
  expect_match(app$get_text("#cp_table"), "Kerala", fixed = TRUE)

  open_tab("Model"); app$wait_for_idle(timeout = 20000); no_errors()
  expect_match(app$get_text("#m_status"), "Matches the committed report results", fixed = TRUE)
  expect_match(app$get_text("#m_coefs"), "DPS branches per million students", fixed = TRUE)
  app$set_inputs(m_nodelhi = TRUE); app$wait_for_idle()
  expect_match(app$get_text("#m_status"), "excluding Delhi", fixed = TRUE)
  app$set_inputs(m_pred = c("ptr_sec", "computer")); app$wait_for_idle()
  expect_match(app$get_text("#m_status"), "Custom specification", fixed = TRUE)

  open_tab("Data"); app$wait_for_idle(); no_errors()
  expect_match(app$get_text("#d_table"), "Andhra Pradesh", fixed = TRUE)
})
