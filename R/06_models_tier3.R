# ==============================================================================
# 06_models_tier3.R
# Tier 3: Spatially varying coefficients (SVCs)
# ==============================================================================

source(here::here("R", "00_setup.R"))

# ==============================================================================
# 1. SPATIALLY VARYING COEFFICIENT MODELS
# ==============================================================================

#' Fit model with spatially varying coefficients
#'
#' Model structure:
#'   log(kelp)_t = intercept + [β_0 + β(s)]·SST + β₂·waves + ... + ω(s) + ε(s,t)
#'
#' Where β(s) is a spatially varying coefficient allowing the SST effect
#' to vary across space. This helps identify:
#'   - Thermal refugia (locations where kelp is less sensitive to warming)
#'   - Vulnerable areas (high thermal sensitivity)

fit_tier3_svc <- function(data, mesh,
                          svc_variables = "sst_mean",
                          family = tweedie()) {

  message("Fitting Tier 3 model with spatially varying coefficients...")
  message("  SVCs for: ", paste(svc_variables, collapse = ", "))

  data <- data |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  # Build formula with SVCs
  # SVCs are specified using spatial_varying argument

  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  fit <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    time = "time_id",
    spatial = "on",
    spatiotemporal = "ar1",
    spatial_varying = ~ 0 + sst_mean,  # SST effect varies spatially
    silent = FALSE
  )

  message("  Model fit complete")

  return(fit)
}

#' Fit model with multiple SVCs

fit_tier3_multi_svc <- function(data, mesh, family = tweedie()) {

  message("Fitting Tier 3 model with multiple SVCs...")

  data <- data |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  # Both SST and wave effects vary spatially
  fit <- sdmTMB(
    formula = formula,
    data = data,
    mesh = mesh,
    family = family,
    time = "time_id",
    spatial = "on",
    spatiotemporal = "ar1",
    spatial_varying = ~ 0 + sst_mean + wave_hs_mean,
    silent = FALSE
  )

  return(fit)
}

# ==============================================================================
# 2. COMPARE SVC MODEL STRUCTURES
# ==============================================================================

#' Compare models with different SVC configurations

compare_svc_models <- function(data, mesh, family = tweedie()) {

  message("Comparing SVC model configurations...")

  data <- data |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  formula <- kelp_area ~ sst_mean + wave_hs_mean + mei + npgo

  models <- list()

  # Model 1: No SVCs (Tier 2 baseline)
  message("  Fitting: No SVCs")
  models[["no_svc"]] <- sdmTMB(
    formula = formula, data = data, mesh = mesh, family = family,
    time = "time_id", spatial = "on", spatiotemporal = "ar1",
    silent = TRUE
  )

  # Model 2: SST SVC only
  message("  Fitting: SST SVC")
  models[["sst_svc"]] <- sdmTMB(
    formula = formula, data = data, mesh = mesh, family = family,
    time = "time_id", spatial = "on", spatiotemporal = "ar1",
    spatial_varying = ~ 0 + sst_mean,
    silent = TRUE
  )

  # Model 3: Wave SVC only
  message("  Fitting: Wave SVC")
  models[["wave_svc"]] <- sdmTMB(
    formula = formula, data = data, mesh = mesh, family = family,
    time = "time_id", spatial = "on", spatiotemporal = "ar1",
    spatial_varying = ~ 0 + wave_hs_mean,
    silent = TRUE
  )

  # Model 4: Both SVCs
  message("  Fitting: SST + Wave SVCs")
  tryCatch({
    models[["both_svc"]] <- sdmTMB(
      formula = formula, data = data, mesh = mesh, family = family,
      time = "time_id", spatial = "on", spatiotemporal = "ar1",
      spatial_varying = ~ 0 + sst_mean + wave_hs_mean,
      silent = TRUE
    )
  }, error = function(e) {
    message("    Failed (may need simpler model): ", e$message)
  })

  # Comparison table
  comparison <- tibble(
    model = names(models),
    AIC = sapply(models, AIC),
    n_params = sapply(models, function(x) length(x$model$par))
  ) |>
    mutate(deltaAIC = AIC - min(AIC)) |>
    arrange(AIC)

  message("\nSVC model comparison:")
  print(comparison)

  return(list(models = models, comparison = comparison))
}

# ==============================================================================
# 3. EXTRACT AND MAP SPATIALLY VARYING COEFFICIENTS
# ==============================================================================

#' Extract and visualize spatially varying coefficients

map_svc <- function(fit, data, svc_name = "sst_mean") {

  message("Mapping spatially varying coefficient: ", svc_name)

  # Create prediction grid
  pred_grid <- expand.grid(
    X = seq(min(data$X), max(data$X), length.out = 100),
    Y = seq(min(data$Y), max(data$Y), length.out = 100)
  )

  # Add required covariates (arbitrary values - SVC is what we want)
  pred_grid$sst_mean <- 0
  pred_grid$wave_hs_mean <- 0
  pred_grid$mei <- 0
  pred_grid$npgo <- 0
  pred_grid$time_id <- 1  # Arbitrary time point

  # Predict
  predictions <- predict(fit, newdata = pred_grid)

  # Extract SVC (spatially varying coefficient)
  # The SVC is stored in zeta_s columns
  svc_col <- paste0("zeta_s_", svc_name)

  if (svc_col %in% names(predictions)) {
    pred_grid$svc <- predictions[[svc_col]]
  } else {
    # May need to extract differently depending on sdmTMB version
    message("  Note: SVC column name may vary by sdmTMB version")
    pred_grid$svc <- predictions$zeta_s
  }

  # Get the fixed effect to compute total effect
  fixed_coefs <- tidy(fit, effects = "fixed")
  fixed_sst <- fixed_coefs |>
    filter(term == svc_name) |>
    pull(estimate)

  pred_grid$total_effect <- fixed_sst + pred_grid$svc

  # Plot SVC deviation from mean
  p_svc <- ggplot(pred_grid, aes(x = X, y = Y, fill = svc)) +
    geom_raster() +
    scale_fill_gradient2(
      low = "red", mid = "white", high = "blue",
      midpoint = 0,
      name = paste("SVC\n(", svc_name, ")", sep = "")
    ) +
    labs(
      title = paste("Spatially Varying Coefficient:", svc_name),
      subtitle = "Deviation from mean effect",
      x = "Easting (km)",
      y = "Northing (km)"
    ) +
    coord_fixed() +
    theme_minimal()

  # Plot total effect
  p_total <- ggplot(pred_grid, aes(x = X, y = Y, fill = total_effect)) +
    geom_raster() +
    scale_fill_gradient2(
      low = "red", mid = "white", high = "blue",
      midpoint = 0,
      name = paste("Total Effect\n(", svc_name, ")", sep = "")
    ) +
    labs(
      title = paste("Total", svc_name, "Effect (Fixed + SVC)"),
      subtitle = sprintf("Mean effect: %.3f", fixed_sst),
      x = "Easting (km)",
      y = "Northing (km)"
    ) +
    coord_fixed() +
    theme_minimal()

  return(list(data = pred_grid, svc_plot = p_svc, total_plot = p_total))
}

# ==============================================================================
# 4. IDENTIFY THERMAL REFUGIA AND VULNERABLE AREAS
# ==============================================================================

#' Classify patches by thermal sensitivity

classify_thermal_sensitivity <- function(fit, data, patches_sf) {

  message("Classifying patches by thermal sensitivity...")

  # Get SVC predictions at patch locations
  patch_coords <- data |>
    distinct(patch_id, X, Y)

  # Predict at patch locations
  pred_patches <- patch_coords |>
    mutate(
      sst_mean = 0,
      wave_hs_mean = 0,
      mei = 0,
      npgo = 0,
      time_id = 1
    )

  predictions <- predict(fit, newdata = pred_patches)

  # Extract SST SVC
  patch_coords$sst_svc <- predictions$zeta_s

  # Get fixed effect
  fixed_sst <- tidy(fit, effects = "fixed") |>
    filter(term == "sst_mean") |>
    pull(estimate)

  patch_coords$total_sst_effect <- fixed_sst + patch_coords$sst_svc

  # Classify patches
  patch_coords <- patch_coords |>
    mutate(
      thermal_class = case_when(
        total_sst_effect > quantile(total_sst_effect, 0.75) ~
          "High Sensitivity (Vulnerable)",
        total_sst_effect < quantile(total_sst_effect, 0.25) ~
          "Low Sensitivity (Refugia)",
        TRUE ~ "Moderate Sensitivity"
      ),
      thermal_class = factor(thermal_class,
                             levels = c("Low Sensitivity (Refugia)",
                                        "Moderate Sensitivity",
                                        "High Sensitivity (Vulnerable)"))
    )

  # Summary
  message("\nPatch classification:")
  print(table(patch_coords$thermal_class))

  # Join to spatial data for mapping
  patches_classified <- patches_sf |>
    left_join(patch_coords |> select(patch_id, total_sst_effect, thermal_class),
              by = "patch_id")

  # Map
  p <- ggplot(patches_classified) +
    geom_sf(aes(fill = thermal_class), color = NA) +
    scale_fill_manual(
      values = c("Low Sensitivity (Refugia)" = "blue",
                 "Moderate Sensitivity" = "gray80",
                 "High Sensitivity (Vulnerable)" = "red"),
      name = "Thermal\nSensitivity"
    ) +
    labs(
      title = "Kelp Patch Thermal Sensitivity",
      subtitle = "Based on spatially varying SST coefficient"
    ) +
    theme_minimal()

  return(list(classification = patch_coords, map = p))
}

# ==============================================================================
# 5. SENSITIVITY ANALYSIS: PATCH REMOVAL
# ==============================================================================

#' Simulate effect of removing high-value patches
#'
#' Q1 asks: Are there particularly valuable patches?
#' This analysis removes patches and assesses metapopulation-level impacts

simulate_patch_removal <- function(fit, data, mesh,
                                   n_remove = c(1, 5, 10, 20),
                                   removal_strategy = c("high_kelp", "refugia", "random")) {

  removal_strategy <- match.arg(removal_strategy)
  message("Simulating patch removal (strategy: ", removal_strategy, ")...")

  # Calculate patch-level metrics
  patch_metrics <- data |>
    group_by(patch_id) |>
    summarize(
      mean_kelp = mean(kelp_area, na.rm = TRUE),
      total_kelp = sum(kelp_area, na.rm = TRUE),
      X = first(X),
      Y = first(Y)
    )

  # Get thermal sensitivity if available
  # (would come from previous SVC analysis)

  results <- list()

  for (n in n_remove) {
    message("  Removing ", n, " patches...")

    # Select patches to remove based on strategy
    if (removal_strategy == "high_kelp") {
      remove_ids <- patch_metrics |>
        slice_max(mean_kelp, n = n) |>
        pull(patch_id)
    } else if (removal_strategy == "random") {
      remove_ids <- sample(patch_metrics$patch_id, n)
    }
    # Add "refugia" option if thermal sensitivity data available

    # Filter data
    reduced_data <- data |>
      filter(!patch_id %in% remove_ids)

    # Calculate impact metrics
    original_total <- sum(data$kelp_area, na.rm = TRUE)
    reduced_total <- sum(reduced_data$kelp_area, na.rm = TRUE)
    pct_loss <- (original_total - reduced_total) / original_total * 100

    results[[as.character(n)]] <- tibble(
      n_removed = n,
      pct_kelp_lost = pct_loss,
      patches_remaining = n_distinct(reduced_data$patch_id)
    )
  }

  result_df <- bind_rows(results)

  # Plot
  p <- ggplot(result_df, aes(x = n_removed, y = pct_kelp_lost)) +
    geom_line() +
    geom_point(size = 3) +
    labs(
      title = "Metapopulation Impact of Patch Removal",
      subtitle = paste("Strategy:", removal_strategy),
      x = "Number of Patches Removed",
      y = "% Total Kelp Lost"
    ) +
    theme_minimal()

  return(list(results = result_df, plot = p))
}

# ==============================================================================
# 6. TIME-VARYING COEFFICIENTS
# ==============================================================================
#' Fit model with time-varying coefficients (DLM approach)
#'
#' This detects regime shifts in climate sensitivity over time

fit_time_varying <- function(data, mesh, family = tweedie()) {

  message("Fitting model with time-varying SST coefficient...")

  data <- data |>
    mutate(time_id = as.integer(as.factor(paste(year, quarter, sep = "_"))))

  # Time-varying coefficient for SST
  # Uses random walk structure on coefficient

  fit <- sdmTMB(
    formula = kelp_area ~ wave_hs_mean + mei + npgo,
    time_varying = ~ 1 + sst_mean,  # Intercept and SST effect vary over time
    time_varying_type = "rw",  # Random walk
    data = data,
    mesh = mesh,
    family = family,
    time = "time_id",
    spatial = "on",
    spatiotemporal = "off",  # Turn off st field when using time-varying
    silent = FALSE
  )

  return(fit)
}

#' Extract and plot time-varying coefficients

plot_time_varying_coef <- function(fit, data) {

  # Get time-varying parameters
  # These are stored in fit$sd_report

  # Extract time-varying SST coefficient over time
  # Implementation depends on sdmTMB version

  message("Extracting time-varying coefficients...")
  message("Note: Visualization code depends on sdmTMB output structure")

  # Placeholder - actual implementation requires checking fit structure

  return(NULL)
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================

if (sys.nframe() == 0) {

  message("="
, rep("=", 70) |> paste(collapse=""))
  message("TIER 3 MODELS: SPATIALLY VARYING COEFFICIENTS")
  message("=", rep("=", 70) |> paste(collapse=""))

  # Load data
  # analysis_data <- read_csv(file.path(paths$data_processed, "kelp_analysis_data.csv"))
  # mesh <- readRDS(file.path(paths$data_processed, "sdmtmb_mesh.rds"))
  # patches_sf <- st_read(file.path(paths$data_raw, "patches", "kelp_patches.shp"))

  # --- 1. Compare SVC configurations ---
  # svc_comparison <- compare_svc_models(analysis_data, mesh)

  # --- 2. Fit best SVC model ---
  # tier3_fit <- fit_tier3_svc(analysis_data, mesh, svc_variables = "sst_mean")

  # --- 3. Map SVCs ---
  # sst_svc_maps <- map_svc(tier3_fit, analysis_data, "sst_mean")

  # --- 4. Classify thermal sensitivity ---
  # thermal_class <- classify_thermal_sensitivity(tier3_fit, analysis_data, patches_sf)

  # --- 5. Patch removal sensitivity analysis ---
  # removal_analysis <- simulate_patch_removal(tier3_fit, analysis_data, mesh,
  #                                            removal_strategy = "high_kelp")

  # --- 6. Save results ---
  # saveRDS(tier3_fit, file.path(paths$output_models, "tier3_svc.rds"))
  # ggsave(file.path(paths$output_figures, "tier3_sst_svc_map.png"),
  #        sst_svc_maps$total_plot, width = 10, height = 8)
  # ggsave(file.path(paths$output_figures, "tier3_thermal_classification.png"),
  #        thermal_class$map, width = 10, height = 8)

  message("\nTier 3 template created. Uncomment code after data is ready.")
}
