# ==============================================================================
# 03_exploratory.R
# Exploratory data analysis and visualization
# ==============================================================================

source(here::here("R", "00_setup.R"))

# ==============================================================================
# 1. TEMPORAL PATTERNS
# ==============================================================================

#' Plot regional kelp time series

plot_regional_timeseries <- function(data) {

  # Aggregate to regional total
  regional <- data |>
    group_by(year, quarter) |>
    summarize(
      total_kelp = sum(kelp_area, na.rm = TRUE),
      mean_kelp = mean(kelp_area, na.rm = TRUE),
      n_patches = n_distinct(patch_id),
      .groups = "drop"
    ) |>
    mutate(date = ymd(paste(year, quarter * 3, "15", sep = "-")))

  # Time series plot
  p1 <- ggplot(regional, aes(x = date, y = total_kelp)) +
    geom_line(color = "darkgreen", linewidth = 0.8) +
    geom_smooth(method = "loess", span = 0.2, se = TRUE, alpha = 0.2) +
    labs(
      title = "Regional Kelp Canopy Time Series",
      subtitle = "Southern California Bight, 1984-present",
      x = NULL,
      y = "Total Kelp Canopy Area (m²)"
    ) +
    scale_y_continuous(labels = scales::comma) +
    theme_minimal() +
    theme(plot.title = element_text(face = "bold"))

  return(p1)
}

#' Plot kelp dynamics for individual patches

plot_patch_timeseries <- function(data, n_patches = 20) {

  # Select subset of patches (spread across region)
  selected_patches <- data |>
    group_by(patch_id) |>
    summarize(
      mean_kelp = mean(kelp_area, na.rm = TRUE),
      lat = first(Y)
    ) |>
    arrange(lat) |>
    slice(seq(1, n(), length.out = n_patches)) |>
    pull(patch_id)

  patch_data <- data |>
    filter(patch_id %in% selected_patches) |>
    mutate(date = ymd(paste(year, quarter * 3, "15", sep = "-")))

  p <- ggplot(patch_data, aes(x = date, y = kelp_area)) +
    geom_line(alpha = 0.7) +
    facet_wrap(~patch_id, scales = "free_y", ncol = 4) +
    labs(
      title = "Individual Patch Dynamics",
      x = NULL,
      y = "Kelp Area"
    ) +
    theme_minimal() +
    theme(
      strip.text = element_text(size = 8),
      axis.text = element_text(size = 7)
    )

  return(p)
}

# ==============================================================================
# 2. SPATIAL PATTERNS
# ==============================================================================

#' Map mean kelp abundance by patch

map_mean_kelp <- function(data, patches_sf) {

  # Calculate patch-level means
  patch_means <- data |>
    group_by(patch_id) |>
    summarize(
      mean_kelp = mean(kelp_area, na.rm = TRUE),
      cv_kelp = sd(kelp_area, na.rm = TRUE) / mean_kelp,
      n_obs = n()
    )

  # Join to spatial data
  patches_plot <- patches_sf |>
    left_join(patch_means, by = "patch_id")

  # Map
  p <- ggplot(patches_plot) +
    geom_sf(aes(fill = mean_kelp), color = NA) +
    scale_fill_viridis_c(
      name = "Mean Kelp\nArea (m²)",
      option = "G",
      trans = "log10",
      labels = scales::comma
    ) +
    labs(
      title = "Mean Kelp Canopy by Patch",
      subtitle = "1984-present average"
    ) +
    theme_minimal() +
    theme(
      legend.position = "right",
      axis.text = element_blank(),
      axis.ticks = element_blank()
    )

  return(p)
}

#' Map coefficient of variation (variability)

map_kelp_variability <- function(data, patches_sf) {

  patch_cv <- data |>
    group_by(patch_id) |>
    summarize(
      cv_kelp = sd(kelp_area, na.rm = TRUE) / mean(kelp_area, na.rm = TRUE)
    )

  patches_plot <- patches_sf |>
    left_join(patch_cv, by = "patch_id")

  p <- ggplot(patches_plot) +
    geom_sf(aes(fill = cv_kelp), color = NA) +
    scale_fill_viridis_c(
      name = "CV",
      option = "C"
    ) +
    labs(
      title = "Kelp Canopy Variability by Patch",
      subtitle = "Coefficient of variation (SD/mean)"
    ) +
    theme_minimal()

  return(p)
}

# ==============================================================================
# 3. COVARIATE RELATIONSHIPS
# ==============================================================================

#' Plot kelp vs. environmental covariates

plot_covariate_relationships <- function(data) {

  # Prepare data for plotting
  plot_data <- data |>
    select(kelp_area, sst_mean, wave_hs_mean, mei) |>
    pivot_longer(-kelp_area, names_to = "covariate", values_to = "value")

  p <- ggplot(plot_data, aes(x = value, y = kelp_area)) +
    geom_point(alpha = 0.1, size = 0.5) +
    geom_smooth(method = "gam", formula = y ~ s(x, bs = "cs"), color = "red") +
    facet_wrap(~covariate, scales = "free_x") +
    scale_y_log10(labels = scales::comma) +
    labs(
      title = "Kelp-Environment Relationships",
      x = "Covariate Value",
      y = "Kelp Area (log scale)"
    ) +
    theme_minimal()

  return(p)
}

#' Plot kelp response to ENSO

plot_enso_response <- function(data) {

  # Aggregate by ENSO state
  enso_summary <- data |>
    mutate(
      enso_state = case_when(
        mei > 1 ~ "El Niño",
        mei < -1 ~ "La Niña",
        TRUE ~ "Neutral"
      ),
      enso_state = factor(enso_state, levels = c("La Niña", "Neutral", "El Niño"))
    ) |>
    group_by(enso_state, patch_id) |>
    summarize(mean_kelp = mean(kelp_area, na.rm = TRUE), .groups = "drop")

  p <- ggplot(enso_summary, aes(x = enso_state, y = mean_kelp, fill = enso_state)) +
    geom_boxplot() +
    scale_fill_manual(values = c("La Niña" = "blue", "Neutral" = "gray", "El Niño" = "red")) +
    scale_y_log10(labels = scales::comma) +
    labs(
      title = "Kelp Response to ENSO State",
      x = NULL,
      y = "Mean Kelp Area (log scale)"
    ) +
    theme_minimal() +
    theme(legend.position = "none")

  return(p)
}

# ==============================================================================
# 4. TEMPORAL AUTOCORRELATION
# ==============================================================================

#' Assess autocorrelation structure

plot_autocorrelation <- function(data) {

  # Calculate autocorrelation for each patch
  acf_by_patch <- data |>
    group_by(patch_id) |>
    arrange(year, quarter) |>
    summarize(
      acf_lag1 = cor(kelp_area, lag(kelp_area, 1), use = "complete.obs"),
      acf_lag2 = cor(kelp_area, lag(kelp_area, 2), use = "complete.obs"),
      acf_lag4 = cor(kelp_area, lag(kelp_area, 4), use = "complete.obs"),
      .groups = "drop"
    )

  # Reshape for plotting
  acf_long <- acf_by_patch |>
    pivot_longer(-patch_id, names_to = "lag", values_to = "acf") |>
    mutate(lag = factor(lag, levels = c("acf_lag1", "acf_lag2", "acf_lag4"),
                        labels = c("1 quarter", "2 quarters", "1 year")))

  p <- ggplot(acf_long, aes(x = lag, y = acf)) +
    geom_boxplot(fill = "steelblue", alpha = 0.5) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "red") +
    labs(
      title = "Temporal Autocorrelation in Kelp Dynamics",
      subtitle = "Distribution across patches",
      x = "Lag",
      y = "Autocorrelation Coefficient"
    ) +
    theme_minimal()

  return(p)
}

# ==============================================================================
# 5. SPATIAL SYNCHRONY
# ==============================================================================

#' Calculate and visualize spatial synchrony

analyze_spatial_synchrony <- function(data) {

  message("Calculating spatial synchrony...")

  # Create patch x time matrix
  kelp_matrix <- data |>
    select(patch_id, year, quarter, kelp_area) |>
    unite("time", year, quarter) |>
    pivot_wider(names_from = patch_id, values_from = kelp_area) |>
    select(-time) |>
    as.matrix()

  # Calculate pairwise correlations
  cor_matrix <- cor(kelp_matrix, use = "pairwise.complete.obs")

  # Get patch coordinates
  patch_coords <- data |>
    distinct(patch_id, X, Y)

  # Calculate pairwise distances
  dist_matrix <- as.matrix(dist(patch_coords[, c("X", "Y")]))

  # Prepare data for synchrony-distance plot
  n_patches <- nrow(cor_matrix)
  sync_dist <- tibble(
    distance = dist_matrix[lower.tri(dist_matrix)],
    synchrony = cor_matrix[lower.tri(cor_matrix)]
  )

  # Plot synchrony vs distance
  p <- ggplot(sync_dist, aes(x = distance, y = synchrony)) +
    geom_point(alpha = 0.1, size = 0.5) +
    geom_smooth(method = "gam", formula = y ~ s(x, bs = "cs"), color = "red") +
    labs(
      title = "Spatial Synchrony Decay",
      x = "Distance Between Patches (km)",
      y = "Correlation in Kelp Dynamics"
    ) +
    theme_minimal()

  return(list(cor_matrix = cor_matrix, plot = p))
}

#' Cluster patches by dynamic similarity

cluster_patches <- function(data, n_clusters = 5) {

  message("Clustering patches by dynamic similarity...")

  # Create standardized time series matrix
  kelp_matrix <- data |>
    group_by(patch_id) |>
    mutate(kelp_std = scale(kelp_area)) |>
    ungroup() |>
    select(patch_id, year, quarter, kelp_std) |>
    unite("time", year, quarter) |>
    pivot_wider(names_from = time, values_from = kelp_std) |>
    column_to_rownames("patch_id") |>
    as.matrix()

  # Hierarchical clustering on correlation distance
  cor_dist <- as.dist(1 - cor(t(kelp_matrix), use = "pairwise.complete.obs"))
  hclust_result <- hclust(cor_dist, method = "ward.D2")

  # Cut tree into clusters
  clusters <- cutree(hclust_result, k = n_clusters)

  cluster_assignments <- tibble(
    patch_id = names(clusters),
    cluster = as.factor(clusters)
  )

  return(list(clusters = cluster_assignments, dendrogram = hclust_result))
}

# ==============================================================================
# 6. SUMMARY STATISTICS TABLE
# ==============================================================================

#' Generate summary statistics table

create_summary_table <- function(data) {

  summary_stats <- data |>
    summarize(
      n_observations = n(),
      n_patches = n_distinct(patch_id),
      n_years = n_distinct(year),
      date_range = paste(min(year), max(year), sep = "-"),

      # Kelp statistics
      kelp_mean = mean(kelp_area, na.rm = TRUE),
      kelp_median = median(kelp_area, na.rm = TRUE),
      kelp_sd = sd(kelp_area, na.rm = TRUE),
      kelp_zeros_pct = mean(kelp_area == 0, na.rm = TRUE) * 100,

      # Environmental statistics
      sst_mean = mean(sst_mean, na.rm = TRUE),
      sst_range = paste(round(min(sst_mean, na.rm = TRUE), 1),
                        round(max(sst_mean, na.rm = TRUE), 1), sep = "-"),
      mei_range = paste(round(min(mei, na.rm = TRUE), 2),
                        round(max(mei, na.rm = TRUE), 2), sep = " to ")
    )

  return(summary_stats)
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================

if (sys.nframe() == 0) {

  message("="
, rep("=", 70) |> paste(collapse=""))
  message("EXPLORATORY DATA ANALYSIS")
  message("=", rep("=", 70) |> paste(collapse=""))

  # Load processed data
  # analysis_data <- read_csv(file.path(paths$data_processed, "kelp_analysis_data.csv"))
  # patches_sf <- st_read(file.path(paths$data_raw, "patches", "kelp_patches.shp"))

  # Generate plots
  # p1 <- plot_regional_timeseries(analysis_data)
  # p2 <- plot_patch_timeseries(analysis_data, n_patches = 16)
  # p3 <- map_mean_kelp(analysis_data, patches_sf)
  # p4 <- plot_covariate_relationships(analysis_data)
  # p5 <- plot_enso_response(analysis_data)
  # p6 <- plot_autocorrelation(analysis_data)

  # Spatial synchrony analysis
  # sync_results <- analyze_spatial_synchrony(analysis_data)
  # cluster_results <- cluster_patches(analysis_data, n_clusters = 5)

  # Save plots
  # ggsave(file.path(paths$output_figures, "01_regional_timeseries.png"), p1, width = 10, height = 6)
  # ggsave(file.path(paths$output_figures, "02_patch_timeseries.png"), p2, width = 12, height = 10)
  # ggsave(file.path(paths$output_figures, "03_mean_kelp_map.png"), p3, width = 8, height = 10)
  # ggsave(file.path(paths$output_figures, "04_covariate_relationships.png"), p4, width = 10, height = 8)
  # ggsave(file.path(paths$output_figures, "05_enso_response.png"), p5, width = 8, height = 6)
  # ggsave(file.path(paths$output_figures, "06_autocorrelation.png"), p6, width = 8, height = 6)
  # ggsave(file.path(paths$output_figures, "07_spatial_synchrony.png"), sync_results$plot, width = 8, height = 6)

  # Summary table
  # summary_stats <- create_summary_table(analysis_data)
  # write_csv(summary_stats, file.path(paths$output_tables, "summary_statistics.csv"))

  message("\nEDA template created. Uncomment code after processed data is available.")
}
