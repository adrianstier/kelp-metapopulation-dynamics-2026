# ==============================================================================
# 07_models_tier4.R
# Tier 4: Climate projections under CMIP6 scenarios
# ==============================================================================

source(here::here("R", "00_setup.R"))

# ==============================================================================
# 1. PROJECTION MODEL STRUCTURE
# ==============================================================================

#' Fit projection-ready model (per Eric Ward's guidance)
#'
#' Key insight from Eric Ward:
#'   - DROP spatiotemporal random fields for projections
#'   - RETAIN spatial field (persistent structure)
#'   - RETAIN SVCs if they improve fit
#'
#' Rationale: Spatiotemporal fields capture unexplained temporal variation
#' which we can't predict into the future. But spatial structure and
#' covariate relationships can be projected.

fit_projection_model <- function(data, mesh, family = tweedie()) {

  message("Fitting projection-ready model...")
  message("  Note: Dropping spatiotemporal field per Eric Ward guidance")

  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  # Fit model with spatial field but NO spatiotemporal
  fit <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    spatial = "on",           # Retain spatial structure
    spatiotemporal = "off",   # DROP for projections
    # Optionally add SVCs if Tier 3 showed improvement:
    # spatial_varying = ~ 0 + sst_mean,
    silent = FALSE
  )

  message("  Model fit complete (projection-ready)")

  return(fit)
}

#' Compare projection model to full spatiotemporal model

compare_projection_vs_full <- function(data, mesh, family = tweedie()) {

  message("Comparing projection model to full spatiotemporal model...")

  data <- data |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  # Full model (Tier 2)
  message("  Fitting full spatiotemporal model...")
  fit_full <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    time = "time_id",
    spatial = "on",
    spatiotemporal = "ar1",
    silent = TRUE
  )

  # Projection model (no spatiotemporal)
  message("  Fitting projection model...")
  fit_proj <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    spatial = "on",
    spatiotemporal = "off",
    silent = TRUE
  )

  comparison <- tibble(
    model = c("Full (ST)", "Projection"),
    AIC = c(AIC(fit_full), AIC(fit_proj)),
    spatial_sigma = c(
      tidy(fit_full, effects = "ran_pars") |> filter(term == "sigma_O") |> pull(estimate),
      tidy(fit_proj, effects = "ran_pars") |> filter(term == "sigma_O") |> pull(estimate)
    )
  )

  message("\nModel comparison:")
  print(comparison)
  message("\nNote: Projection model may have higher AIC but is required for forecasting")

  return(list(full = fit_full, projection = fit_proj, comparison = comparison))
}

# ==============================================================================
# 2. LOAD AND PROCESS CMIP6 PROJECTIONS
# ==============================================================================

#' Load CMIP6 SST projections for study region
#'
#' Expected scenarios:
#'   - SSP1-2.6: Low emissions (optimistic)
#'   - SSP2-4.5: Intermediate emissions (middle road)
#'   - SSP5-8.5: High emissions (pessimistic)

load_cmip6_projections <- function(cmip_dir = file.path(paths$data_raw, "cmip6")) {

  message("Loading CMIP6 projections...")

  # Expected structure:
  # cmip6/
  #   ssp126_sst.nc  (or .csv)
  #   ssp245_sst.nc
  #   ssp585_sst.nc

  # Placeholder - actual loading depends on data format
  # Typically NetCDF files downloaded from ESGF

  scenarios <- c("ssp126", "ssp245", "ssp585")

  projections <- list()

  for (scenario in scenarios) {

    # Load data (format depends on source)
    # Example: monthly SST at study region locations

    # Placeholder structure
    proj <- tibble(
      year = rep(2025:2100, each = 12),
      month = rep(1:12, times = length(2025:2100)),
      scenario = scenario,
      sst_mean = NA_real_  # Fill with actual data
    )

    projections[[scenario]] <- proj
  }

  message("  Loaded projections for scenarios: ", paste(scenarios, collapse = ", "))

  return(projections)
}

#' Process CMIP6 data to match model input format

process_cmip6 <- function(projections, patches_sf, reference_data) {

  message("Processing CMIP6 projections for model input...")

  # 1. Extract SST at patch locations
  # 2. Compute anomalies relative to baseline period
  # 3. Format to match training data structure

  # Baseline climatology from reference data
  baseline <- reference_data |>
    filter(year >= 1984, year <= 2010) |>
    group_by(patch_id, month) |>
    summarize(
      sst_baseline = mean(sst_mean, na.rm = TRUE),
      .groups = "drop"
    )

  processed <- list()

  for (scenario in names(projections)) {

    proj <- projections[[scenario]]

    # Join with baseline to get patch-specific values
    # Apply warming increment to baseline

    proj_formatted <- proj |>
      # This is simplified - actual processing would:
      # 1. Interpolate CMIP6 to patch locations
      # 2. Add baseline seasonal cycle
      # 3. Calculate derived metrics (MHW, degree-days, etc.)
      mutate(
        quarter = ceiling(month / 3),
        scenario = scenario
      )

    processed[[scenario]] <- proj_formatted
  }

  message("  Processing complete")

  return(processed)
}

# ==============================================================================
# 3. RUN PROJECTIONS
# ==============================================================================

#' Project kelp under climate scenarios
#'
#' Uses fitted model to predict kelp abundance under future conditions

project_kelp <- function(fit, projection_data, patches_sf) {

  message("Projecting kelp abundance under climate scenarios...")

  all_projections <- list()

  for (scenario in names(projection_data)) {

    message("  Projecting: ", scenario)

    proj_data <- projection_data[[scenario]]

    # Need to add patch coordinates and other covariates
    # Wave, ENSO, NPGO could be:
    #   - Held at climatological mean
    #   - Also projected from models
    #   - Varied in sensitivity analysis

    proj_data$wave_hs_mean <- mean(fit$data$wave_hs_mean, na.rm = TRUE)
    proj_data$mei <- 0  # Neutral ENSO
    proj_data$npgo <- 0 # Neutral NPGO

    # Predict
    predictions <- predict(fit, newdata = proj_data, type = "response")

    proj_data$kelp_predicted <- predictions$est
    proj_data$kelp_se <- predictions$est_se

    all_projections[[scenario]] <- proj_data
  }

  combined <- bind_rows(all_projections)

  message("  Projections complete for ", length(projection_data), " scenarios")

  return(combined)
}

#' Ensemble projections across multiple GCMs
#'
#' For robust projections, use multiple General Circulation Models

project_ensemble <- function(fit, gcm_projections) {

  message("Running ensemble projections across GCMs...")

  # gcm_projections is a list of projections from different GCMs
  # e.g., GFDL-ESM4, UKESM1-0-LL, CESM2, etc.

  gcm_names <- names(gcm_projections)
  ensemble_results <- list()

  for (gcm in gcm_names) {
    message("  GCM: ", gcm)

    proj_result <- project_kelp(fit, gcm_projections[[gcm]], NULL)
    proj_result$gcm <- gcm

    ensemble_results[[gcm]] <- proj_result
  }

  # Combine and compute ensemble statistics
  combined <- bind_rows(ensemble_results)

  ensemble_summary <- combined |>
    group_by(scenario, year, patch_id) |>
    summarize(
      kelp_mean = mean(kelp_predicted, na.rm = TRUE),
      kelp_sd = sd(kelp_predicted, na.rm = TRUE),
      kelp_q05 = quantile(kelp_predicted, 0.05, na.rm = TRUE),
      kelp_q50 = quantile(kelp_predicted, 0.50, na.rm = TRUE),
      kelp_q95 = quantile(kelp_predicted, 0.95, na.rm = TRUE),
      n_gcms = n(),
      .groups = "drop"
    )

  return(list(all = combined, summary = ensemble_summary))
}

# ==============================================================================
# 4. VISUALIZE PROJECTIONS
# ==============================================================================

#' Plot regional kelp projections over time

plot_projection_timeseries <- function(projections) {

  # Aggregate to regional total by year and scenario
  regional <- projections |>
    group_by(scenario, year) |>
    summarize(
      total_kelp = sum(kelp_predicted, na.rm = TRUE),
      se_kelp = sqrt(sum(kelp_se^2, na.rm = TRUE)),
      .groups = "drop"
    )

  # Scenario labels
  scenario_labels <- c(
    "ssp126" = "SSP1-2.6 (Low emissions)",
    "ssp245" = "SSP2-4.5 (Intermediate)",
    "ssp585" = "SSP5-8.5 (High emissions)"
  )

  p <- ggplot(regional, aes(x = year, y = total_kelp, color = scenario, fill = scenario)) +
    geom_ribbon(aes(ymin = total_kelp - 1.96*se_kelp,
                    ymax = total_kelp + 1.96*se_kelp),
                alpha = 0.2, color = NA) +
    geom_line(linewidth = 1) +
    scale_color_manual(
      values = c("ssp126" = "blue", "ssp245" = "orange", "ssp585" = "red"),
      labels = scenario_labels
    ) +
    scale_fill_manual(
      values = c("ssp126" = "blue", "ssp245" = "orange", "ssp585" = "red"),
      labels = scenario_labels
    ) +
    labs(
      title = "Projected Kelp Canopy Under Climate Scenarios",
      subtitle = "Southern California Bight, 2025-2100",
      x = "Year",
      y = "Total Kelp Canopy Area",
      color = "Scenario",
      fill = "Scenario"
    ) +
    scale_y_continuous(labels = scales::comma) +
    theme_minimal() +
    theme(legend.position = "bottom")

  return(p)
}

#' Map projected change by patch

map_projection_change <- function(projections, patches_sf,
                                  baseline_years = 2025:2034,
                                  future_years = 2090:2099,
                                  scenario = "ssp245") {

  # Calculate change
  baseline <- projections |>
    filter(scenario == !!scenario, year %in% baseline_years) |>
    group_by(patch_id) |>
    summarize(kelp_baseline = mean(kelp_predicted, na.rm = TRUE), .groups = "drop")

  future <- projections |>
    filter(scenario == !!scenario, year %in% future_years) |>
    group_by(patch_id) |>
    summarize(kelp_future = mean(kelp_predicted, na.rm = TRUE), .groups = "drop")

  change <- baseline |>
    left_join(future, by = "patch_id") |>
    mutate(
      abs_change = kelp_future - kelp_baseline,
      pct_change = (kelp_future - kelp_baseline) / kelp_baseline * 100
    )

  # Join to spatial
  patches_change <- patches_sf |>
    left_join(change, by = "patch_id")

  # Map
  p <- ggplot(patches_change) +
    geom_sf(aes(fill = pct_change), color = NA) +
    scale_fill_gradient2(
      low = "brown", mid = "white", high = "darkgreen",
      midpoint = 0,
      name = "% Change\n(2090s vs 2020s)",
      limits = c(-100, 100),
      oob = scales::squish
    ) +
    labs(
      title = paste("Projected Kelp Change:", scenario),
      subtitle = "End-century vs. baseline"
    ) +
    theme_minimal()

  return(p)
}

# ==============================================================================
# 5. QUANTIFY UNCERTAINTY
# ==============================================================================

#' Bootstrap confidence intervals for projections

bootstrap_projections <- function(fit, projection_data, n_boot = 100) {

  message("Bootstrapping projection uncertainty (n = ", n_boot, ")...")

  # Use sdmTMB's predict with nsim for uncertainty
  # This simulates from the posterior distribution of parameters

  proj_data <- projection_data[[1]]  # Example scenario

  # Predict with simulations
  predictions <- predict(fit, newdata = proj_data, nsim = n_boot)

  # The result includes `est` columns for each simulation
  # Can compute quantiles across simulations

  message("  Bootstrap complete")

  return(predictions)
}

#' Partition projection uncertainty
#'
#' Sources of uncertainty:
#'   1. Model parameter uncertainty
#'   2. Scenario uncertainty (SSP spread)
#'   3. GCM uncertainty (model spread)

partition_uncertainty <- function(ensemble_projections) {

  message("Partitioning projection uncertainty...")

  # ANOVA-style variance decomposition
  # Following Hawkins & Sutton (2009) approach

  variance_components <- ensemble_projections$all |>
    group_by(year) |>
    summarize(
      var_total = var(kelp_predicted, na.rm = TRUE),
      var_scenario = var(tapply(kelp_predicted, scenario, mean, na.rm = TRUE)),
      var_gcm = var(tapply(kelp_predicted, gcm, mean, na.rm = TRUE))
    ) |>
    mutate(
      var_residual = var_total - var_scenario - var_gcm,
      pct_scenario = var_scenario / var_total * 100,
      pct_gcm = var_gcm / var_total * 100,
      pct_residual = var_residual / var_total * 100
    )

  return(variance_components)
}

# ==============================================================================
# 6. THRESHOLD ANALYSIS
# ==============================================================================

#' Estimate probability of crossing critical thresholds
#'
#' Q2 asks about threshold dynamics - what level of decline triggers collapse?

threshold_analysis <- function(projections, threshold_pct = c(25, 50, 75)) {

  message("Analyzing threshold crossing probabilities...")

  # Calculate baseline (first decade of projections)
  baseline <- projections |>
    filter(year %in% 2025:2034) |>
    group_by(scenario, patch_id) |>
    summarize(kelp_baseline = mean(kelp_predicted, na.rm = TRUE), .groups = "drop")

  # For each year and scenario, calculate % of patches below threshold
  annual <- projections |>
    left_join(baseline, by = c("scenario", "patch_id")) |>
    mutate(pct_of_baseline = kelp_predicted / kelp_baseline * 100) |>
    group_by(scenario, year)

  threshold_probs <- list()

  for (thresh in threshold_pct) {
    probs <- annual |>
      summarize(
        pct_below_threshold = mean(pct_of_baseline < thresh, na.rm = TRUE) * 100,
        .groups = "drop"
      ) |>
      mutate(threshold = thresh)

    threshold_probs[[as.character(thresh)]] <- probs
  }

  result <- bind_rows(threshold_probs)

  # Plot
  p <- ggplot(result, aes(x = year, y = pct_below_threshold,
                          color = scenario, linetype = as.factor(threshold))) +
    geom_line(linewidth = 0.8) +
    scale_color_manual(
      values = c("ssp126" = "blue", "ssp245" = "orange", "ssp585" = "red")
    ) +
    labs(
      title = "Probability of Kelp Decline Below Thresholds",
      x = "Year",
      y = "% of Patches Below Threshold",
      color = "Scenario",
      linetype = "Threshold (% of baseline)"
    ) +
    theme_minimal()

  return(list(data = result, plot = p))
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================

if (sys.nframe() == 0) {

  message("="
, rep("=", 70) |> paste(collapse=""))
  message("TIER 4: CLIMATE PROJECTIONS")
  message("=", rep("=", 70) |> paste(collapse=""))

  # Load data
  # analysis_data <- read_csv(file.path(paths$data_processed, "kelp_analysis_data.csv"))
  # mesh <- readRDS(file.path(paths$data_processed, "sdmtmb_mesh.rds"))
  # patches_sf <- st_read(file.path(paths$data_raw, "patches", "kelp_patches.shp"))

  # --- 1. Fit projection model ---
  # proj_fit <- fit_projection_model(analysis_data, mesh)

  # --- 2. Load CMIP6 projections ---
  # cmip6_raw <- load_cmip6_projections()
  # cmip6_processed <- process_cmip6(cmip6_raw, patches_sf, analysis_data)

  # --- 3. Run projections ---
  # kelp_projections <- project_kelp(proj_fit, cmip6_processed, patches_sf)

  # --- 4. Visualize ---
  # p_timeseries <- plot_projection_timeseries(kelp_projections)
  # p_map <- map_projection_change(kelp_projections, patches_sf)

  # --- 5. Threshold analysis ---
  # thresholds <- threshold_analysis(kelp_projections)

  # --- 6. Save results ---
  # saveRDS(proj_fit, file.path(paths$output_models, "tier4_projection.rds"))
  # write_csv(kelp_projections, file.path(paths$output_tables, "kelp_projections.csv"))
  # ggsave(file.path(paths$output_figures, "tier4_projection_timeseries.png"),
  #        p_timeseries, width = 10, height = 6)

  message("\nTier 4 template created. Uncomment code after CMIP6 data is obtained.")
}
