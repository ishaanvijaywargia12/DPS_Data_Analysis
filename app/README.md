# Dashboard (Shiny)

Interactive view over the project's own processed data: national KPIs, state choropleth/ranked bars, state explorer, state comparison and indicator scatter, regression/ANOVA model tab, and a filterable data table with CSV download.

```bash
# from the project root
Rscript 05_app_data.R                                   # refresh app/data from data/processed + output
Rscript -e 'shiny::runApp("app")'                       # run locally
NOT_CRAN=true Rscript -e 'testthat::test_dir("tests/testthat")'   # tests (incl. shinytest2 smoke test)
```

Deploy to shinyapps.io (not done by the build; needs your own account):

```bash
Rscript -e 'rsconnect::writeManifest("app", appPrimaryDoc = "app.R")'   # refresh app/manifest.json after code changes
Rscript -e 'rsconnect::setAccountInfo(name = "<account>", token = "<token>", secret = "<secret>")'
Rscript -e 'rsconnect::deployApp("app", appName = "dps-udise-dashboard")'
```

`app/` is self-contained (data in `app/data/`, helpers in `app/R/`). Do not edit `app/data/` by hand; it is rebuilt by `05_app_data.R`.
