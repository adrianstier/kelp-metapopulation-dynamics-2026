# ==============================================================================
# 08_hydra_effect.R
# Analysis of the spatial hydra effect (Q4)
# ==============================================================================

source(here::here("R", "00_setup.R"))

# ==============================================================================
# BACKGROUND: THE HYDRA EFFECT
# ==============================================================================

#' The "hydra effect" hypothesis (Boettiger et al. 2018):
#'
#' In metapopulations, local extinction can paradoxically promote regional
#' persistence by preventing synchronization. When all patches are occupied,
#' they tend to synchronize and crash together. But if some patches go extinct,
#' the remaining patches can maintain asynchronous dynamics, providing a
#' "rescue effect" that stabilizes the metapopulation.
#'
#' Key signature: NEGATIVE temporal autocorrelation in patch occupancy
#'   - If a patch is occupied at time t, it's more likely to be empty at t+1
#'   - This creates the "hydra" pattern: extinction followed by recolonization
#'
#' Test using:
#'   - Presence/absence (occupancy) model
#'   - AR1 spatiotemporal field
#'   - Negative AR1 coefficient (ρ < 0) supports hydra hypothesis

# ==============================================================================
# 1. PREPARE OCCUPANCY DATA
# ==============================================================================

#' Convert continuous kelp data to presence/absence

prepare_occupancy_data <- function(data, threshold = 0) {

  message("Preparing occupancy data...")
  message("  Occupancy threshold: ", threshold)

  data <- data |>
    mutate(
      # Binary presence/absence
      presence = as.integer(kelp_area > threshold),

      # Time index
      time_id = as.integer(as.factor(paste(year, quarter, sep = "_")))
    )

  # Summary
  n_present <- sum(data$presence, na.rm = TRUE)
  n_total <- nrow(data)
  occupancy_rate <- n_present / n_total * 100

  message("  Total observations: ", n_total)
  message("  Occupied: ", n_present, " (", round(occupancy_rate, 1), "%)")

  return(data)
}

# ==============================================================================
# 2. FIT OCCUPANCY MODEL
# ==============================================================================

#' Fit occupancy model with AR1 spatiotemporal field
#'
#' This is the key model for testing the hydra effect

fit_occupancy_ar1 <- function(data, mesh) {

  message("Fitting occupancy model with AR1 spatiotemporal field...")

  # Binomial model for presence/absence
  fit <- sdmTMB(
    formula = presence ~ sst_mean + wave_hs_mean + mei + npgo,
    data = data,
    mesh = mesh,
    family = binomial(link = "logit"),
    time = "time_id",
    spatial = "on",
    spatiotemporal = "ar1",  # AR1 for testing hydra effect
    silent = FALSE
  )

  # Extract and interpret AR1 coefficient
  ar1_params <- tidy(fit, effects = "ran_pars", conf.int = TRUE) |>
    filter(term == "rho")

  message("\n=== HYDRA EFFECT TEST ===")
  message("AR1 coefficient (ρ): ", round(ar1_params$estimate, 3))
  message("95% CI: [", round(ar1_params$conf.low, 3), ", ",
          round(ar1_params$conf.high, 3), "]")

  if (ar1_params$estimate < 0 && ar1_params$conf.high < 0) {
    message("\n** SIGNIFICANT NEGATIVE ρ: Evidence supports hydra effect **")
    message("   Local extinction associated with subsequent recolonization")
  } else if (ar1_params$estimate < 0) {
    message("\n* Negative ρ but CI includes zero: Suggestive but inconclusive")
  } else {
    message("\n  Positive ρ: Standard persistence dynamics (no hydra effect)")
  }

  return(fit)
}

#' Compare occupancy models with different spatiotemporal structures

compare_occupancy_models <- function(data, mesh) {

  message("Comparing occupancy model structures...")

  models <- list()

  # No spatiotemporal
  message("  Fitting: No spatiotemporal")
  models[["none"]] <- sdmTMB(
    formula = presence ~ sst_mean + wave_hs_mean + mei + npgo,
    data = data, mesh = mesh, family = binomial(),
    spatial = "on", spatiotemporal = "off",
    silent = TRUE
  )

  # IID
  message("  Fitting: IID spatiotemporal")
  models[["iid"]] <- sdmTMB(
    formula = presence ~ sst_mean + wave_hs_mean + mei + npgo,
    data = data, mesh = mesh, family = binomial(),
    time = "time_id", spatial = "on", spatiotemporal = "iid",
    silent = TRUE
  )

  # AR1
  message("  Fitting: AR1 spatiotemporal")
  models[["ar1"]] <- sdmTMB(
    formula = presence ~ sst_mean + wave_hs_mean + mei + npgo,
    data = data, mesh = mesh, family = binomial(),
    time = "time_id", spatial = "on", spatiotemporal = "ar1",
    silent = TRUE
  )

  # Comparison
  comparison <- tibble(
    model = names(models),
    AIC = sapply(models, AIC),
    converged = sapply(models, function(x) x$model$convergence == 0)
  ) |>
    mutate(deltaAIC = AIC - min(AIC, na.rm = TRUE)) |>
    arrange(AIC)

  message("\nModel comparison:")
  print(comparison)

  return(list(models = models, comparison = comparison))
}

# ==============================================================================
# 3. VISUALIZE OCCUPANCY DYNAMICS
# ==============================================================================

#' Plot occupancy time series

plot_occupancy_timeseries <- function(data) {

  # Regional occupancy over time
  regional <- data |>
    group_by(year, quarter) |>
    summarize(
      occupancy_rate = mean(presence, na.rm = TRUE) * 100,
      n_patches = n(),
      n_occupied = sum(presence, na.rm = TRUE),
      .groups = "drop"
    ) |>
    mutate(date = ymd(paste(year, quarter * 3, "15", sep = "-")))

  p <- ggplot(regional, aes(x = date, y = occupancy_rate)) +
    geom_line(color = "darkgreen", linewidth = 0.8) +
    geom_smooth(method = "loess", span = 0.2, se = TRUE, alpha = 0.2) +
    labs(
      title = "Regional Kelp Patch Occupancy Over Time",
      subtitle = "Percentage of patches occupied",
      x = NULL,
      y = "Occupancy Rate (%)"
    ) +
    scale_y_continuous(limits = c(0, 100)) +
    theme_minimal()

  return(p)
}

#' Plot turnover patterns (extinction/colonization)

plot_turnover <- function(data) {

  # Calculate patch-level turnover
  turnover <- data |>
    arrange(patch_id, time_id) |>
    group_by(patch_id) |>
    mutate(
      prev_presence = lag(presence),
      event = case_when(
        presence == 1 & prev_presence == 0 ~ "Colonization",
        presence == 0 & prev_presence == 1 ~ "Extinction",
        presence == 1 & prev_presence == 1 ~ "Persistence",
        presence == 0 & prev_presence == 0 ~ "Absent",
        TRUE ~ NA_character_
      )
    ) |>
    ungroup()

  # Aggregate by time
  turnover_summary <- turnover |>
    filter(!is.na(event)) |>
    group_by(year, quarter, event) |>
    summarize(n = n(), .groups = "drop") |>
    group_by(year, quarter) |>
    mutate(pct = n / sum(n) * 100) |>
    ungroup() |>
    mutate(date = ymd(paste(year, quarter * 3, "15", sep = "-")))

  p <- ggplot(turnover_summary |> filter(event %in% c("Colonization", "Extinction")),
              aes(x = date, y = n, fill = event)) +
    geom_bar(stat = "identity", position = "dodge") +
    scale_fill_manual(values = c("Colonization" = "blue", "Extinction" = "red")) +
    labs(
      title = "Patch Turnover Events",
      x = NULL,
      y = "Number of Events",
      fill = "Event"
    ) +
    theme_minimal()

  return(p)
}

# ==============================================================================
# 4. PATCH-LEVEL HYDRA ANALYSIS
# ==============================================================================

#' Analyze individual patch temporal autocorrelation

analyze_patch_autocorrelation <- function(data) {

  message("Analyzing patch-level temporal autocorrelation...")

  # Calculate lag-1 autocorrelation for each patch
  patch_acf <- data |>
    group_by(patch_id) |>
    arrange(time_id) |>
    summarize(
      # Autocorrelation in presence
      acf_presence = cor(presence, lag(presence, 1), use = "complete.obs"),
      # Autocorrelation in kelp area (if positive)
      acf_kelp = cor(kelp_area, lag(kelp_area, 1), use = "complete.obs"),
      # Occupancy rate
      occupancy = mean(presence, na.rm = TRUE),
      # Number of observations
      n_obs = n(),
      .groups = "drop"
    )

  # Summary statistics
  message("\nPatch autocorrelation summary:")
  message("  Mean ACF (presence): ", round(mean(patch_acf$acf_presence, na.rm = TRUE), 3))
  message("  Patches with negative ACF: ",
          sum(patch_acf$acf_presence < 0, na.rm = TRUE), " / ", nrow(patch_acf))

  # Distribution plot
  p <- ggplot(patch_acf, aes(x = acf_presence)) +
    geom_histogram(bins = 30, fill = "steelblue", color = "white", alpha = 0.7) +
    geom_vline(xintercept = 0, linetype = "dashed", color = "red", linewidth = 1) +
    geom_vline(xintercept = mean(patch_acf$acf_presence, na.rm = TRUE),
               linetype = "solid", color = "blue", linewidth = 1) +
    labs(
      title = "Distribution of Patch-Level Temporal Autocorrelation",
      subtitle = "Red = zero, Blue = mean across patches",
      x = "Lag-1 Autocorrelation in Occupancy",
      y = "Number of Patches"
    ) +
    theme_minimal()

  return(list(data = patch_acf, plot = p))
}

#' Map spatial pattern of autocorrelation

map_autocorrelation <- function(patch_acf, patches_sf) {

  patches_map <- patches_sf |>
    left_join(patch_acf, by = "patch_id")

  p <- ggplot(patches_map) +
    geom_sf(aes(fill = acf_presence), color = NA) +
    scale_fill_gradient2(
      low = "purple", mid = "white", high = "orange",
      midpoint = 0,
      name = "Temporal\nAutocorrelation"
    ) +
    labs(
      title = "Spatial Pattern of Occupancy Autocorrelation",
      subtitle = "Purple = negative (hydra-like), Orange = positive (persistent)"
    ) +
    theme_minimal()

  return(p)
}

# ==============================================================================
# 5. MECHANISTIC INTERPRETATION
# ==============================================================================

#' Test if extinction-recolonization is density-dependent

test_density_dependence <- function(data) {

  message("Testing density-dependence in occupancy dynamics...")

  # Calculate neighborhood occupancy
  # (This requires spatial information about patch neighbors)

  # For each patch-time, calculate:
  # 1. Current occupancy
  # 2. Previous occupancy
  # 3. Neighborhood occupancy (within X km)

  # Simple logistic regression test
  turnover <- data |>
    arrange(patch_id, time_id) |>
    group_by(patch_id) |>
    mutate(
      prev_presence = lag(presence),
      prev_kelp = lag(kelp_area)
    ) |>
    ungroup() |>
    filter(!is.na(prev_presence))

  # Model colonization given previous absence
  absent_data <- turnover |> filter(prev_presence == 0)

  if (nrow(absent_data) > 0) {
    col_model <- glm(presence ~ prev_kelp + sst_mean + mei,
                     data = absent_data, family = binomial())

    message("\nColonization model (given previous absence):")
    print(summary(col_model)$coefficients)
  }

  # Model extinction given previous presence
  present_data <- turnover |> filter(prev_presence == 1)

  if (nrow(present_data) > 0) {
    ext_model <- glm(presence ~ prev_kelp + sst_mean + mei,
                     data = present_data, family = binomial())

    message("\nPersistence model (given previous presence):")
    print(summary(ext_model)$coefficients)
  }

  return(list(colonization = col_model, persistence = ext_model))
}

# ==============================================================================
# 6. SIMULATION: HYDRA EFFECT IMPLICATIONS
# ==============================================================================

#' Simulate metapopulation dynamics under different scenarios
#'
#' Compare:
#'   - High synchrony (no hydra) vs
#'   - Low synchrony (with hydra effect)

simulate_hydra_dynamics <- function(n_patches = 20, n_years = 100,
                                    rho = 0.5, # AR1 coefficient
                                    sigma = 0.5) { # Noise level

  message("Simulating metapopulation dynamics...")
  message("  AR1 (rho): ", rho)
  message("  n_patches: ", n_patches)

  # Initialize
  set.seed(42)
  occupancy <- matrix(NA, nrow = n_years, ncol = n_patches)
  occupancy[1, ] <- rbinom(n_patches, 1, 0.5)

  # Simulate with AR1 dynamics
  for (t in 2:n_years) {
    for (i in 1:n_patches) {
      # Logit of occupancy probability depends on previous state
      logit_p <- rho * (occupancy[t-1, i] * 2 - 1) + rnorm(1, 0, sigma)
      p <- plogis(logit_p)
      occupancy[t, i] <- rbinom(1, 1, p)
    }
  }

  # Calculate metrics
  regional_occupancy <- rowMeans(occupancy)
  cv_occupancy <- sd(regional_occupancy) / mean(regional_occupancy)

  # Count extinctions (regional occupancy = 0)
  n_extinctions <- sum(regional_occupancy == 0)

  message("  Regional CV: ", round(cv_occupancy, 3))
  message("  Complete extinctions: ", n_extinctions)

  return(list(
    occupancy = occupancy,
    regional = regional_occupancy,
    cv = cv_occupancy,
    extinctions = n_extinctions
  ))
}

#' Compare simulations across AR1 range

compare_ar1_scenarios <- function() {

  rho_values <- seq(-0.9, 0.9, by = 0.2)
  results <- list()

  for (rho in rho_values) {
    sim <- simulate_hydra_dynamics(rho = rho, n_patches = 50, n_years = 200)
    results[[as.character(rho)]] <- tibble(
      rho = rho,
      cv = sim$cv,
      mean_occupancy = mean(sim$regional),
      extinctions = sim$extinctions
    )
  }

  result_df <- bind_rows(results)

  p <- ggplot(result_df, aes(x = rho, y = cv)) +
    geom_line(linewidth = 1) +
    geom_point(size = 3) +
    geom_vline(xintercept = 0, linetype = "dashed", color = "red") +
    labs(
      title = "Metapopulation Stability vs. Temporal Autocorrelation",
      subtitle = "Lower CV = more stable",
      x = "AR1 Coefficient (ρ)",
      y = "CV of Regional Occupancy"
    ) +
    annotate("text", x = -0.5, y = max(result_df$cv) * 0.9,
             label = "Hydra regime\n(negative ρ)", hjust = 0.5) +
    annotate("text", x = 0.5, y = max(result_df$cv) * 0.9,
             label = "Persistence regime\n(positive ρ)", hjust = 0.5) +
    theme_minimal()

  return(list(data = result_df, plot = p))
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================

if (sys.nframe() == 0) {

  message("="
, rep("=", 70) |> paste(collapse=""))
  message("HYDRA EFFECT ANALYSIS")
  message("=", rep("=", 70) |> paste(collapse=""))

  # Load data
  # analysis_data <- read_csv(file.path(paths$data_processed, "kelp_analysis_data.csv"))
  # mesh <- readRDS(file.path(paths$data_processed, "sdmtmb_mesh.rds"))
  # patches_sf <- st_read(file.path(paths$data_raw, "patches", "kelp_patches.shp"))

  # --- 1. Prepare occupancy data ---
  # occ_data <- prepare_occupancy_data(analysis_data, threshold = 0)

  # --- 2. Fit occupancy model ---
  # occ_fit <- fit_occupancy_ar1(occ_data, mesh)

  # --- 3. Model comparison ---
  # occ_comparison <- compare_occupancy_models(occ_data, mesh)

  # --- 4. Visualize occupancy dynamics ---
  # p_occ_ts <- plot_occupancy_timeseries(occ_data)
  # p_turnover <- plot_turnover(occ_data)

  # --- 5. Patch-level analysis ---
  # patch_acf <- analyze_patch_autocorrelation(occ_data)
  # p_acf_map <- map_autocorrelation(patch_acf$data, patches_sf)

  # --- 6. Simulations ---
  # sim_comparison <- compare_ar1_scenarios()

  # --- 7. Save results ---
  # saveRDS(occ_fit, file.path(paths$output_models, "hydra_occupancy.rds"))
  # ggsave(file.path(paths$output_figures, "hydra_occupancy_ts.png"), p_occ_ts, width = 10, height = 6)
  # ggsave(file.path(paths$output_figures, "hydra_acf_distribution.png"), patch_acf$plot, width = 8, height = 6)

  message("\nHydra effect template created. Uncomment code after data is ready.")
}
