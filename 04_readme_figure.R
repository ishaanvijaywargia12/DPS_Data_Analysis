# Step 4: static figure used in README.md. Run: Rscript 04_readme_figure.R
suppressMessages({ library(ggplot2); library(dplyr); library(patchwork) })
source("R/clean_states.R"); source("R/geo.R")
shp <- suppressWarnings(load_india_states()); cs <- readr::read_csv("data/processed/analysis_panel.csv", show_col_types = FALSE) |> filter(year == "2021-22")
m <- left_join(shp, cs, by = "state")
p1 <- ggplot(m) + geom_sf(aes(fill = dropout_sec), colour = "white", linewidth = .2) +
  scale_fill_viridis_c(option = "rocket", direction = -1, name = "%") + labs(title = "Secondary dropout rate, 2021-22") + theme_void()
p2 <- ggplot(m) + geom_sf(aes(fill = dps_per_million_students), colour = "white", linewidth = .2) +
  scale_fill_viridis_c(option = "mako", direction = -1, name = "per m") + labs(title = "DPS branches per million students") + theme_void()
ggsave("figures/readme_maps.png", p1 + p2, width = 10, height = 5, dpi = 120, bg = "white")
