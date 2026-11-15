# Plot builders (plotly / ggplot2). Colours: categorical slots from the
# validated default palette, one-hue sequential ramp for magnitude.
suppressPackageStartupMessages({ library(plotly); library(ggplot2); library(dplyr) })

PAL <- c(blue = "#2a78d6", orange = "#eb6834", aqua = "#1baf7a", yellow = "#eda100",
         magenta = "#e87ba4", green = "#008300", violet = "#6250d6", red = "#e34948")
SERIES_COLS <- unname(PAL)          # fixed order, assigned by position, never cycled
INK <- "#0b0b0b"; INK2 <- "#52514e"; GRID <- "#e4e3df"; NO_DATA <- "#d9d9d6"
SEQ <- list(c(0, "#dbe8f8"), c(0.5, "#5b9be0"), c(1, "#0f3f80"))

theme_dash <- function(base = 12) {
  theme_minimal(base_size = base) +
    theme(panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = GRID, linewidth = .4),
          axis.text = element_text(colour = INK2), axis.title = element_text(colour = INK2),
          strip.text = element_text(colour = INK, face = "bold", size = base - 1),
          legend.position = "bottom", legend.title = element_blank(), legend.text = element_text(colour = INK2),
          plot.margin = margin(6, 10, 6, 6))
}

fmt <- function(x, digits = 3) ifelse(is.na(x), "n/a", format(signif(x, digits), big.mark = ",", trim = TRUE))

seq_colour <- function(v, lo, hi) {
  ramp <- colorRamp(vapply(SEQ, `[`, "", 2))
  t <- if (hi > lo) (v - lo) / (hi - lo) else rep(.5, length(v))
  out <- rep(NO_DATA, length(v)); ok <- !is.na(v)
  m <- ramp(pmin(pmax(t[ok], 0), 1)); out[ok] <- rgb(m[, 1], m[, 2], m[, 3], maxColorValue = 255)
  out
}

#' State choropleth from plain polygon coordinates (one filled trace per state).
plot_choropleth <- function(polys, vals, label, year) {
  lo <- min(vals$value, na.rm = TRUE); hi <- max(vals$value, na.rm = TRUE)
  cols <- setNames(seq_colour(vals$value[match(names(polys), vals$state)], lo, hi), names(polys))
  p <- plot_ly()
  for (s in names(polys)) {
    v <- vals$value[match(s, vals$state)]
    p <- add_trace(p, x = polys[[s]]$x, y = polys[[s]]$y, type = "scatter", mode = "lines",
                   fill = "toself", fillcolor = cols[[s]], line = list(color = "#ffffff", width = .7),
                   hoveron = "fills", text = paste0("<b>", s, "</b><br>", label, ": ", fmt(v)),
                   hoverinfo = "text", name = s, showlegend = FALSE)
  }
  p |> add_trace(x = rep(78, 2), y = rep(22, 2), type = "scatter", mode = "markers", hoverinfo = "none",
                 showlegend = FALSE, marker = list(size = 1e-3, opacity = 0, color = c(lo, hi), cmin = lo, cmax = hi,
                 colorscale = SEQ, showscale = TRUE, colorbar = list(title = list(text = "", side = "right"), len = .55, thickness = 12,
                 tickfont = list(color = INK2)))) |>
    layout(xaxis = list(visible = FALSE, scaleanchor = "y", scaleratio = 1 / cos(22 * pi / 180)),
           yaxis = list(visible = FALSE), margin = list(l = 0, r = 0, t = 8, b = 0),
           paper_bgcolor = "rgba(0,0,0,0)", plot_bgcolor = "rgba(0,0,0,0)", hoverlabel = list(font = list(size = 13))) |>
    config(displayModeBar = FALSE)
}

#' Ranked horizontal bars for the states (national value drawn as a reference line).
plot_ranked_bars <- function(vals, label, national = NA_real_) {
  d <- vals |> filter(!is.na(value)) |> arrange(value) |> mutate(state = factor(state, state))
  p <- plot_ly(d, x = ~value, y = ~state, type = "bar", orientation = "h",
               marker = list(color = PAL[["blue"]]),
               text = ~paste0("<b>", state, "</b><br>", label, ": ", fmt(value)), hoverinfo = "text")
  shapes <- if (!is.na(national)) list(list(type = "line", x0 = national, x1 = national, y0 = 0, y1 = 1, yref = "paper",
                                            line = list(color = PAL[["orange"]], width = 2, dash = "dash"))) else list()
  p |> layout(shapes = shapes, xaxis = list(title = label, gridcolor = GRID, zeroline = FALSE),
              yaxis = list(title = "", tickfont = list(size = 10)), bargap = .25,
              margin = list(l = 10, r = 10, t = 8, b = 40),
              annotations = if (!is.na(national)) list(list(x = national, y = 1.02, yref = "paper", text = paste("India:", fmt(national)),
                                                           showarrow = FALSE, xanchor = "left", font = list(color = INK2, size = 11))) else list()) |>
    config(displayModeBar = FALSE)
}

#' Small multiples: one state against the national figure over the years.
plot_state_vs_national <- function(sv, catalog, state) {
  d <- sv |> mutate(label = sub(" \\(mean.*", "", indicator_label(catalog, id)), label = factor(label, unique(label))) |>
    tidyr::pivot_longer(c(state_value, national), names_to = "series", values_to = "value") |>
    mutate(series = factor(ifelse(series == "state_value", state, "India"), c(state, "India")),
           tip = paste0(series, " ", year, ": ", fmt(value)))
  g <- ggplot(d, aes(year, value, colour = series, group = series, linetype = series, text = tip)) +
    geom_line(linewidth = 1) + geom_point(size = 2.4) +
    facet_wrap(~label, scales = "free_y", ncol = 3, labeller = label_wrap_gen(22)) +
    scale_colour_manual(values = setNames(c(PAL[["blue"]], PAL[["orange"]]), c(state, "India"))) +
    scale_linetype_manual(values = setNames(c("solid", "dashed"), c(state, "India"))) +
    labs(x = NULL, y = NULL) + theme_dash(11) + theme(strip.text = element_text(size = 9, colour = INK, face = "bold"), panel.spacing = unit(1.4, "lines"))
  ggplotly(g, tooltip = "text") |> layout(legend = list(orientation = "h", y = -.12, title = list(text = "")), margin = list(t = 40)) |> config(displayModeBar = FALSE)
}

#' Selected states over the years for one indicator.
plot_compare_lines <- function(d, label) {
  sts <- unique(d$state)
  d <- d |> mutate(state = factor(state, sts), tip = paste0(state, " ", year, ": ", fmt(value)))
  g <- ggplot(d, aes(year, value, colour = state, group = state, text = tip)) +
    geom_line(linewidth = 1) + geom_point(size = 2.6) +
    scale_colour_manual(values = setNames(SERIES_COLS[seq_along(sts)], sts)) +
    labs(x = NULL, y = label) + theme_dash(12)
  ggplotly(g, tooltip = "text") |> layout(legend = list(orientation = "h", y = -.15, title = list(text = ""))) |> config(displayModeBar = FALSE)
}

#' Scatter of two indicators across states with an OLS line.
plot_scatter <- function(d, fit, xlab, ylab, highlight = character()) {
  d <- d |> mutate(hl = state %in% highlight,
                   tip = paste0("<b>", state, "</b><br>", xlab, ": ", fmt(x), "<br>", ylab, ": ", fmt(y)))
  p <- plot_ly() |>
    add_markers(data = filter(d, !hl), x = ~x, y = ~y, text = ~tip, hoverinfo = "text", name = "States/UTs",
                marker = list(color = PAL[["blue"]], size = 10, line = list(color = "#ffffff", width = 1.5)))
  if (any(d$hl)) p <- p |> add_markers(data = filter(d, hl), x = ~x, y = ~y, text = ~tip, hoverinfo = "text", name = "Selected",
                marker = list(color = PAL[["orange"]], size = 13, line = list(color = "#ffffff", width = 1.5)))
  if (!is.null(fit)) {
    xs <- range(d$x); ln <- tibble::tibble(x = xs, y = fit$intercept + fit$slope * xs)
    p <- p |> add_lines(data = ln, x = ~x, y = ~y, name = "OLS line", hoverinfo = "none",
                        line = list(color = INK2, width = 2, dash = "dash"))
  }
  p |> layout(xaxis = list(title = xlab, gridcolor = GRID, zeroline = FALSE), yaxis = list(title = ylab, gridcolor = GRID, zeroline = FALSE),
              legend = list(orientation = "h", y = -.2), margin = list(t = 8)) |> config(displayModeBar = FALSE)
}

#' Residuals vs fitted for a fit_model() result.
plot_residuals <- function(res) {
  d <- tibble::tibble(fitted = fitted(res$fit), resid = residuals(res$fit), state = res$data$state)
  plot_ly(d, x = ~fitted, y = ~resid, type = "scatter", mode = "markers", hoverinfo = "text",
          text = ~paste0("<b>", state, "</b><br>fitted ", fmt(fitted), "<br>residual ", fmt(resid)),
          marker = list(color = PAL[["blue"]], size = 9, line = list(color = "#fff", width = 1.2))) |>
    layout(xaxis = list(title = "Fitted value", gridcolor = GRID, zeroline = FALSE),
           yaxis = list(title = "Residual", gridcolor = GRID, zeroline = TRUE, zerolinecolor = INK2),
           margin = list(t = 8)) |> config(displayModeBar = FALSE)
}

#' Outcome vs one predictor with the fitted simple line (raw data).
plot_model_scatter <- function(res, x) {
  d <- res$data |> transmute(state, x = .data[[x]], y = .data[[res$outcome]])
  plot_scatter(d, scatter_fit(d), MODEL_PREDICTORS[[x]], MODEL_OUTCOMES[[res$outcome]])
}

plot_region_box <- function(a, label) {
  d <- a$data |> mutate(region = reorder(region, .data[[a$summary$outcome]], median))
  plot_ly(d, x = ~region, y = d[[a$summary$outcome]], type = "box", boxpoints = "all", jitter = .4, pointpos = 0,
          text = ~state, hoverinfo = "text+y", fillcolor = "rgba(42,120,214,.25)",
          line = list(color = PAL[["blue"]]), marker = list(color = PAL[["blue"]], size = 7)) |>
    layout(xaxis = list(title = ""), yaxis = list(title = label, gridcolor = GRID), showlegend = FALSE,
           margin = list(t = 8)) |> config(displayModeBar = FALSE)
}
