# Shared setup: project root, app functions, loaded data bundle.
ROOT <- normalizePath(testthat::test_path("..", ".."))
for (f in c("data_prep.R", "models.R", "plots.R")) source(file.path(ROOT, "app", "R", f), local = FALSE)
APP_DATA <- file.path(ROOT, "app", "data")
D <- load_app_data(APP_DATA)
read_out <- function(f) readr::read_csv(file.path(ROOT, "output", f), show_col_types = FALSE, progress = FALSE)
