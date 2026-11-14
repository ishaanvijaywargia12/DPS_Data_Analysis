# India state boundaries for the choropleth: district polygons from
# udit-001/india-maps-data (data/raw/geo/india_states.geojson), dissolved to
# the 36 states/UTs and simplified for plotting.
suppressMessages({ library(sf); library(dplyr) })
source("R/clean_states.R")

load_india_states <- function(path = "data/raw/geo/india_states.geojson", tol = 2000) {
  g <- st_read(path, quiet = TRUE) |> st_make_valid()
  g$state <- standardize_state(g$st_nm)
  stopifnot(!anyNA(g$state))
  suppressMessages(sf_use_s2(FALSE))
  out <- g |> group_by(state) |> summarise(geometry = st_union(geometry), .groups = "drop") |>
    st_transform(7755)                        # India Albers (metres) for simplification
  out <- st_simplify(out, dTolerance = tol, preserveTopology = TRUE) |>
    st_make_valid() |> st_collection_extract("POLYGON") |>
    group_by(state) |> summarise(geometry = st_union(geometry), .groups = "drop") |>
    st_cast("MULTIPOLYGON") |> st_transform(4326)
  stopifnot(setequal(out$state, STATE_REGIONS$state))
  out
}
