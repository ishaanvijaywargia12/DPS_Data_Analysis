# DPS x UDISE+ education dashboard. Built only on the project's own processed
# data (see ../05_app_data.R). Helper functions live in R/ (auto-sourced).
library(shiny); library(bslib); library(plotly); library(DT)
library(dplyr); library(tidyr); library(readr); library(ggplot2); library(lmtest); library(sandwich)

D <- load_app_data("data")
CHOICES <- indicator_choices(D$catalog)
LAB <- function(id) indicator_label(D$catalog, id)
NAT_YEARS <- D$years
OUT_CH <- setNames(names(MODEL_OUTCOMES), MODEL_OUTCOMES)
PRED_CH <- setNames(names(MODEL_PREDICTORS), MODEL_PREDICTORS)
DEFAULT_COMPARE <- intersect(c("Kerala", "Bihar", "Delhi"), D$states)

fmt_p <- function(p) ifelse(is.na(p), "", ifelse(p < 0.001, "<0.001", formatC(p, digits = 3, format = "f")))
fmt_n <- function(x, d = 2) ifelse(is.na(x), "n/a", formatC(x, digits = d, format = "f", big.mark = ","))

ui <- page_navbar(
  id = "main_nav",
  title = "Education Performance Analytics: UDISE+ and DPS branches",
  theme = bs_theme(version = 5, primary = "#2a78d6", base_font = font_collection("system-ui", "-apple-system", "Segoe UI", "sans-serif")),
  fillable = FALSE,
  header = tags$style(HTML(".value-box-title{font-size:.85rem}.small-note{color:#52514e;font-size:.85rem}")),

  nav_panel("Overview",
    layout_sidebar(
      sidebar = sidebar(width = 300,
        radioButtons("ov_year", "Year", choices = NAT_YEARS, selected = tail(NAT_YEARS, 1), inline = TRUE),
        selectizeInput("ov_ind", "Indicator", choices = CHOICES, selected = "dropout_sec"),
        radioButtons("ov_view", "View", c("Map" = "map", "Ranked bars" = "bars"), inline = TRUE),
        p(class = "small-note", "Map and bars show the 36 states/UTs; the dashed bar line is the national (India) figure from UDISE+.")),
      h5("National figures (India), selected year"),
      uiOutput("kpis"),
      card(card_header(textOutput("ov_title")), plotlyOutput("ov_plot", height = "620px"), full_screen = TRUE))),

  nav_panel("State explorer",
    layout_sidebar(
      sidebar = sidebar(width = 300,
        selectInput("ex_state", "State / UT", choices = D$states, selected = "Karnataka"),
        selectizeInput("ex_inds", "Indicators (up to 9)", choices = CHOICES, multiple = TRUE,
                       selected = c("ger_sec", "dropout_sec", "transition_sec_hs", "ptr_sec", "infra_index", "computer"),
                       options = list(maxItems = 9))),
      uiOutput("ex_facts"),
      card(card_header("State vs national, by year"), plotlyOutput("ex_plot", height = "520px"), full_screen = TRUE),
      layout_column_wrap(width = 1 / 2,
        card(card_header("Values, national figure and rank (1 = highest of the 36)"), DTOutput("ex_table")),
        card(card_header("DPS branches listed in this state"), DTOutput("ex_dps"))))),

  nav_panel("Compare",
    navset_card_tab(
      nav_panel("States side by side",
        layout_sidebar(
          sidebar = sidebar(width = 300,
            selectInput("cp_states", "States / UTs (2 to 6)", D$states, selected = DEFAULT_COMPARE, multiple = TRUE),
            selectizeInput("cp_ind", "Indicator", CHOICES, selected = "ger_sec")),
          plotlyOutput("cp_plot", height = "420px"), DTOutput("cp_table"))),
      nav_panel("Indicator scatter",
        layout_sidebar(
          sidebar = sidebar(width = 300,
            selectizeInput("sc_x", "X axis", CHOICES, selected = "infra_index"),
            selectizeInput("sc_y", "Y axis", CHOICES, selected = "dropout_sec"),
            radioButtons("sc_year", "Year", NAT_YEARS, selected = tail(NAT_YEARS, 1), inline = TRUE),
            selectInput("sc_hl", "Highlight states", D$states, multiple = TRUE)),
          plotlyOutput("sc_plot", height = "500px"), uiOutput("sc_stats"))))),

  nav_panel("Model",
    navset_card_tab(
      nav_panel("Regression",
        layout_sidebar(
          sidebar = sidebar(width = 320,
            selectInput("m_out", "Outcome", OUT_CH, selected = "dropout_sec"),
            checkboxGroupInput("m_pred", "Predictors", PRED_CH, selected = DEFAULT_PREDICTORS),
            radioButtons("m_sample", "Sample", c(setNames(rev(NAT_YEARS), rev(NAT_YEARS)),
                         "All 3 years pooled (year effects, state-clustered SE)" = POOLED), selected = "2021-22"),
            checkboxInput("m_nodelhi", "Exclude Delhi", FALSE),
            checkboxInput("m_onlydps", "Only states with at least one DPS branch", FALSE),
            p(class = "small-note", "OLS with HC3 heteroskedasticity-robust errors. The default specification is the one in the report.")),
          uiOutput("m_status"),
          card(card_header("Coefficients"), DTOutput("m_coefs")),
          card(card_header("Fit and assumption checks"), DTOutput("m_diag")),
          layout_column_wrap(width = 1 / 2,
            card(card_header(uiOutput("m_scatter_head")), plotlyOutput("m_scatter", height = "330px")),
            card(card_header("Residuals vs fitted"), plotlyOutput("m_resid", height = "330px"))))),
      nav_panel("ANOVA by region",
        layout_sidebar(
          sidebar = sidebar(width = 320,
            selectInput("a_out", "Outcome", OUT_CH, selected = "dropout_sec"),
            radioButtons("a_year", "Year", rev(NAT_YEARS), selected = "2021-22", inline = TRUE),
            p(class = "small-note", "One-way ANOVA across six analyst-defined regions, with Welch, Kruskal-Wallis and Tukey HSD. Region sizes are small (3 to 8 states).")),
          card(card_header("ANOVA and assumption tests"), DTOutput("a_sum")),
          layout_column_wrap(width = 1 / 2,
            card(card_header("By region"), plotlyOutput("a_box", height = "340px")),
            card(card_header("Tukey HSD pairwise differences"), DTOutput("a_tukey")))))),
  ),

  nav_panel("Data",
    layout_sidebar(
      sidebar = sidebar(width = 300,
        radioButtons("d_set", "Dataset",
                     c("Analysis panel (36 states x 3 years, 18 columns)" = "panel",
                       "Dashboard indicators, long (core + extended)" = "ind",
                       "DPS branches (177)" = "dps",
                       "Full UDISE+ tidy panel (all indicator series)" = "udise")),
        downloadButton("d_dl", "Download filtered rows (CSV)"),
        p(class = "small-note", style = "margin-top:.8rem", "Use the filter boxes under the column names; the download respects them and the search box.")),
      DTOutput("d_table"))),
  nav_spacer(),
  nav_item(tags$a(href = "https://github.com/ishaanvijaywargia12/DPS_Data_Analysis", target = "_blank", "Project on GitHub"))
)

server <- function(input, output, session) {
  # ---------------- Overview
  output$kpis <- renderUI({
    k <- kpi_table(D$national, KPI_IDS, input$ov_year)
    boxes <- lapply(seq_len(nrow(k)), function(i) {
      ch <- k$change[i]
      note <- if (is.na(ch)) "first year" else if (round(ch, 2) == 0) paste("no change vs", k$previous_year[i]) else sprintf("%+.2f vs %s", ch, k$previous_year[i])
      value_box(title = sub(" \\(mean.*", "", LAB(k$id[i])), value = fmt_n(k$value[i], 2), p(note), height = "135px")
    })
    do.call(layout_column_wrap, c(list(width = 1 / 3, fill = FALSE), boxes))
  })
  ov_vals <- reactive(state_values(D$ind, input$ov_ind, input$ov_year))
  output$ov_title <- renderText(paste0(LAB(input$ov_ind), ", ", input$ov_year))
  output$ov_plot <- renderPlotly({
    v <- ov_vals(); lab <- LAB(input$ov_ind)
    if (input$ov_view == "map") plot_choropleth(D$polys, v, lab, input$ov_year)
    else plot_ranked_bars(v, lab, national_values(D$ind, input$ov_ind) |> filter(year == input$ov_year) |> pull(value))
  })

  # ---------------- State explorer
  ex_row <- reactive(D$panel |> filter(state == input$ex_state))
  output$ex_facts <- renderUI({
    r <- ex_row() |> filter(year == tail(NAT_YEARS, 1))
    layout_column_wrap(width = 1 / 4, fill = FALSE,
      value_box("DPS branches listed", value = r$dps_branches, p("snapshot, 2024-25"), height = "110px"),
      value_box("DPS branches per million students", value = fmt_n(r$dps_per_million_students, 2), height = "110px"),
      value_box("Region / type", value = r$region, p(r$type), height = "110px"),
      value_box("Total enrolment 2021-22", value = sprintf("%.1f million", r$enrolment_total / 1e6), height = "110px"))
  })
  ex_sv <- reactive({ req(length(input$ex_inds) > 0); state_vs_national(D$ind, input$ex_state, input$ex_inds) })
  output$ex_plot <- renderPlotly(plot_state_vs_national(ex_sv(), D$catalog, input$ex_state))
  output$ex_table <- renderDT({
    ex_sv() |> mutate(Indicator = LAB(id)) |>
      transmute(Indicator, Year = year, Value = state_value, India = national, Rank = rank, Of = n_ranked) |>
      datatable(rownames = FALSE, options = list(pageLength = 8, dom = "tip", scrollX = TRUE)) |>
      formatRound(c("Value", "India"), 2)
  })
  output$ex_dps <- renderDT({
    D$dps |> filter(state == input$ex_state) |> transmute(School = School_Name, Website, Source = source) |>
      datatable(rownames = FALSE, options = list(pageLength = 8, dom = "tip", scrollX = TRUE,
                language = list(emptyTable = "No DPS branches listed for this state/UT in the source pages")))
  })

  # ---------------- Compare
  cp_states <- reactive({ s <- input$cp_states; validate(need(length(s) >= 2, "Pick at least two states/UTs."),
                                                         need(length(s) <= 6, "Pick at most six states/UTs.")); s })
  cp_data <- reactive(D$ind |> filter(id == input$cp_ind, state %in% cp_states()) |>
                        mutate(state = factor(state, cp_states())) |> arrange(state, year))
  output$cp_plot <- renderPlotly({ d <- cp_data(); d$state <- as.character(d$state); plot_compare_lines(d, LAB(input$cp_ind)) })
  output$cp_table <- renderDT({
    cp_data() |> mutate(state = as.character(state)) |> select(state, year, value) |>
      pivot_wider(names_from = year, values_from = value) |> rename(`State / UT` = state) |>
      datatable(rownames = FALSE, options = list(dom = "t", scrollX = TRUE)) |> formatRound(NAT_YEARS, 2)
  })
  sc_d <- reactive(scatter_data(D$ind, input$sc_x, input$sc_y, input$sc_year))
  sc_f <- reactive(scatter_fit(sc_d()))
  output$sc_plot <- renderPlotly({
    validate(need(input$sc_x != input$sc_y, "Choose two different indicators."), need(nrow(sc_d()) >= 3, "Too few states with both indicators."))
    plot_scatter(sc_d(), sc_f(), LAB(input$sc_x), LAB(input$sc_y), input$sc_hl)
  })
  output$sc_stats <- renderUI({
    f <- sc_f(); req(f, input$sc_x != input$sc_y)
    p(class = "small-note", sprintf("OLS line: slope %.3f, intercept %.2f | Pearson r = %.3f, R² = %.3f, p = %s | n = %d states/UTs. Observational; correlation is not causation.",
                                      f$slope, f$intercept, f$r, f$r2, fmt_p(f$p), f$n))
  })

  # ---------------- Model: regression
  m_res <- reactive({
    validate(need(length(input$m_pred) >= 1, "Select at least one predictor."))
    tryCatch(fit_model(D$panel, input$m_out, input$m_pred, input$m_sample, input$m_nodelhi, input$m_onlydps),
             error = function(e) { validate(conditionMessage(e)) })
  })
  output$m_status <- renderUI({
    res <- m_res(); cmp <- compare_with_reference(res, D$ref$coefs)
    if (is.null(cmp)) return(div(class = "alert alert-secondary", sprintf(
      "Custom specification (n = %d). It has no counterpart in the committed report results.", nobs(res$fit))))
    ok <- cmp$complete && cmp$max_abs_diff < 1e-8
    div(class = if (ok) "alert alert-success" else "alert alert-danger", sprintf(
      "Matches the committed report results (spec \"%s\"): %d coefficients, largest absolute difference %.1e in estimate, robust SE and p-values. n = %d.",
      cmp$spec, cmp$n_terms, cmp$max_abs_diff, nobs(res$fit)))
  })
  output$m_coefs <- renderDT({
    res <- m_res(); nm <- c(`(Intercept)` = "Intercept", MODEL_PREDICTORS)
    res$coefs |> mutate(term = ifelse(term %in% names(nm), nm[term], sub("factor\\(year\\)", "Year ", term))) |>
      transmute(Term = term, Estimate = estimate, `Robust SE` = se_robust, `Robust p` = p_robust, `OLS p` = p_ols,
                `95% CI low (OLS)` = ci_low, `95% CI high (OLS)` = ci_high) |>
      datatable(rownames = FALSE, options = list(dom = "t", scrollX = TRUE, pageLength = 20)) |>
      formatSignif(c("Estimate", "Robust SE", "Robust p", "OLS p", "95% CI low (OLS)", "95% CI high (OLS)"), 4)
  })
  output$m_diag <- renderDT({
    g <- m_res()$diag
    tibble::tibble(Statistic = c("Observations", "R²", "Adjusted R²", "Model F-test p", "Shapiro-Wilk p (residual normality)",
                                 "Breusch-Pagan p (constant variance)", "Max VIF (collinearity)", "Max Cook's distance", "Obs. with Cook's D > 4/n"),
                   Value = unlist(g[1, c("n", "r2", "adj_r2", "f_p", "shapiro_p", "breusch_pagan_p", "max_vif", "max_cooks", "n_cooks_gt_4n")])) |>
      datatable(rownames = FALSE, options = list(dom = "t", pageLength = 12)) |> formatSignif("Value", 4)
  })
  output$m_scatter_head <- renderUI({
    selectInput("m_x", NULL, setNames(input$m_pred, MODEL_PREDICTORS[input$m_pred]), width = "100%")
  })
  output$m_scatter <- renderPlotly({ req(input$m_x %in% input$m_pred); plot_model_scatter(m_res(), input$m_x) })
  output$m_resid <- renderPlotly(plot_residuals(m_res()))

  # ---------------- Model: ANOVA
  a_res <- reactive(fit_anova_region(D$panel, input$a_out, input$a_year))
  output$a_sum <- renderDT({
    s <- a_res()$summary
    tibble::tibble(Statistic = c("F", "df (between, within)", "ANOVA p", "Effect size eta²", "Shapiro-Wilk p (residuals)",
                                 "Levene (Brown-Forsythe) p", "Welch ANOVA p", "Kruskal-Wallis p", "n"),
                   Value = c(fmt_n(s$F, 3), paste0(s$df1, ", ", s$df2), signif(s$p, 4), fmt_n(s$eta_sq, 3), signif(s$shapiro_resid_p, 4),
                             signif(s$levene_p, 4), signif(s$welch_p, 4), signif(s$kruskal_p, 4), s$n)) |>
      datatable(rownames = FALSE, options = list(dom = "t", pageLength = 12))
  })
  output$a_box <- renderPlotly(plot_region_box(a_res(), MODEL_OUTCOMES[[input$a_out]]))
  output$a_tukey <- renderDT({
    a_res()$tukey |> transmute(Pair = pair, Difference = diff, `CI low` = lwr, `CI high` = upr, `Adj. p` = p_adj) |>
      datatable(rownames = FALSE, options = list(pageLength = 8, dom = "tip", order = list(list(4, "asc")), scrollX = TRUE)) |>
      formatSignif(c("Difference", "CI low", "CI high", "Adj. p"), 4)
  })

  # ---------------- Data
  udise <- reactive(readr::read_csv(file.path(D$dir, "udise_long.csv.gz"), show_col_types = FALSE, progress = FALSE))
  d_data <- reactive({
    switch(input$d_set,
      panel = D$panel,
      ind   = D$ind |> mutate(indicator = LAB(id)) |> select(state, year, id, indicator, value),
      dps   = D$dps,
      udise = udise() |> select(state, year, indicator, value, unit, table_id))
  })
  output$d_table <- renderDT({
    datatable(d_data(), filter = "top", rownames = FALSE, options = list(pageLength = 15, scrollX = TRUE))
  }, server = TRUE)
  output$d_dl <- downloadHandler(
    filename = function() paste0("dps_udise_", input$d_set, "_filtered.csv"),
    content = function(file) {
      rows <- input$d_table_rows_all
      d <- d_data(); if (!is.null(rows)) d <- d[rows, , drop = FALSE]
      readr::write_csv(d, file)
    })
}

shinyApp(ui, server)
